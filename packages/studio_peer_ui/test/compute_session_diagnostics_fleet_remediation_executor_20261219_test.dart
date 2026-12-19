import 'dart:convert';

import 'package:crypto/crypto.dart' as crypto;
import 'package:flutter_test/flutter_test.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_session_coordinator.dart';
import 'package:studio_peer_ui/compute_session_diagnostics_adapter.dart';
import 'package:studio_peer_ui/compute_session_diagnostics_fleet_aggregator.dart';
import 'package:studio_peer_ui/compute_session_diagnostics_fleet_remediation_executor.dart';
import 'package:studio_peer_ui/compute_session_diagnostics_fleet_remediation_planner.dart';
import 'package:studio_peer_ui/compute_session_diagnostics_remote_receiver.dart';
import 'package:studio_peer_ui/compute_session_diagnostics_wire_codec.dart';

Map<String, Object?> _peerAdv(String peerId) => <String, Object?>{
      'schema': 'studio.hwCodecCapability.v1',
      'deviceId': peerId,
      'directRtcAvailable': false,
      'hasAnyRealDeviceVerification': false,
      'platforms': const <Map<String, Object?>>[
        <String, Object?>{'lgplPolicyVerdict': 'lgplHardware'},
        <String, Object?>{'lgplPolicyVerdict': 'lgplCpuFallback'},
      ],
    };

Map<String, Object?> _wireEnvelope({
  required String sessionId,
  required String senderPeerId,
  required int sequenceNumber,
  required int emittedAtMs,
  int snapshotAtMs = 1766112000000,
}) {
  final coordinator = ComputeSessionCoordinator(
    sessionId: sessionId,
    localRole: ComputeSessionRole.coordinator,
  );
  coordinator.ingestPeerAdvertisement(
    _peerAdv(senderPeerId),
    online: true,
    acceptsRemoteJobs: true,
    maxConcurrentJobs: 2,
  );
  final snapshot = ComputeSessionDiagnosticsAdapter.project(
    coordinator: coordinator,
    telemetry: ComputeSessionTelemetryInputs(snapshotAtMs: snapshotAtMs),
  );
  final envelope = ComputeSessionDiagnosticsWireCodec.encode(
    snapshot: snapshot,
    senderPeerId: senderPeerId,
    sequenceNumber: sequenceNumber,
    emittedAtMs: emittedAtMs,
  );
  return Map<String, Object?>.from(
    jsonDecode(jsonEncode(envelope.toJson())) as Map,
  );
}

ComputeSessionDiagnosticsFleetSummary _syntheticPolicyViolatorSummary({
  required String sessionId,
  required String peerId,
  required int sequenceNumber,
  required int ageMs,
  required int evaluatedAtMs,
}) {
  final peer = ComputePeerDiagnosticsSummary(
    senderPeerId: peerId,
    sequenceNumber: sequenceNumber,
    emittedAtMs: evaluatedAtMs - ageMs,
    ageMs: ageMs,
    liveness: ComputePeerDiagnosticsLiveness.stale,
    snapshotDigest: 'a' * 64,
    directRtcAvailable: true,
    hasPolicyViolation: true,
  );
  return ComputeSessionDiagnosticsFleetAggregator.aggregatePeers(
    sessionId: sessionId,
    peers: <ComputePeerDiagnosticsSummary>[peer],
    acceptedEnvelopeCount: 1,
    rejectedEnvelopeCount: 0,
    receiverClosed: false,
    nowMs: evaluatedAtMs,
  );
}

void main() {
  const planner = ComputeSessionDiagnosticsFleetRemediationPlanner();

  group('XD10 Batch 34 ComputeSessionDiagnosticsFleetRemediationExecutor', () {
    test(
      'T1: empty/healthy plans produce 0 records; conservative default defers stale and reports advisory/rebuild honestly',
      () async {
        final executor = ComputeSessionDiagnosticsFleetRemediationExecutor();

        // Empty (idle) plan.
        final emptyReceiver = ComputeSessionDiagnosticsRemoteReceiver(
          sessionId: 'sess-b34-t1-empty',
        );
        final emptySummary = ComputeSessionDiagnosticsFleetAggregator.aggregate(
          emptyReceiver.state,
          nowMs: 10000,
        );
        final emptyPlan = planner.plan(emptySummary);
        final emptyReport = executor.execute(
          plan: emptyPlan,
          receiver: emptyReceiver,
          executedAtMs: 10500,
        );

        expect(
          emptyReport.schemaVersion,
          ComputeSessionFleetRemediationExecutionReport.schemaId,
        );
        expect(emptyReport.sessionId, 'sess-b34-t1-empty');
        expect(emptyReport.sourcePlanDigest, emptyPlan.planDigest);
        expect(emptyReport.sourceSummaryDigest, emptyPlan.sourceSummaryDigest);
        expect(emptyReport.executedAtMs, 10500);
        expect(emptyReport.allowAutoEvictStale, isFalse);
        expect(emptyReport.directRtcAvailable, isFalse);
        expect(emptyReport.records, isEmpty);
        expect(emptyReport.appliedCount, 0);
        expect(emptyReport.skippedCount, 0);
        expect(emptyReport.deferredCount, 0);
        expect(emptyReport.advisoryCount, 0);
        expect(emptyReport.requiresRebuildCount, 0);
        expect(emptyReport.quarantinedPeerIds, isEmpty);

        // Healthy (ready) plan.
        final healthyReceiver = ComputeSessionDiagnosticsRemoteReceiver(
          sessionId: 'sess-b34-t1-healthy',
        );
        healthyReceiver.ingestWireMap(
          _wireEnvelope(
            sessionId: 'sess-b34-t1-healthy',
            senderPeerId: 'peer-fresh',
            sequenceNumber: 1,
            emittedAtMs: 9500,
          ),
        );
        final healthyPlan = planner.plan(
          ComputeSessionDiagnosticsFleetAggregator.aggregate(
            healthyReceiver.state,
            nowMs: 10000,
          ),
        );
        final healthyReport = executor.execute(
          plan: healthyPlan,
          receiver: healthyReceiver,
          executedAtMs: 10600,
        );
        expect(healthyReport.directRtcAvailable, isFalse);
        expect(healthyReport.records, isEmpty);
        expect(healthyReport.appliedCount, 0);

        // Mixed stale + clockSkewed + receiverClosed under conservative default.
        final mixedReceiver = ComputeSessionDiagnosticsRemoteReceiver(
          sessionId: 'sess-b34-t1-mixed',
        );
        mixedReceiver.ingestWireMap(
          _wireEnvelope(
            sessionId: 'sess-b34-t1-mixed',
            senderPeerId: 'peer-stale',
            sequenceNumber: 3,
            emittedAtMs: 1000,
          ),
        );
        mixedReceiver.ingestWireMap(
          _wireEnvelope(
            sessionId: 'sess-b34-t1-mixed',
            senderPeerId: 'peer-skew',
            sequenceNumber: 4,
            emittedAtMs: 70000,
          ),
        );
        await mixedReceiver.close();

        final mixedPlan = planner.plan(
          ComputeSessionDiagnosticsFleetAggregator.aggregate(
            mixedReceiver.state,
            nowMs: 50000,
            staleAfterMs: 30000,
            maxFutureSkewMs: 5000,
          ),
        );
        final mixedReport = executor.execute(
          plan: mixedPlan,
          receiver: mixedReceiver,
          executedAtMs: 51000,
        );

        expect(mixedReport.directRtcAvailable, isFalse);
        expect(mixedReport.allowAutoEvictStale, isFalse);
        expect(mixedReport.records.length, 3);
        expect(mixedReport.appliedCount, 0);
        expect(mixedReport.skippedCount, 0);
        expect(mixedReport.deferredCount, 1);
        expect(mixedReport.advisoryCount, 1);
        expect(mixedReport.requiresRebuildCount, 1);

        // Preserves plan.actions deterministic order.
        expect(
          mixedReport.records[0].actionKind,
          ComputeFleetRemediationActionKind.rebuildReceiver,
        );
        expect(
          mixedReport.records[0].outcome,
          ComputeRemediationActionOutcome.requiresSessionRebuild,
        );
        expect(mixedReport.records[0].evictedFromReceiver, isFalse);

        expect(
          mixedReport.records[1].actionKind,
          ComputeFleetRemediationActionKind.resyncPeerClock,
        );
        expect(
          mixedReport.records[1].outcome,
          ComputeRemediationActionOutcome.advisoryOnly,
        );
        expect(mixedReport.records[1].targetPeerId, 'peer-skew');

        expect(
          mixedReport.records[2].actionKind,
          ComputeFleetRemediationActionKind.evictOrProbeStalePeer,
        );
        expect(
          mixedReport.records[2].outcome,
          ComputeRemediationActionOutcome.deferred,
        );
        expect(mixedReport.records[2].targetPeerId, 'peer-stale');
        expect(mixedReport.records[2].evictedFromReceiver, isFalse);

        // Receiver caches untouched.
        expect(mixedReceiver.state.latestBySender.keys, contains('peer-stale'));
        expect(mixedReceiver.state.latestBySender.keys, contains('peer-skew'));
      },
    );

    test(
      'T2: allowAutoEvictStale evicts stale peer preserving replay watermark and is idempotent on repeat',
      () {
        final executor = ComputeSessionDiagnosticsFleetRemediationExecutor();
        final receiver = ComputeSessionDiagnosticsRemoteReceiver(
          sessionId: 'sess-b34-t2',
        );
        receiver.ingestWireMap(
          _wireEnvelope(
            sessionId: 'sess-b34-t2',
            senderPeerId: 'peer-stale',
            sequenceNumber: 7,
            emittedAtMs: 1000,
          ),
        );
        final plan = planner.plan(
          ComputeSessionDiagnosticsFleetAggregator.aggregate(
            receiver.state,
            nowMs: 60000,
            staleAfterMs: 30000,
          ),
        );

        final firstReport = executor.execute(
          plan: plan,
          receiver: receiver,
          executedAtMs: 60100,
          allowAutoEvictStale: true,
        );

        expect(firstReport.allowAutoEvictStale, isTrue);
        expect(firstReport.appliedCount, 1);
        expect(firstReport.skippedCount, 0);
        expect(firstReport.deferredCount, 0);
        expect(
          firstReport.records.single.outcome,
          ComputeRemediationActionOutcome.applied,
        );
        expect(firstReport.records.single.evictedFromReceiver, isTrue);
        expect(firstReport.records.single.replayWatermarkPreserved, isTrue);
        expect(firstReport.records.single.quarantined, isFalse);

        // Verify receiver evicted cached envelope while keeping replay watermark.
        expect(receiver.state.latestBySender.containsKey('peer-stale'), isFalse);
        expect(receiver.state.highWaterSequenceBySender['peer-stale'], 7);

        // Re-executing same plan is idempotent.
        final secondReport = executor.execute(
          plan: plan,
          receiver: receiver,
          executedAtMs: 60200,
          allowAutoEvictStale: true,
        );
        expect(secondReport.appliedCount, 0);
        expect(secondReport.skippedCount, 1);
        expect(
          secondReport.records.single.outcome,
          ComputeRemediationActionOutcome.skippedAlreadyApplied,
        );
        expect(secondReport.records.single.evictedFromReceiver, isFalse);
        expect(secondReport.records.single.replayWatermarkPreserved, isTrue);
      },
    );

    test(
      'T3: fail-closed quarantinePolicyViolator evicts with replay watermark, deduplicates same-peer stale, and requires explicit releaseQuarantine',
      () {
        final executor = ComputeSessionDiagnosticsFleetRemediationExecutor();
        final receiver = ComputeSessionDiagnosticsRemoteReceiver(
          sessionId: 'sess-b34-t3',
        );
        receiver.ingestWireMap(
          _wireEnvelope(
            sessionId: 'sess-b34-t3',
            senderPeerId: 'peer-rogue',
            sequenceNumber: 12,
            emittedAtMs: 1000,
          ),
        );

        final summary = _syntheticPolicyViolatorSummary(
          sessionId: 'sess-b34-t3',
          peerId: 'peer-rogue',
          sequenceNumber: 12,
          ageMs: 59000,
          evaluatedAtMs: 60000,
        );
        final plan = planner.plan(summary);
        expect(plan.actions.length, 2);
        expect(
          plan.actions[0].actionKind,
          ComputeFleetRemediationActionKind.quarantinePolicyViolator,
        );
        expect(
          plan.actions[1].actionKind,
          ComputeFleetRemediationActionKind.evictOrProbeStalePeer,
        );

        final report = executor.execute(
          plan: plan,
          receiver: receiver,
          executedAtMs: 60500,
          allowAutoEvictStale: false,
        );

        expect(report.appliedCount, 1);
        expect(report.skippedCount, 1);
        expect(report.deferredCount, 0);
        expect(report.quarantinedPeerIds, const <String>['peer-rogue']);
        expect(executor.quarantinedPeerIds, const <String>['peer-rogue']);

        // Record 0: quarantine applied + evicted + replay watermark preserved.
        expect(
          report.records[0].outcome,
          ComputeRemediationActionOutcome.applied,
        );
        expect(report.records[0].evictedFromReceiver, isTrue);
        expect(report.records[0].replayWatermarkPreserved, isTrue);
        expect(report.records[0].quarantined, isTrue);

        // Record 1: same-peer stale deduplicated as skippedAlreadyApplied.
        expect(
          report.records[1].outcome,
          ComputeRemediationActionOutcome.skippedAlreadyApplied,
        );
        expect(report.records[1].evictedFromReceiver, isFalse);
        expect(report.records[1].quarantined, isTrue);

        // Receiver evicted peer-rogue and kept replay watermark 12.
        expect(receiver.state.latestBySender.containsKey('peer-rogue'), isFalse);
        expect(receiver.state.highWaterSequenceBySender['peer-rogue'], 12);

        // Repeat execution stays idempotent and quarantine remains sticky.
        final repeat = executor.execute(
          plan: plan,
          receiver: receiver,
          executedAtMs: 60600,
        );
        expect(repeat.appliedCount, 0);
        expect(repeat.skippedCount, 2);
        expect(executor.quarantinedPeerIds, const <String>['peer-rogue']);

        // Explicit releaseQuarantine clears it; releasing again returns false.
        expect(executor.releaseQuarantine('peer-rogue'), isTrue);
        expect(executor.quarantinedPeerIds, isEmpty);
        expect(executor.releaseQuarantine('peer-rogue'), isFalse);
      },
    );

    test(
      'T4: fail-closed cross-session and negative-timestamp guards leave zero state mutation, and SHA-256 reportDigest verifies canonical JSON',
      () {
        final executor = ComputeSessionDiagnosticsFleetRemediationExecutor();
        final receiverA = ComputeSessionDiagnosticsRemoteReceiver(
          sessionId: 'sess-b34-t4-a',
        );
        final receiverB = ComputeSessionDiagnosticsRemoteReceiver(
          sessionId: 'sess-b34-t4-b',
        );
        receiverA.ingestWireMap(
          _wireEnvelope(
            sessionId: 'sess-b34-t4-a',
            senderPeerId: 'peer-a',
            sequenceNumber: 2,
            emittedAtMs: 1000,
          ),
        );
        final summaryA = _syntheticPolicyViolatorSummary(
          sessionId: 'sess-b34-t4-a',
          peerId: 'peer-a',
          sequenceNumber: 2,
          ageMs: 50000,
          evaluatedAtMs: 51000,
        );
        final planA = planner.plan(summaryA);

        // Cross-session guard.
        expect(
          () => executor.execute(
            plan: planA,
            receiver: receiverB,
            executedAtMs: 52000,
          ),
          throwsArgumentError,
        );
        // Negative timestamp guard.
        expect(
          () => executor.execute(
            plan: planA,
            receiver: receiverA,
            executedAtMs: -1,
          ),
          throwsArgumentError,
        );
        // Zero state mutation after rejected calls.
        expect(executor.quarantinedPeerIds, isEmpty);
        expect(receiverA.state.latestBySender.containsKey('peer-a'), isTrue);

        // Valid execution + independent SHA-256 canonical JSON verification.
        final report1 = executor.execute(
          plan: planA,
          receiver: receiverA,
          executedAtMs: 52000,
        );
        expect(report1.reportDigest, matches(RegExp(r'^[0-9a-f]{64}$')));

        final fullJson = report1.toJson();
        final bodyWithoutDigest = Map<String, Object?>.from(fullJson)
          ..remove('reportDigest');
        final expectedDigest = crypto.sha256
            .convert(utf8.encode(jsonEncode(bodyWithoutDigest)))
            .toString();
        expect(report1.reportDigest, expectedDigest);

        // Changing executedAtMs changes reportDigest.
        final report2 = executor.execute(
          plan: planA,
          receiver: receiverA,
          executedAtMs: 52001,
        );
        expect(report2.reportDigest, isNot(report1.reportDigest));
      },
    );
  });
}
