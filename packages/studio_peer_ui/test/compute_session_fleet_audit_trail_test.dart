import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_session_coordinator.dart';
import 'package:studio_peer_ui/compute_session_diagnostics_adapter.dart';
import 'package:studio_peer_ui/compute_session_fleet_audit_trail.dart';
import 'package:studio_peer_ui/compute_session_fleet_control_loop.dart';
import 'package:studio_peer_ui/compute_session_fleet_live_transport_bridge.dart';
import 'package:studio_peer_ui/compute_session_telemetry_emitter.dart';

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

ComputeSessionFleetControlLoopSnapshot _cloneWithCycle(
  ComputeSessionFleetControlLoopSnapshot base, {
  required String sessionId,
  required int cycleSequence,
  required List<String> quarantinedPeerIds,
  required bool receiverClosed,
  required String loopDigest,
}) {
  return ComputeSessionFleetControlLoopSnapshot(
    sessionId: sessionId,
    cycleSequence: cycleSequence,
    receiverGeneration: base.receiverGeneration,
    evaluatedAtMs: base.evaluatedAtMs + cycleSequence * 1000,
    receiverClosed: receiverClosed,
    summary: base.summary,
    remediationPlan: base.remediationPlan,
    executionReport: base.executionReport,
    coordinatorSyncReport: base.coordinatorSyncReport,
    coordinatorDiagnosticsSnapshot: base.coordinatorDiagnosticsSnapshot,
    quarantinedPeerIds: quarantinedPeerIds,
    loopDigest: loopDigest,
  );
}

void main() {
  group('XD10 Batch 38: ComputeSessionFleetAuditTrail', () {
    test(
      'T1: records baseline and subsequent cycle deltas (quarantine add/clear, remediation delta, receiverClosed transition, monotonic cycle)',
      () async {
        const sessionId = 'sess-38-t1';
        final coord = ComputeSessionCoordinator(
          sessionId: sessionId,
          localRole: ComputeSessionRole.coordinator,
        );
        final loop = ComputeSessionFleetControlLoop(coordinator: coord);

        // Register peer-b so we can generate realistic frames and transitions.
        loop.ingestPeerAdvertisement(
          advertisement: _peerAdv('peer-b'),
          online: true,
          acceptsRemoteJobs: true,
          maxConcurrentJobs: 2,
        );

        final trail = ComputeSessionFleetAuditTrail(sessionId: sessionId);
        expect(trail.sessionId, sessionId);
        expect(trail.maxEntries, ComputeSessionFleetAuditTrail.defaultMaxEntries);
        expect(trail.isClosed, isFalse);
        expect(trail.isBridgeAttached, isFalse);
        expect(trail.totalRecordedCount, 0);
        expect(trail.evictedCount, 0);
        expect(trail.rejectedSessionMismatchCount, 0);
        expect(trail.nonMonotonicCycleCount, 0);
        expect(trail.entries, isEmpty);
        expect(trail.latestEntry, isNull);
        expect(trail.directRtcAvailable, isFalse);
        expect(trail.sixPlatformVerified, isFalse);
        expect(trail.previewExportConsistent, isFalse);

        // Cycle 1: baseline healthy cycle.
        final snap1 = loop.runCycle(evaluatedAtMs: 1766112000000);
        final entry1 = trail.recordSnapshot(snap1);
        expect(entry1, isNotNull);
        expect(entry1!.sequenceIndex, 1);
        expect(entry1.delta.isBaseline, isTrue);
        expect(entry1.delta.previousCycleSequence, isNull);
        expect(entry1.delta.currentCycleSequence, snap1.cycleSequence);
        expect(entry1.delta.cycleSequenceMonotonic, isTrue);
        expect(entry1.delta.newlyQuarantinedPeerIds, isEmpty);
        expect(entry1.delta.clearedQuarantinedPeerIds, isEmpty);
        expect(entry1.delta.remediationActionCountDelta, 0);
        expect(entry1.delta.receiverClosedTransition, isFalse);
        expect(entry1.delta.loopDigestChanged, isTrue);

        // Cycle 2: peer-b becomes quarantined.
        final snap2 = _cloneWithCycle(
          snap1,
          sessionId: sessionId,
          cycleSequence: 2,
          quarantinedPeerIds: const <String>['peer-b', 'peer-a'],
          receiverClosed: false,
          loopDigest: 'a' * 64,
        );
        final entry2 = trail.recordSnapshot(snap2);
        expect(entry2, isNotNull);
        expect(entry2!.sequenceIndex, 2);
        expect(entry2.delta.isBaseline, isFalse);
        expect(entry2.delta.previousCycleSequence, 1);
        expect(entry2.delta.currentCycleSequence, 2);
        expect(entry2.delta.cycleSequenceMonotonic, isTrue);
        expect(entry2.delta.newlyQuarantinedPeerIds, const <String>['peer-a', 'peer-b']);
        expect(entry2.delta.clearedQuarantinedPeerIds, isEmpty);
        expect(entry2.delta.receiverClosedTransition, isFalse);
        expect(entry2.delta.loopDigestChanged, isTrue);

        // Cycle 3: peer-a clears quarantine, receiver closes.
        await loop.closeReceiver();
        final closedRealSnap = loop.runCycle(evaluatedAtMs: 1766112005000);
        final snap3 = _cloneWithCycle(
          closedRealSnap,
          sessionId: sessionId,
          cycleSequence: 3,
          quarantinedPeerIds: const <String>['peer-b'],
          receiverClosed: true,
          loopDigest: 'b' * 64,
        );
        final entry3 = trail.recordSnapshot(snap3);
        expect(entry3, isNotNull);
        expect(entry3!.sequenceIndex, 3);
        expect(entry3.delta.newlyQuarantinedPeerIds, isEmpty);
        expect(entry3.delta.clearedQuarantinedPeerIds, const <String>['peer-a']);
        expect(entry3.delta.receiverClosedTransition, isTrue);
        expect(
          entry3.delta.remediationActionCountDelta,
          snap3.remediationPlan.actions.length - snap2.remediationPlan.actions.length,
        );
        expect(trail.latestEntry, same(entry3));
        expect(trail.totalRecordedCount, 3);

        await trail.close();
      },
    );

    test(
      'T2: bounded FIFO ring buffer evicts oldest entries while preserving delta continuity across eviction boundary',
      () async {
        const sessionId = 'sess-38-t2';
        final coord = ComputeSessionCoordinator(
          sessionId: sessionId,
          localRole: ComputeSessionRole.coordinator,
        );
        final loop = ComputeSessionFleetControlLoop(coordinator: coord);
        final baseSnap = loop.runCycle(evaluatedAtMs: 1766112000000);

        final trail = ComputeSessionFleetAuditTrail(
          sessionId: sessionId,
          maxEntries: 3,
        );

        for (var i = 1; i <= 5; i++) {
          final snap = _cloneWithCycle(
            baseSnap,
            sessionId: sessionId,
            cycleSequence: i,
            quarantinedPeerIds: i >= 4 ? const <String>['peer-x'] : const <String>[],
            receiverClosed: false,
            loopDigest: i.toString().padLeft(64, '0'),
          );
          trail.recordSnapshot(snap);
        }

        expect(trail.entries.length, 3);
        expect(trail.totalRecordedCount, 5);
        expect(trail.evictedCount, 2);
        expect(
          trail.entries.map((e) => e.sequenceIndex).toList(),
          const <int>[3, 4, 5],
        );
        // Entry #4 (second item in window) must accurately diff against #3.
        expect(trail.entries[1].delta.previousCycleSequence, 3);
        expect(trail.entries[1].delta.newlyQuarantinedPeerIds, const <String>['peer-x']);
        // Entry #5 must see no newly quarantined peer since #4 already had peer-x.
        expect(trail.entries[2].delta.previousCycleSequence, 4);
        expect(trail.entries[2].delta.newlyQuarantinedPeerIds, isEmpty);

        await trail.close();
      },
    );

    test(
      'T3: fail-closed rejects session mismatch without polluting trailDigest, flags non-monotonic cycles, and validates constructor args',
      () async {
        expect(
          () => ComputeSessionFleetAuditTrail(sessionId: '   '),
          throwsArgumentError,
        );
        expect(
          () => ComputeSessionFleetAuditTrail(sessionId: 's', maxEntries: 0),
          throwsArgumentError,
        );
        expect(
          () => ComputeSessionFleetAuditTrail(
            sessionId: 's',
            maxEntries: ComputeSessionFleetAuditTrail.maxAllowedEntries + 1,
          ),
          throwsArgumentError,
        );

        const sessionId = 'sess-38-t3';
        final coord = ComputeSessionCoordinator(
          sessionId: sessionId,
          localRole: ComputeSessionRole.coordinator,
        );
        final loop = ComputeSessionFleetControlLoop(coordinator: coord);
        final baseSnap = loop.runCycle(evaluatedAtMs: 1766112000000);

        final trail = ComputeSessionFleetAuditTrail(sessionId: sessionId);
        final first = trail.recordSnapshot(baseSnap);
        expect(first, isNotNull);
        final digestBeforeMismatch = trail.trailDigest;

        // Cross-session snapshot must be rejected fail-closed without polluting entries or trailDigest.
        final foreignSnap = _cloneWithCycle(
          baseSnap,
          sessionId: 'foreign-session',
          cycleSequence: 2,
          quarantinedPeerIds: const <String>['peer-evil'],
          receiverClosed: true,
          loopDigest: 'f' * 64,
        );
        expect(trail.recordSnapshot(foreignSnap), isNull);
        expect(trail.rejectedSessionMismatchCount, 1);
        expect(trail.entries.length, 1);
        expect(trail.trailDigest, digestBeforeMismatch);

        // Non-monotonic cycleSequence within same session is recorded with cycleSequenceMonotonic == false.
        final staleCycleSnap = _cloneWithCycle(
          baseSnap,
          sessionId: sessionId,
          cycleSequence: 1,
          quarantinedPeerIds: const <String>[],
          receiverClosed: false,
          loopDigest: baseSnap.loopDigest,
        );
        final staleEntry = trail.recordSnapshot(staleCycleSnap);
        expect(staleEntry, isNotNull);
        expect(staleEntry!.delta.cycleSequenceMonotonic, isFalse);
        expect(staleEntry.delta.loopDigestChanged, isFalse);
        expect(trail.nonMonotonicCycleCount, 1);

        await trail.close();
      },
    );

    test(
      'T4: passively attaches to ComputeSessionFleetLiveTransportBridge, deduplicates seedLastSnapshot, streams entries, and cleanly detaches/closes',
      () async {
        const sessionId = 'sess-38-t4';
        final coordA = ComputeSessionCoordinator(
          sessionId: sessionId,
          localRole: ComputeSessionRole.coordinator,
        );
        final emitterA = ComputeSessionTelemetryEmitter();
        emitterA.emitTelemetry(
          const ComputeSessionTelemetryInputs(snapshotAtMs: 1766112001000),
        );
        final bridge = ComputeSessionFleetLiveTransportBridge(
          coordinator: coordA,
          localPeerId: 'node-a',
          telemetryEmitter: emitterA,
        );

        // Produce one snapshot before attaching.
        final snap1 = bridge.runCycle(evaluatedAtMs: 1766112002000);
        final trail = ComputeSessionFleetAuditTrail(sessionId: sessionId);
        final streamed = <ComputeSessionFleetAuditEntry>[];
        final sub = trail.onEntryRecorded.listen(streamed.add);

        // Manually record snap1, then attach with seedLastSnapshot: true -> must deduplicate!
        trail.recordSnapshot(snap1!);
        trail.attachBridge(bridge, seedLastSnapshot: true);
        expect(trail.isBridgeAttached, isTrue);
        expect(trail.totalRecordedCount, 1);
        expect(trail.nonMonotonicCycleCount, 0);

        // Live cycle on bridge flows passively into trail.
        bridge.publishLocalDiagnostics(emittedAtMs: 1766112003000);
        bridge.runCycle(evaluatedAtMs: 1766112004000);
        await Future<void>.delayed(Duration.zero);

        expect(trail.totalRecordedCount, 2);
        expect(streamed.length, 2);
        expect(trail.latestEntry!.snapshot.cycleSequence, 2);

        // Detach bridge -> further bridge cycles must not be recorded.
        await trail.detachBridge();
        expect(trail.isBridgeAttached, isFalse);
        bridge.runCycle(evaluatedAtMs: 1766112005000);
        await Future<void>.delayed(Duration.zero);
        expect(trail.totalRecordedCount, 2);

        // Close trail -> further recordSnapshot returns null, toAuditJson remains readable.
        await trail.close();
        expect(trail.isClosed, isTrue);
        expect(trail.recordSnapshot(bridge.lastSnapshot!), isNull);
        expect(() => trail.attachBridge(bridge), throwsStateError);
        final audit = trail.toAuditJson();
        expect(audit['isClosed'], isTrue);
        expect(audit['directRtcAvailable'], isFalse);
        expect(audit['sixPlatformVerified'], isFalse);
        expect(audit['previewExportConsistent'], isFalse);

        await sub.cancel();
        await bridge.close();
      },
    );

    test(
      'T5: deterministic canonical SHA-256 trailDigest and toAuditJson byte-identical across independent replays',
      () async {
        const sessionId = 'sess-38-t5';
        final coord = ComputeSessionCoordinator(
          sessionId: sessionId,
          localRole: ComputeSessionRole.coordinator,
        );
        final loop = ComputeSessionFleetControlLoop(coordinator: coord);
        final s1 = loop.runCycle(evaluatedAtMs: 1766112000000);
        final s2 = _cloneWithCycle(
          s1,
          sessionId: sessionId,
          cycleSequence: 2,
          quarantinedPeerIds: const <String>['peer-z'],
          receiverClosed: false,
          loopDigest: 'c' * 64,
        );

        final trailA = ComputeSessionFleetAuditTrail(sessionId: sessionId, maxEntries: 8);
        final trailB = ComputeSessionFleetAuditTrail(sessionId: sessionId, maxEntries: 8);
        trailA.recordSnapshot(s1);
        trailA.recordSnapshot(s2);
        trailB.recordSnapshot(s1);
        trailB.recordSnapshot(s2);

        expect(trailA.trailDigest.length, 64);
        expect(trailA.trailDigest, trailB.trailDigest);
        expect(jsonEncode(trailA.toAuditJson()), jsonEncode(trailB.toAuditJson()));

        final json = trailA.toAuditJson();
        expect(json['schemaVersion'], ComputeSessionFleetAuditTrail.schemaVersion);
        expect(json['sessionId'], sessionId);
        expect(json['directRtcAvailable'], isFalse);
        expect(json['sixPlatformVerified'], isFalse);
        expect(json['previewExportConsistent'], isFalse);
        expect((json['entries'] as List<Object?>).length, 2);

        await trailA.close();
        await trailB.close();
      },
    );
  });
}
