import 'dart:async';
import 'dart:convert';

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

ComputeJobRequirement _makeJob(String jobId) => ComputeJobRequirement(
      jobId: jobId,
      preferHardwareLane: true,
      allowCpuFallback: true,
    );

void main() {
  group('XD10 Batch 37: ComputeSessionFleetLiveTransportBridge', () {
    test(
      'T1: two same-session nodes interconnect via outboundWireJsonFrames -> attachInboundWireJsonStream, runCycle broadcasts snapshot, stale eviction + job rebalance works, and honesty locks stay false',
      () async {
        const sessionId = 'sess-37-t1';
        final coordA = ComputeSessionCoordinator(
          sessionId: sessionId,
          localRole: ComputeSessionRole.coordinator,
        );
        final coordB = ComputeSessionCoordinator(
          sessionId: sessionId,
          localRole: ComputeSessionRole.worker,
        );
        final emitterB = ComputeSessionTelemetryEmitter();
        emitterB.emitTelemetry(
          const ComputeSessionTelemetryInputs(snapshotAtMs: 1766112001000),
        );

        final sinkFramesB = <String>[];
        final bridgeA = ComputeSessionFleetLiveTransportBridge(
          coordinator: coordA,
          localPeerId: '  node-a  ',
        );
        final bridgeB = ComputeSessionFleetLiveTransportBridge(
          coordinator: coordB,
          localPeerId: 'node-b',
          telemetryEmitter: emitterB,
          onOutboundWireJson: sinkFramesB.add,
        );

        expect(bridgeA.localPeerId, 'node-a');
        expect(bridgeA.sessionId, sessionId);
        expect(bridgeA.isClosed, isFalse);
        expect(bridgeA.isReceiverClosed, isFalse);
        expect(bridgeA.outboundSequenceNumber, 0);
        expect(bridgeA.publishedFrameCount, 0);
        expect(bridgeA.acceptedInboundFrameCount, 0);
        expect(bridgeA.rejectedInboundFrameCount, 0);
        expect(bridgeA.attachedInboundStreamCount, 0);
        expect(bridgeA.lastInboundDecodeResult, isNull);
        expect(bridgeA.lastSnapshot, isNull);
        expect(bridgeA.directRtcAvailable, isFalse);
        expect(bridgeA.sixPlatformVerified, isFalse);
        expect(bridgeA.previewExportConsistent, isFalse);

        // Register node-b and node-c on coordinator A and assign a job to node-b.
        final advB = bridgeA.ingestPeerAdvertisement(
          advertisement: _peerAdv('node-b'),
          online: true,
          acceptsRemoteJobs: true,
          maxConcurrentJobs: 2,
        );
        final advC = bridgeA.ingestPeerAdvertisement(
          advertisement: _peerAdv('node-c'),
          online: true,
          acceptsRemoteJobs: true,
          maxConcurrentJobs: 2,
        );
        expect(advB.admitted, isTrue);
        expect(advC.admitted, isTrue);
        coordA.submitJobs(<ComputeJobRequirement>[_makeJob('job-t1')]);
        expect(coordA.jobs.firstWhere((j) => j.requirement.jobId == 'job-t1').decision.selectedPeerId, 'node-b');

        // Wire node-b outbound stream into node-a inbound stream.
        final decodedOnA = <ComputeSessionDiagnosticsWireDecodeResult>[];
        final sub = bridgeA.attachInboundWireJsonStream(
          bridgeB.outboundWireJsonFrames,
          onFrameDecoded: decodedOnA.add,
        );
        expect(sub, isNotNull);
        expect(bridgeA.attachedInboundStreamCount, 1);

        final snapshotsOnA = <ComputeSessionFleetControlLoopSnapshot>[];
        final snapSub = bridgeA.snapshots.listen(snapshotsOnA.add);

        // Node B publishes a fresh diagnostics frame at t=1000.
        final env1 = bridgeB.publishLocalDiagnostics(emittedAtMs: 1000);
        expect(env1, isNotNull);
        expect(env1!.sequenceNumber, 1);
        expect(env1.senderPeerId, 'node-b');
        expect(bridgeB.outboundSequenceNumber, 1);
        expect(bridgeB.publishedFrameCount, 1);
        expect(sinkFramesB.length, 1);
        // Let broadcast stream deliver the frame to bridgeA.
        await Future<void>.delayed(Duration.zero);

        expect(bridgeA.acceptedInboundFrameCount, 1);
        expect(bridgeA.rejectedInboundFrameCount, 0);
        expect(decodedOnA.length, 1);
        expect(decodedOnA.single.isValid, isTrue);
        expect(bridgeA.lastInboundDecodeResult?.isValid, isTrue);

        // Cycle 1: node-b is fresh at t=2000.
        final snap1 = bridgeA.runCycle(
          evaluatedAtMs: 2000,
          staleAfterMs: 5000,
          allowAutoEvictStale: true,
        );
        expect(snap1, isNotNull);
        expect(snap1!.cycleSequence, 1);
        expect(snap1.directRtcAvailable, isFalse);
        expect(snap1.sixPlatformVerified, isFalse);
        expect(snap1.previewExportConsistent, isFalse);
        expect(bridgeA.lastSnapshot, same(snap1));

        // Cycle 2: advance time past staleAfterMs -> node-b evicted, job rebalanced to node-c.
        final snap2 = bridgeA.runCycle(
          evaluatedAtMs: 10000,
          staleAfterMs: 5000,
          allowAutoEvictStale: true,
        );
        expect(snap2, isNotNull);
        expect(snap2!.cycleSequence, 2);
        expect(snap2.coordinatorSyncReport.offlinedPeerCount, 1);
        expect(snap2.coordinatorSyncReport.totalRebalancedJobCount, 1);
        expect(
          coordA.jobs.firstWhere((j) => j.requirement.jobId == 'job-t1').decision.selectedPeerId,
          'node-c',
        );

        await Future<void>.delayed(Duration.zero);
        expect(snapshotsOnA.length, 2);
        expect(snapshotsOnA[0].cycleSequence, 1);
        expect(snapshotsOnA[1].cycleSequence, 2);

        await snapSub.cancel();
        await bridgeA.close();
        await bridgeB.close();
        await emitterB.close();
      },
    );

    test(
      'T2: malformed JSON, cross-session frame, replay frame, and stream errors fail-closed without breaking stream subscription',
      () async {
        const sessionId = 'sess-37-t2';
        final coordA = ComputeSessionCoordinator(
          sessionId: sessionId,
          localRole: ComputeSessionRole.coordinator,
        );
        final bridgeA = ComputeSessionFleetLiveTransportBridge(
          coordinator: coordA,
          localPeerId: 'node-a',
        );

        final coordOther = ComputeSessionCoordinator(
          sessionId: 'sess-other',
          localRole: ComputeSessionRole.worker,
        );
        final bridgeOther = ComputeSessionFleetLiveTransportBridge(
          coordinator: coordOther,
          localPeerId: 'node-rogue',
        );

        final coordB = ComputeSessionCoordinator(
          sessionId: sessionId,
          localRole: ComputeSessionRole.worker,
        );
        final bridgeB = ComputeSessionFleetLiveTransportBridge(
          coordinator: coordB,
          localPeerId: 'node-b',
        );

        final inboundController = StreamController<String>();
        final decoded = <ComputeSessionDiagnosticsWireDecodeResult>[];
        bridgeA.attachInboundWireJsonStream(
          inboundController.stream,
          onFrameDecoded: decoded.add,
        );
        expect(bridgeA.attachedInboundStreamCount, 1);

        // 1. Malformed JSON
        inboundController.add('{not-valid-json');
        // 2. Cross-session valid JSON frame
        final rogueEnv = bridgeOther.publishLocalDiagnostics(emittedAtMs: 1000)!;
        inboundController.add(jsonEncode(rogueEnv.toJson()));
        // 3. Valid frame seq=1 from node-b
        final validEnv1 = bridgeB.publishLocalDiagnostics(emittedAtMs: 1100)!;
        final validJson1 = jsonEncode(validEnv1.toJson());
        inboundController.add(validJson1);
        // 4. Replay of seq=1 from node-b
        inboundController.add(validJson1);
        // 5. Stream error (must be handled fail-closed without uncaught error)
        inboundController.addError(StateError('transient transport hiccup'));
        // 6. Valid frame seq=2 from node-b after error
        final validEnv2 = bridgeB.publishLocalDiagnostics(emittedAtMs: 1200)!;
        inboundController.add(jsonEncode(validEnv2.toJson()));

        await Future<void>.delayed(Duration.zero);

        // 2 valid (seq 1, seq 2), 4 rejected (malformed, cross-session, replay, stream error)
        expect(bridgeA.acceptedInboundFrameCount, 2);
        expect(bridgeA.rejectedInboundFrameCount, 4);
        expect(decoded.length, 6);
        expect(decoded[0].isValid, isFalse);
        expect(decoded[1].isValid, isFalse);
        expect(decoded[2].isValid, isTrue);
        expect(decoded[3].isValid, isFalse);
        expect(decoded[4].isValid, isFalse);
        expect(decoded[5].isValid, isTrue);
        expect(bridgeA.lastInboundDecodeResult?.isValid, isTrue);

        // Also verify direct sync ingestRemoteWireMap & ingestRemoteWireJson counters.
        final mapRes = bridgeA.ingestRemoteWireMap(
          Map<String, Object?>.from(rogueEnv.toJson()),
        );
        expect(mapRes.isValid, isFalse);
        expect(bridgeA.rejectedInboundFrameCount, 5);
        expect(bridgeA.lastInboundDecodeResult, same(mapRes));

        // Closing the inbound stream decrements attachedInboundStreamCount.
        await inboundController.close();
        await Future<void>.delayed(Duration.zero);
        expect(bridgeA.attachedInboundStreamCount, 0);

        await bridgeA.close();
        await bridgeB.close();
        await bridgeOther.close();
      },
    );

    test(
      'T3: closeReceiver reports sessionRebuildRequired without auto-rebuild; explicit rebuildReceiver preserves quarantine; idempotent close cancels streams and blocks rebuildReceiver',
      () async {
        const sessionId = 'sess-37-t3';
        final coordA = ComputeSessionCoordinator(
          sessionId: sessionId,
          localRole: ComputeSessionRole.coordinator,
        );
        final executor = ComputeSessionDiagnosticsFleetRemediationExecutor();
        final receiver = ComputeSessionDiagnosticsRemoteReceiver(
          sessionId: sessionId,
        );
        final loopA = ComputeSessionFleetControlLoop(
          coordinator: coordA,
          receiver: receiver,
          executor: executor,
        );
        final bridgeA = ComputeSessionFleetLiveTransportBridge(
          coordinator: coordA,
          localPeerId: 'node-a',
          controlLoop: loopA,
        );

        // Seed quarantine via policy-violation summary -> planner -> shared executor.
        final violationSummary =
            ComputeSessionDiagnosticsFleetAggregator.aggregatePeers(
          sessionId: sessionId,
          peers: const <ComputePeerDiagnosticsSummary>[
            ComputePeerDiagnosticsSummary(
              senderPeerId: 'peer-rogue',
              sequenceNumber: 1,
              emittedAtMs: 1000,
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
          nowMs: 1000,
        );
        final violationPlan =
            const ComputeSessionDiagnosticsFleetRemediationPlanner()
                .plan(violationSummary);
        executor.execute(
          plan: violationPlan,
          receiver: receiver,
          executedAtMs: 1000,
        );
        expect(bridgeA.quarantinedPeerIds, contains('peer-rogue'));

        // Close receiver explicitly.
        await bridgeA.closeReceiver();
        expect(bridgeA.isReceiverClosed, isTrue);

        // Run cycle while receiver closed: reports receiverClosed == true, no auto-rebuild.
        final snapClosed = bridgeA.runCycle(evaluatedAtMs: 2000)!;
        expect(snapClosed.receiverClosed, isTrue);
        expect(snapClosed.coordinatorSyncReport.sessionRebuildRequired, isTrue);
        expect(bridgeA.isReceiverClosed, isTrue);

        // Explicit rebuildReceiver increments generation and preserves quarantine.
        final gen = await bridgeA.rebuildReceiver();
        expect(gen, 2);
        expect(bridgeA.isReceiverClosed, isFalse);
        expect(bridgeA.quarantinedPeerIds, contains('peer-rogue'));

        // Release quarantine works through bridge.
        expect(bridgeA.releaseQuarantine('peer-rogue'), isTrue);
        expect(bridgeA.quarantinedPeerIds, isEmpty);

        // Attach an inbound stream, then close bridge idempotently.
        final inbound = StreamController<String>();
        bridgeA.attachInboundWireJsonStream(inbound.stream);
        expect(bridgeA.attachedInboundStreamCount, 1);

        await bridgeA.close();
        expect(bridgeA.isClosed, isTrue);
        expect(bridgeA.isReceiverClosed, isTrue);
        expect(bridgeA.attachedInboundStreamCount, 0);

        // Idempotent second close.
        await bridgeA.close();
        expect(bridgeA.isClosed, isTrue);

        // Post-close safe no-ops & StateError on rebuildReceiver.
        expect(bridgeA.publishLocalDiagnostics(emittedAtMs: 3000), isNull);
        expect(bridgeA.runCycle(evaluatedAtMs: 3000), isNull);
        expect(bridgeA.attachInboundWireJsonStream(inbound.stream), isNull);
        await expectLater(bridgeA.rebuildReceiver(), throwsStateError);

        await inbound.close();
      },
    );

    test(
      'T4: constructor and method input guards fail-closed with ArgumentError and zero side effects',
      () async {
        final coordA = ComputeSessionCoordinator(
          sessionId: 'sess-37-t4',
          localRole: ComputeSessionRole.coordinator,
        );
        final coordOther = ComputeSessionCoordinator(
          sessionId: 'sess-37-other',
          localRole: ComputeSessionRole.coordinator,
        );
        final otherLoop = ComputeSessionFleetControlLoop(
          coordinator: coordOther,
        );

        // Blank localPeerId
        expect(
          () => ComputeSessionFleetLiveTransportBridge(
            coordinator: coordA,
            localPeerId: '   ',
          ),
          throwsArgumentError,
        );

        // Cross-session controlLoop
        expect(
          () => ComputeSessionFleetLiveTransportBridge(
            coordinator: coordA,
            localPeerId: 'node-a',
            controlLoop: otherLoop,
          ),
          throwsArgumentError,
        );

        final bridgeA = ComputeSessionFleetLiveTransportBridge(
          coordinator: coordA,
          localPeerId: 'node-a',
        );

        // Negative emittedAtMs
        expect(
          () => bridgeA.publishLocalDiagnostics(emittedAtMs: -1),
          throwsArgumentError,
        );
        expect(bridgeA.outboundSequenceNumber, 0);
        expect(bridgeA.publishedFrameCount, 0);

        // Negative evaluatedAtMs / staleAfterMs / maxFutureSkewMs
        expect(
          () => bridgeA.runCycle(evaluatedAtMs: -1),
          throwsArgumentError,
        );
        expect(
          () => bridgeA.runCycle(evaluatedAtMs: 1000, staleAfterMs: -5),
          throwsArgumentError,
        );
        expect(
          () => bridgeA.runCycle(evaluatedAtMs: 1000, maxFutureSkewMs: -5),
          throwsArgumentError,
        );
        expect(bridgeA.lastSnapshot, isNull);
        expect(bridgeA.outboundSequenceNumber, 0);
        expect(bridgeA.publishedFrameCount, 0);

        // Even after close(), negative timestamps still throw ArgumentError fail-closed.
        await bridgeA.close();
        expect(
          () => bridgeA.publishLocalDiagnostics(emittedAtMs: -10),
          throwsArgumentError,
        );
        expect(
          () => bridgeA.runCycle(evaluatedAtMs: -10),
          throwsArgumentError,
        );
      },
    );
  });
}
