import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studio_peer_ui/compute_capability_router.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_session_coordinator.dart';
import 'package:studio_peer_ui/compute_session_diagnostics_adapter.dart';
import 'package:studio_peer_ui/compute_session_diagnostics_fleet_aggregator.dart';
import 'package:studio_peer_ui/compute_session_diagnostics_fleet_remediation_executor.dart';
import 'package:studio_peer_ui/compute_session_diagnostics_fleet_remediation_planner.dart';
import 'package:studio_peer_ui/compute_session_diagnostics_remote_receiver.dart';
import 'package:studio_peer_ui/compute_session_diagnostics_wire_codec.dart';
import 'package:studio_peer_ui/compute_session_fleet_control_loop.dart';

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

ComputeJobRequirement _makeJob(String jobId) => ComputeJobRequirement(
      jobId: jobId,
      preferHardwareLane: true,
      allowCpuFallback: true,
    );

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

String _canonicalJson(Object? value) {
  if (value is Map) {
    final keys = value.keys.map((k) => k.toString()).toList()..sort();
    final parts = <String>[];
    for (final k in keys) {
      parts.add('${jsonEncode(k)}:${_canonicalJson(value[k])}');
    }
    return '{${parts.join(',')}}';
  }
  if (value is List) {
    return '[${value.map(_canonicalJson).join(',')}]';
  }
  return jsonEncode(value);
}

void main() {
  group('XD10 Batch 36: ComputeSessionFleetControlLoop', () {
    test(
      'T1: end-to-end wire ingestion + stale eviction offlines peers, rebalances active jobs to healthy peer or localFallback, preserves terminal history, and locks honesty invariants',
      () {
        final coordinator = ComputeSessionCoordinator(
          sessionId: 'sess-36-t1',
          localRole: ComputeSessionRole.coordinator,
        );
        final loop = ComputeSessionFleetControlLoop(coordinator: coordinator);

        expect(loop.sessionId, 'sess-36-t1');
        expect(loop.cycleSequence, 0);
        expect(loop.receiverGeneration, 1);
        expect(loop.isReceiverClosed, isFalse);
        expect(loop.lastSnapshot, isNull);
        expect(loop.directRtcAvailable, isFalse);
        expect(loop.sixPlatformVerified, isFalse);
        expect(loop.previewExportConsistent, isFalse);

        final adB = loop.ingestPeerAdvertisement(
          advertisement: _peerAdv('peer-b'),
          online: true,
          acceptsRemoteJobs: true,
          maxConcurrentJobs: 2,
        );
        final adC = loop.ingestPeerAdvertisement(
          advertisement: _peerAdv('peer-c'),
          online: true,
          acceptsRemoteJobs: true,
          maxConcurrentJobs: 1,
        );
        final adZ = loop.ingestPeerAdvertisement(
          advertisement: _peerAdv('peer-z'),
          online: true,
          acceptsRemoteJobs: true,
          maxConcurrentJobs: 1,
        );
        expect(adB.admitted, isTrue);
        expect(adC.admitted, isTrue);
        expect(adZ.admitted, isTrue);

        // job-1 -> peer-b (running), job-2 -> peer-c (queued),
        // job-3 -> peer-z (completed -> frees peer-z), job-4 -> peer-b (completed)
        coordinator.submitJobs(<ComputeJobRequirement>[
          _makeJob('job-1'),
          _makeJob('job-2'),
          _makeJob('job-3'),
          _makeJob('job-4'),
        ]);
        coordinator.transitionJobState(
          jobId: 'job-3',
          nextState: ComputeJobState.completed,
        );
        coordinator.transitionJobState(
          jobId: 'job-4',
          nextState: ComputeJobState.completed,
        );
        coordinator.transitionJobState(
          jobId: 'job-1',
          nextState: ComputeJobState.running,
        );

        final resB = loop.ingestRemoteWireJson(
          jsonEncode(
            _wireEnvelope(
              sessionId: 'sess-36-t1',
              senderPeerId: 'peer-b',
              sequenceNumber: 1,
              emittedAtMs: 1000,
            ),
          ),
        );
        final resC = loop.ingestRemoteWireMap(
          _wireEnvelope(
            sessionId: 'sess-36-t1',
            senderPeerId: 'peer-c',
            sequenceNumber: 1,
            emittedAtMs: 1000,
          ),
        );
        final resZ = loop.ingestRemoteWireMap(
          _wireEnvelope(
            sessionId: 'sess-36-t1',
            senderPeerId: 'peer-z',
            sequenceNumber: 1,
            emittedAtMs: 50000,
          ),
        );
        expect(resB.isValid, isTrue);
        expect(resC.isValid, isTrue);
        expect(resZ.isValid, isTrue);

        final snap = loop.runCycle(
          evaluatedAtMs: 50000,
          staleAfterMs: 15000,
          allowAutoEvictStale: true,
        );

        expect(loop.cycleSequence, 1);
        expect(loop.lastSnapshot, same(snap));
        expect(snap.sessionId, 'sess-36-t1');
        expect(snap.cycleSequence, 1);
        expect(snap.receiverGeneration, 1);
        expect(snap.evaluatedAtMs, 50000);
        expect(snap.receiverClosed, isFalse);
        expect(snap.coordinatorDiagnosticsSnapshot.sessionId, 'sess-36-t1');
        expect(snap.directRtcAvailable, isFalse);
        expect(snap.sixPlatformVerified, isFalse);
        expect(snap.previewExportConsistent, isFalse);

        expect(snap.executionReport.appliedCount, 2);
        expect(snap.coordinatorSyncReport.offlinedPeerCount, 2);
        expect(snap.coordinatorSyncReport.totalRebalancedJobCount, 1);
        expect(snap.coordinatorSyncReport.totalLocalFallbackJobCount, 1);
        expect(snap.coordinatorSyncReport.sessionRebuildRequired, isFalse);

        final job1 = coordinator.jobs.firstWhere(
          (j) => j.requirement.jobId == 'job-1',
        );
        final job2 = coordinator.jobs.firstWhere(
          (j) => j.requirement.jobId == 'job-2',
        );
        final job4 = coordinator.jobs.firstWhere(
          (j) => j.requirement.jobId == 'job-4',
        );
        expect(job1.decision.selectedPeerId, 'peer-z');
        expect(job2.decision.executionMode, ComputeExecutionMode.localFallback);
        expect(job4.state, ComputeJobState.completed);
        expect(job4.decision.selectedPeerId, 'peer-b');
        expect(snap.loopDigest.length, 64);
      },
    );

    test(
      'T2: conservative default defers stale peers without offlining; idempotent repeat advances cycleSequence; invalid wire JSON fails closed without throwing',
      () {
        final coordinator = ComputeSessionCoordinator(
          sessionId: 'sess-36-t2',
          localRole: ComputeSessionRole.coordinator,
        );
        final loop = ComputeSessionFleetControlLoop(coordinator: coordinator);

        loop.ingestPeerAdvertisement(
          advertisement: _peerAdv('peer-stale'),
          online: true,
          acceptsRemoteJobs: true,
        );
        final ok = loop.ingestRemoteWireMap(
          _wireEnvelope(
            sessionId: 'sess-36-t2',
            senderPeerId: 'peer-stale',
            sequenceNumber: 1,
            emittedAtMs: 1000,
          ),
        );
        expect(ok.isValid, isTrue);

        final badJson = loop.ingestRemoteWireJson('{not valid json');
        expect(badJson.isValid, isFalse);
        expect(
          badJson.errorCode,
          ComputeSessionFleetControlLoop.invalidWireJsonErrorCode,
        );

        final nonMapJson = loop.ingestRemoteWireJson('[1, 2, 3]');
        expect(nonMapJson.isValid, isFalse);
        expect(
          nonMapJson.errorCode,
          ComputeSessionFleetControlLoop.invalidWireJsonErrorCode,
        );

        final snap1 = loop.runCycle(evaluatedAtMs: 50000);
        expect(snap1.cycleSequence, 1);
        expect(snap1.executionReport.deferredCount, 1);
        expect(snap1.executionReport.appliedCount, 0);
        expect(snap1.coordinatorSyncReport.offlinedPeerCount, 0);

        final snap2 = loop.runCycle(evaluatedAtMs: 50000);
        expect(snap2.cycleSequence, 2);
        expect(snap2.coordinatorSyncReport.offlinedPeerCount, 0);
        expect(snap2.loopDigest, isNot(equals(snap1.loopDigest)));
        expect(
          snap2.toJson()['schemaId'],
          ComputeSessionFleetControlLoopSnapshot.schemaId,
        );
      },
    );

    test(
      'T3: closed receiver reports sessionRebuildRequired without auto-rebuilding; explicit await rebuildReceiver increments generation while preserving quarantined peers',
      () async {
        final coordinator = ComputeSessionCoordinator(
          sessionId: 'sess-36-t3',
          localRole: ComputeSessionRole.coordinator,
        );
        final executor = ComputeSessionDiagnosticsFleetRemediationExecutor();
        final receiver = ComputeSessionDiagnosticsRemoteReceiver(
          sessionId: 'sess-36-t3',
        );
        final loop = ComputeSessionFleetControlLoop(
          coordinator: coordinator,
          receiver: receiver,
          executor: executor,
        );

        // Seed quarantine via policy-violation summary -> planner -> shared executor
        final violationSummary =
            ComputeSessionDiagnosticsFleetAggregator.aggregatePeers(
          sessionId: 'sess-36-t3',
          peers: const <ComputePeerDiagnosticsSummary>[
            ComputePeerDiagnosticsSummary(
              senderPeerId: 'peer-violator',
              sequenceNumber: 1,
              emittedAtMs: 10000,
              ageMs: 0,
              liveness: ComputePeerDiagnosticsLiveness.fresh,
              snapshotDigest:
                  '0000000000000000000000000000000000000000000000000000000000000000',
              directRtcAvailable: true,
              hasPolicyViolation: true,
            ),
          ],
          acceptedEnvelopeCount: 1,
          rejectedEnvelopeCount: 0,
          receiverClosed: false,
          nowMs: 10000,
        );
        final violationPlan =
            const ComputeSessionDiagnosticsFleetRemediationPlanner()
                .plan(violationSummary);
        executor.execute(
          plan: violationPlan,
          receiver: receiver,
          executedAtMs: 10000,
        );
        expect(loop.quarantinedPeerIds, <String>['peer-violator']);

        await loop.closeReceiver();
        expect(loop.isReceiverClosed, isTrue);

        final closedMap = loop.ingestRemoteWireMap(
          _wireEnvelope(
            sessionId: 'sess-36-t3',
            senderPeerId: 'peer-ok',
            sequenceNumber: 1,
            emittedAtMs: 20000,
          ),
        );
        expect(closedMap.isValid, isFalse);

        final closedJson = loop.ingestRemoteWireJson(
          jsonEncode(
            _wireEnvelope(
              sessionId: 'sess-36-t3',
              senderPeerId: 'peer-ok',
              sequenceNumber: 1,
              emittedAtMs: 20000,
            ),
          ),
        );
        expect(closedJson.isValid, isFalse);

        final closedSnap = loop.runCycle(evaluatedAtMs: 20000);
        expect(closedSnap.receiverClosed, isTrue);
        expect(closedSnap.receiverGeneration, 1);
        expect(closedSnap.executionReport.requiresRebuildCount, greaterThan(0));
        expect(closedSnap.coordinatorSyncReport.sessionRebuildRequired, isTrue);

        final newGen = await loop.rebuildReceiver();
        expect(newGen, 2);
        expect(loop.receiverGeneration, 2);
        expect(loop.isReceiverClosed, isFalse);

        final afterRebuildWire = loop.ingestRemoteWireMap(
          _wireEnvelope(
            sessionId: 'sess-36-t3',
            senderPeerId: 'peer-ok',
            sequenceNumber: 1,
            emittedAtMs: 25000,
          ),
        );
        expect(afterRebuildWire.isValid, isTrue);

        // Quarantine persists across rebuildReceiver()
        expect(loop.quarantinedPeerIds, <String>['peer-violator']);
        final blocked = loop.ingestPeerAdvertisement(
          advertisement: _peerAdv('peer-violator'),
          online: true,
          acceptsRemoteJobs: true,
        );
        expect(blocked.admitted, isFalse);
        expect(blocked.blockedByQuarantine, isTrue);

        // Explicit releaseQuarantine restores admission
        expect(loop.releaseQuarantine('peer-violator'), isTrue);
        expect(loop.quarantinedPeerIds, isEmpty);
        final admitted = loop.ingestPeerAdvertisement(
          advertisement: _peerAdv('peer-violator'),
          online: true,
          acceptsRemoteJobs: true,
        );
        expect(admitted.admitted, isTrue);
      },
    );

    test(
      'T4: fail-closed constructor cross-session guard, negative timing guards with zero mutation, and canonical SHA-256 loopDigest verification',
      () {
        final coordinator = ComputeSessionCoordinator(
          sessionId: 'sess-36-t4',
          localRole: ComputeSessionRole.coordinator,
        );
        final wrongReceiver = ComputeSessionDiagnosticsRemoteReceiver(
          sessionId: 'sess-other',
        );
        expect(
          () => ComputeSessionFleetControlLoop(
            coordinator: coordinator,
            receiver: wrongReceiver,
          ),
          throwsArgumentError,
        );

        final loop = ComputeSessionFleetControlLoop(coordinator: coordinator);
        expect(() => loop.runCycle(evaluatedAtMs: -1), throwsArgumentError);
        expect(
          () => loop.runCycle(evaluatedAtMs: 1000, staleAfterMs: -1),
          throwsArgumentError,
        );
        expect(
          () => loop.runCycle(evaluatedAtMs: 1000, maxFutureSkewMs: -1),
          throwsArgumentError,
        );
        expect(loop.cycleSequence, 0);
        expect(loop.lastSnapshot, isNull);

        final snap = loop.runCycle(evaluatedAtMs: 1000);
        final digestInput = <String, Object?>{
          'schemaId': ComputeSessionFleetControlLoopSnapshot.schemaId,
          'sessionId': snap.sessionId,
          'cycleSequence': snap.cycleSequence,
          'receiverGeneration': snap.receiverGeneration,
          'evaluatedAtMs': snap.evaluatedAtMs,
          'receiverClosed': snap.receiverClosed,
          'quarantinedPeerIds': snap.quarantinedPeerIds,
          'summaryDigest': snap.summary.summaryDigest,
          'planDigest': snap.remediationPlan.planDigest,
          'reportDigest': snap.executionReport.reportDigest,
          'syncDigest': snap.coordinatorSyncReport.syncDigest,
          'directRtcAvailable': false,
          'sixPlatformVerified': false,
          'previewExportConsistent': false,
        };
        final expectedDigest =
            sha256.convert(utf8.encode(_canonicalJson(digestInput))).toString();
        expect(snap.loopDigest, expectedDigest);
      },
    );
  });
}
