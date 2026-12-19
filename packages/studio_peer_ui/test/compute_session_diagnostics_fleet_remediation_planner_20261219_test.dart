import 'dart:convert';

import 'package:crypto/crypto.dart' as crypto;
import 'package:flutter_test/flutter_test.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_session_coordinator.dart';
import 'package:studio_peer_ui/compute_session_diagnostics_adapter.dart';
import 'package:studio_peer_ui/compute_session_diagnostics_fleet_aggregator.dart';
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

void main() {
  const planner = ComputeSessionDiagnosticsFleetRemediationPlanner();

  group('XD10 Batch 33 ComputeSessionDiagnosticsFleetRemediationPlanner', () {
    test(
      'T1: empty, empty+receiverClosed, and healthy summaries map cleanly',
      () {
        final emptyReceiver = ComputeSessionDiagnosticsRemoteReceiver(
          sessionId: 'sess-b33-t1',
        );
        final emptySummary = ComputeSessionDiagnosticsFleetAggregator.aggregate(
          emptyReceiver.state,
          nowMs: 10000,
        );
        final emptyPlan = planner.plan(emptySummary);

        expect(
          emptyPlan.schemaVersion,
          ComputeSessionFleetRemediationPlan.schemaId,
        );
        expect(emptyPlan.sessionId, 'sess-b33-t1');
        expect(emptyPlan.sourceSummaryDigest, emptySummary.summaryDigest);
        expect(emptyPlan.evaluatedAtMs, 10000);
        expect(emptyPlan.directRtcAvailable, isFalse);
        expect(emptyPlan.readiness, ComputeFleetRemediationReadiness.idle);
        expect(emptyPlan.actions, isEmpty);
        expect(emptyPlan.criticalActionCount, 0);
        expect(emptyPlan.warningActionCount, 0);
        expect(emptyPlan.totalActionCount, 0);

        emptyReceiver.close();
        final closedEmptySummary =
            ComputeSessionDiagnosticsFleetAggregator.aggregate(
          emptyReceiver.state,
          nowMs: 10000,
        );
        final closedEmptyPlan = planner.plan(closedEmptySummary);

        expect(
          closedEmptyPlan.readiness,
          ComputeFleetRemediationReadiness.actionRequired,
        );
        expect(closedEmptyPlan.directRtcAvailable, isFalse);
        expect(closedEmptyPlan.totalActionCount, 1);
        expect(closedEmptyPlan.criticalActionCount, 1);
        expect(closedEmptyPlan.warningActionCount, 0);
        expect(
          closedEmptyPlan.actions.single.actionKind,
          ComputeFleetRemediationActionKind.rebuildReceiver,
        );
        expect(
          closedEmptyPlan.actions.single.severity,
          ComputeFleetRemediationSeverity.critical,
        );
        expect(closedEmptyPlan.actions.single.reasonCode, 'RECEIVER_CLOSED');
        expect(closedEmptyPlan.actions.single.targetPeerId, isNull);
        expect(
          closedEmptyPlan.actions.single.recommendedDirective,
          'REBUILD_REMOTE_RECEIVER',
        );

        final healthyReceiver = ComputeSessionDiagnosticsRemoteReceiver(
          sessionId: 'sess-b33-t1-healthy',
        );
        healthyReceiver.ingestWireMap(
          _wireEnvelope(
            sessionId: 'sess-b33-t1-healthy',
            senderPeerId: 'peer-beta',
            sequenceNumber: 1,
            emittedAtMs: 9500,
          ),
        );
        healthyReceiver.ingestWireMap(
          _wireEnvelope(
            sessionId: 'sess-b33-t1-healthy',
            senderPeerId: 'peer-alpha',
            sequenceNumber: 2,
            emittedAtMs: 9800,
          ),
        );
        final healthySummary =
            ComputeSessionDiagnosticsFleetAggregator.aggregate(
          healthyReceiver.state,
          nowMs: 10000,
        );
        final healthyPlan = planner.plan(healthySummary);

        expect(healthyPlan.readiness, ComputeFleetRemediationReadiness.ready);
        expect(healthyPlan.directRtcAvailable, isFalse);
        expect(healthyPlan.actions, isEmpty);
        expect(healthyPlan.totalActionCount, 0);
      },
    );

    test(
      'T2: mixed stale, clockSkewed, and receiverClosed sort deterministically',
      () {
        final receiver = ComputeSessionDiagnosticsRemoteReceiver(
          sessionId: 'sess-b33-t2',
        );
        receiver.ingestWireMap(
          _wireEnvelope(
            sessionId: 'sess-b33-t2',
            senderPeerId: 'peer-fresh',
            sequenceNumber: 3,
            emittedAtMs: 19500,
          ),
        );
        receiver.ingestWireMap(
          _wireEnvelope(
            sessionId: 'sess-b33-t2',
            senderPeerId: 'peer-z-stale',
            sequenceNumber: 2,
            emittedAtMs: 11000,
          ),
        );
        receiver.ingestWireMap(
          _wireEnvelope(
            sessionId: 'sess-b33-t2',
            senderPeerId: 'peer-a-skew',
            sequenceNumber: 4,
            emittedAtMs: 23000,
          ),
        );
        receiver.ingestWireMap(
          _wireEnvelope(
            sessionId: 'sess-b33-t2',
            senderPeerId: 'peer-b-stale',
            sequenceNumber: 1,
            emittedAtMs: 13000,
          ),
        );
        receiver.close();

        final summary = ComputeSessionDiagnosticsFleetAggregator.aggregate(
          receiver.state,
          nowMs: 20000,
          staleAfterMs: 5000,
          maxFutureSkewMs: 1000,
        );
        final planA = planner.plan(summary);
        final planB = planner.plan(summary);

        expect(
          planA.readiness,
          ComputeFleetRemediationReadiness.actionRequired,
        );
        expect(planA.directRtcAvailable, isFalse);
        expect(planA.criticalActionCount, 1);
        expect(planA.warningActionCount, 3);
        expect(planA.totalActionCount, 4);

        expect(
          planA.actions
              .map(
                (a) =>
                    '${a.severity.name}:${a.targetPeerId ?? "SESSION"}:${a.actionKind.name}',
              )
              .toList(),
          <String>[
            'critical:SESSION:rebuildReceiver',
            'warning:peer-a-skew:resyncPeerClock',
            'warning:peer-b-stale:evictOrProbeStalePeer',
            'warning:peer-z-stale:evictOrProbeStalePeer',
          ],
        );
        expect(planA.actions[1].reasonCode, 'CLOCK_SKEWED');
        expect(planA.actions[1].observedSequenceNumber, 4);
        expect(planA.actions[1].observedAgeMs, -3000);
        expect(planA.actions[2].reasonCode, 'PEER_STALE');
        expect(planA.actions[2].observedAgeMs, 7000);
        expect(planA.planDigest, planB.planDigest);
        expect(jsonEncode(planA.toJson()), jsonEncode(planB.toJson()));
      },
    );

    test(
      'T3: policy violation fails closed to blockedByPolicy and preserves secondary degradation',
      () {
        final summary =
            ComputeSessionDiagnosticsFleetAggregator.aggregatePeers(
          sessionId: 'sess-b33-t3',
          nowMs: 30000,
          staleAfterMs: 5000,
          maxFutureSkewMs: 1000,
          receiverClosed: false,
          acceptedEnvelopeCount: 2,
          rejectedEnvelopeCount: 0,
          peers: const <ComputePeerDiagnosticsSummary>[
            ComputePeerDiagnosticsSummary(
              senderPeerId: 'peer-rogue',
              sequenceNumber: 7,
              emittedAtMs: 20000,
              ageMs: 10000,
              liveness: ComputePeerDiagnosticsLiveness.stale,
              snapshotDigest:
                  'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',
              directRtcAvailable: true,
              hasPolicyViolation: true,
            ),
            ComputePeerDiagnosticsSummary(
              senderPeerId: 'peer-ok',
              sequenceNumber: 8,
              emittedAtMs: 29500,
              ageMs: 500,
              liveness: ComputePeerDiagnosticsLiveness.fresh,
              snapshotDigest:
                  'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb',
              directRtcAvailable: false,
              hasPolicyViolation: false,
            ),
          ],
        );

        final plan = planner.plan(summary);

        expect(
          plan.readiness,
          ComputeFleetRemediationReadiness.blockedByPolicy,
        );
        expect(plan.directRtcAvailable, isFalse);
        expect(plan.criticalActionCount, 1);
        expect(plan.warningActionCount, 1);
        expect(plan.totalActionCount, 2);

        expect(
          plan.actions[0].actionKind,
          ComputeFleetRemediationActionKind.quarantinePolicyViolator,
        );
        expect(
          plan.actions[0].severity,
          ComputeFleetRemediationSeverity.critical,
        );
        expect(plan.actions[0].reasonCode, 'POLICY_VIOLATION');
        expect(plan.actions[0].targetPeerId, 'peer-rogue');
        expect(
          plan.actions[0].recommendedDirective,
          'QUARANTINE_AND_REJECT_DISPATCH',
        );

        expect(
          plan.actions[1].actionKind,
          ComputeFleetRemediationActionKind.evictOrProbeStalePeer,
        );
        expect(
          plan.actions[1].severity,
          ComputeFleetRemediationSeverity.warning,
        );
        expect(plan.actions[1].reasonCode, 'PEER_STALE');
        expect(plan.actions[1].targetPeerId, 'peer-rogue');
      },
    );

    test(
      'T4: SHA-256 planDigest matches canonical JSON body and detects any mutation',
      () {
        final summary1 =
            ComputeSessionDiagnosticsFleetAggregator.aggregatePeers(
          sessionId: 'sess-b33-t4',
          nowMs: 40000,
          staleAfterMs: 5000,
          maxFutureSkewMs: 1000,
          receiverClosed: false,
          acceptedEnvelopeCount: 1,
          rejectedEnvelopeCount: 0,
          peers: const <ComputePeerDiagnosticsSummary>[
            ComputePeerDiagnosticsSummary(
              senderPeerId: 'peer-one',
              sequenceNumber: 1,
              emittedAtMs: 32000,
              ageMs: 8000,
              liveness: ComputePeerDiagnosticsLiveness.stale,
              snapshotDigest:
                  'cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc',
              directRtcAvailable: false,
              hasPolicyViolation: false,
            ),
          ],
        );
        final plan1 = planner.plan(summary1);

        expect(plan1.planDigest, matches(RegExp(r'^[0-9a-f]{64}$')));

        final jsonMap = plan1.toJson();
        final bodyWithoutDigest = Map<String, Object?>.from(jsonMap)
          ..remove('planDigest');
        final expectedDigest = crypto.sha256
            .convert(utf8.encode(jsonEncode(bodyWithoutDigest)))
            .toString();
        expect(plan1.planDigest, expectedDigest);

        final summary2 =
            ComputeSessionDiagnosticsFleetAggregator.aggregatePeers(
          sessionId: 'sess-b33-t4',
          nowMs: 40001,
          staleAfterMs: 5000,
          maxFutureSkewMs: 1000,
          receiverClosed: false,
          acceptedEnvelopeCount: 1,
          rejectedEnvelopeCount: 0,
          peers: const <ComputePeerDiagnosticsSummary>[
            ComputePeerDiagnosticsSummary(
              senderPeerId: 'peer-one',
              sequenceNumber: 1,
              emittedAtMs: 32000,
              ageMs: 8001,
              liveness: ComputePeerDiagnosticsLiveness.stale,
              snapshotDigest:
                  'cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc',
              directRtcAvailable: false,
              hasPolicyViolation: false,
            ),
          ],
        );
        final plan2 = planner.plan(summary2);
        expect(plan2.planDigest, isNot(plan1.planDigest));
      },
    );
  });
}
