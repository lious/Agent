import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_session_coordinator.dart';
import 'package:studio_peer_ui/compute_session_fleet_audit_trail.dart';
import 'package:studio_peer_ui/compute_session_fleet_live_transport_bridge.dart';
import 'package:studio_peer_ui/compute_session_fleet_wire_mesh.dart';

ComputeSessionFleetLiveTransportBridge _makeBridge(
  String sessionId,
  String peerId,
) {
  final coordinator = ComputeSessionCoordinator(
    sessionId: sessionId,
    localRole: ComputeSessionRole.coordinator,
  );
  return ComputeSessionFleetLiveTransportBridge(
    coordinator: coordinator,
    localPeerId: peerId,
  );
}

Future<void> _pumpMicrotasks() async {
  for (var i = 0; i < 6; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  group('XD10 Batch 39: ComputeSessionFleetWireMesh', () {
    test(
      'T1: 3-peer same-session auto fan-out, zero self-loop, and Batch 38 audit trail integration',
      () async {
        const sessionId = 'sess-39-t1';
        final mesh = ComputeSessionFleetWireMesh(sessionId: sessionId);
        final nodeA = _makeBridge(sessionId, 'node-a');
        final nodeB = _makeBridge(sessionId, 'node-b');
        final nodeC = _makeBridge(sessionId, 'node-c');
        final auditB = ComputeSessionFleetAuditTrail(sessionId: sessionId);
        auditB.attachBridge(nodeB);

        mesh.attachPeer(nodeC);
        mesh.attachPeer(nodeA);
        mesh.attachPeer(nodeB);

        expect(mesh.sessionId, sessionId);
        expect(mesh.attachedPeerIds, <String>['node-a', 'node-b', 'node-c']);
        expect(mesh.directRtcAvailable, isFalse);
        expect(mesh.sixPlatformVerified, isFalse);
        expect(mesh.previewExportConsistent, isFalse);

        nodeA.publishLocalDiagnostics(emittedAtMs: 1000);
        await _pumpMicrotasks();

        expect(mesh.routedFrameCount, 1);
        expect(mesh.deliveredFrameCount, 2);
        expect(mesh.droppedByPartitionCount, 0);
        expect(nodeA.acceptedInboundFrameCount, 0);
        expect(nodeB.acceptedInboundFrameCount, 1);
        expect(nodeC.acceptedInboundFrameCount, 1);

        nodeB.runCycle(evaluatedAtMs: 1100);
        await _pumpMicrotasks();
        expect(auditB.totalRecordedCount, 1);
        expect(auditB.directRtcAvailable, isFalse);

        await auditB.close();
        await mesh.close();
        await nodeA.close();
        await nodeB.close();
        await nodeC.close();
      },
    );

    test(
      'T2: full-duplex isolatePeer/restorePeer and directional asymmetric partitionRoute/healRoute',
      () async {
        const sessionId = 'sess-39-t2';
        final mesh = ComputeSessionFleetWireMesh(sessionId: sessionId);
        final nodeA = _makeBridge(sessionId, 'node-a');
        final nodeB = _makeBridge(sessionId, 'node-b');
        final nodeC = _makeBridge(sessionId, 'node-c');
        mesh.attachPeer(nodeA);
        mesh.attachPeer(nodeB);
        mesh.attachPeer(nodeC);

        // Full-duplex isolate node-c.
        mesh.isolatePeer('node-c');
        expect(mesh.isolatedPeerIds, <String>['node-c']);

        nodeA.publishLocalDiagnostics(emittedAtMs: 1000);
        await _pumpMicrotasks();
        expect(nodeB.acceptedInboundFrameCount, 1);
        expect(nodeC.acceptedInboundFrameCount, 0);
        expect(mesh.droppedByPartitionCount, 1);

        // Isolated node-c outbound is dropped for both node-a and node-b.
        nodeC.publishLocalDiagnostics(emittedAtMs: 2000);
        await _pumpMicrotasks();
        expect(nodeA.acceptedInboundFrameCount, 0);
        expect(nodeB.acceptedInboundFrameCount, 1);
        expect(mesh.droppedByPartitionCount, 3);

        // Restore node-c, then apply asymmetric directional partition node-a -> node-b.
        mesh.restorePeer('node-c');
        expect(mesh.isolatedPeerIds, isEmpty);
        mesh.partitionRoute('node-a', 'node-b');
        expect(
          mesh.partitionedRoutes,
          <ComputeSessionFleetWireRoute>[
            ComputeSessionFleetWireRoute(
              fromPeerId: 'node-a',
              toPeerId: 'node-b',
            ),
          ],
        );

        nodeA.publishLocalDiagnostics(emittedAtMs: 3000);
        await _pumpMicrotasks();
        expect(nodeB.acceptedInboundFrameCount, 1); // dropped
        expect(nodeC.acceptedInboundFrameCount, 1); // delivered
        expect(mesh.droppedByPartitionCount, 4);

        // Reverse direction node-b -> node-a still works!
        nodeB.publishLocalDiagnostics(emittedAtMs: 4000);
        await _pumpMicrotasks();
        expect(nodeA.acceptedInboundFrameCount, 1);
        expect(nodeC.acceptedInboundFrameCount, 2);

        // Heal node-a -> node-b.
        mesh.healRoute('node-a', 'node-b');
        expect(mesh.partitionedRoutes, isEmpty);
        nodeA.publishLocalDiagnostics(emittedAtMs: 5000);
        await _pumpMicrotasks();
        expect(nodeB.acceptedInboundFrameCount, 2);

        await mesh.close();
        await nodeA.close();
        await nodeB.close();
        await nodeC.close();
      },
    );

    test(
      'T3: deterministic hold queue, reverseOrder flush triggers stale-seq rejection, and maxHeldPerRoute overflow fail-closed',
      () async {
        const sessionId = 'sess-39-t3';
        final mesh = ComputeSessionFleetWireMesh(
          sessionId: sessionId,
          maxHeldPerRoute: 3,
        );
        final nodeA = _makeBridge(sessionId, 'node-a');
        final nodeB = _makeBridge(sessionId, 'node-b');
        mesh.attachPeer(nodeA);
        mesh.attachPeer(nodeB);

        mesh.setRouteHoldQueue('node-a', 'node-b', true);
        expect(
          mesh.heldRoutes,
          <ComputeSessionFleetWireRoute>[
            ComputeSessionFleetWireRoute(
              fromPeerId: 'node-a',
              toPeerId: 'node-b',
            ),
          ],
        );

        // Publish 4 frames while maxHeldPerRoute is 3 -> 3 held, 1 overflow-dropped.
        nodeA.publishLocalDiagnostics(emittedAtMs: 1000);
        nodeA.publishLocalDiagnostics(emittedAtMs: 2000);
        nodeA.publishLocalDiagnostics(emittedAtMs: 3000);
        nodeA.publishLocalDiagnostics(emittedAtMs: 4000);
        await _pumpMicrotasks();

        expect(mesh.heldFrameCount, 3);
        expect(mesh.droppedByHoldOverflowCount, 1);
        expect(nodeB.acceptedInboundFrameCount, 0);

        // Disabling hold does NOT implicitly flush.
        mesh.setRouteHoldQueue('node-a', 'node-b', false);
        expect(mesh.heldRoutes, isEmpty);
        expect(mesh.heldFrameCount, 3);

        // Flush in reverse order: seq 3 arrives first (accepted), then seq 2 & seq 1 (rejected as out-of-order/stale).
        final delivered = mesh.flushHeldRoute(
          'node-a',
          'node-b',
          reverseOrder: true,
        );
        await _pumpMicrotasks();

        expect(delivered, 3);
        expect(mesh.heldFrameCount, 0);
        expect(mesh.reorderedFlushCount, 3);
        expect(nodeB.acceptedInboundFrameCount, 1);
        expect(nodeB.rejectedInboundFrameCount, 2);

        // Verify dropHeldRoute explicitly discards queued frames.
        mesh.setRouteHoldQueue('node-a', 'node-b', true);
        nodeA.publishLocalDiagnostics(emittedAtMs: 5000);
        await _pumpMicrotasks();
        expect(mesh.heldFrameCount, 1);
        expect(mesh.dropHeldRoute('node-a', 'node-b'), 1);
        expect(mesh.heldFrameCount, 0);

        await mesh.close();
        await nodeA.close();
        await nodeB.close();
      },
    );

    test(
      'T4: strict admission guards, detachPeer and close lifecycle isolation without closing external bridges',
      () async {
        expect(
          () => ComputeSessionFleetWireMesh(sessionId: '   '),
          throwsArgumentError,
        );
        expect(
          () => ComputeSessionFleetWireMesh(
            sessionId: 'sess-39-t4',
            maxHeldPerRoute: 0,
          ),
          throwsArgumentError,
        );
        expect(
          () => ComputeSessionFleetWireRoute(
            fromPeerId: 'node-a',
            toPeerId: 'node-a',
          ),
          throwsArgumentError,
        );

        const sessionId = 'sess-39-t4';
        final mesh = ComputeSessionFleetWireMesh(sessionId: sessionId);
        final nodeA = _makeBridge(sessionId, 'node-a');
        final nodeB = _makeBridge(sessionId, 'node-b');
        final wrongSess = _makeBridge('other-session', 'node-x');
        final closedBridge = _makeBridge(sessionId, 'node-closed');
        await closedBridge.close();

        expect(() => mesh.attachPeer(wrongSess), throwsArgumentError);
        expect(() => mesh.attachPeer(closedBridge), throwsStateError);

        mesh.attachPeer(nodeA);
        mesh.attachPeer(nodeB);
        expect(
          () => mesh.attachPeer(_makeBridge(sessionId, 'node-a')),
          throwsStateError,
        );
        expect(() => mesh.isolatePeer('unknown-peer'), throwsArgumentError);

        // Detach node-b: node-b stops receiving, yet node-b itself remains open!
        expect(await mesh.detachPeer('node-b'), isTrue);
        expect(await mesh.detachPeer('node-b'), isFalse);
        expect(nodeB.isClosed, isFalse);

        nodeA.publishLocalDiagnostics(emittedAtMs: 1000);
        await _pumpMicrotasks();
        expect(nodeB.acceptedInboundFrameCount, 0);

        // Close mesh: idempotent, external nodeA stays open, post-close mutations fail-closed, snapshot still works.
        await mesh.close();
        await mesh.close();
        expect(mesh.isClosed, isTrue);
        expect(nodeA.isClosed, isFalse);
        expect(() => mesh.attachPeer(nodeB), throwsStateError);
        expect(() => mesh.isolatePeer('node-a'), throwsStateError);

        final snap = mesh.toSnapshotJson();
        expect(snap['isClosed'], isTrue);
        expect(snap['directRtcAvailable'], isFalse);

        await nodeA.close();
        await nodeB.close();
        await wrongSess.close();
      },
    );

    test(
      'T5: deterministic 64-hex SHA-256 meshDigest and canonical toSnapshotJson across identical runs',
      () async {
        Future<Map<String, Object?>> runScenario() async {
          const sessionId = 'sess-39-t5';
          final mesh = ComputeSessionFleetWireMesh(sessionId: sessionId);
          final nodeA = _makeBridge(sessionId, 'node-a');
          final nodeB = _makeBridge(sessionId, 'node-b');
          final nodeC = _makeBridge(sessionId, 'node-c');
          mesh.attachPeer(nodeA);
          mesh.attachPeer(nodeB);
          mesh.attachPeer(nodeC);

          mesh.partitionRoute('node-a', 'node-c');
          nodeA.publishLocalDiagnostics(emittedAtMs: 1000);
          await _pumpMicrotasks();

          mesh.healRoute('node-a', 'node-c');
          mesh.setRouteHoldQueue('node-b', 'node-a', true);
          nodeB.publishLocalDiagnostics(emittedAtMs: 2000);
          await _pumpMicrotasks();

          final snap = mesh.toSnapshotJson();
          expect(mesh.meshDigest, matches(RegExp(r'^[0-9a-f]{64}$')));
          expect(snap['meshDigest'], mesh.meshDigest);
          expect(snap['directRtcAvailable'], isFalse);
          expect(snap['sixPlatformVerified'], isFalse);
          expect(snap['previewExportConsistent'], isFalse);

          await mesh.close();
          await nodeA.close();
          await nodeB.close();
          await nodeC.close();
          return snap;
        }

        final snap1 = await runScenario();
        final snap2 = await runScenario();
        expect(jsonEncode(snap1), jsonEncode(snap2));
      },
    );
  });
}
