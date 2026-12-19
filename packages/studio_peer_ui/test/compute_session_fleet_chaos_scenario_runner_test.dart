import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:studio_peer_ui/compute_session_fleet_chaos_scenario_runner.dart';

void main() {
  final sha256Pattern = RegExp(r'^[0-9a-f]{64}$');

  group('XD10 Batch 40: ComputeSessionFleetChaosScenarioRunner', () {
    test(
      'T1: 3-peer full chaos scenario (isolation, asymmetric partition, reversed hold flush, control cycles)',
      () async {
        final scenario = ComputeSessionFleetChaosScenario(
          scenarioId: 'chaos-3peer-full',
          sessionId: 'sess-40-t1',
          peerIds: const <String>['node-c', 'node-a', 'node-b'],
          steps: <ComputeSessionFleetChaosStep>[
            // Baseline publish from node-a -> node-b, node-c
            ComputeSessionFleetChaosStep.publishDiagnostics(
              peerId: 'node-a',
              atMs: 1000,
            ),
            // Isolate node-c, publish from node-a -> only node-b receives; node-c dropped
            ComputeSessionFleetChaosStep.isolatePeer(peerId: 'node-c'),
            ComputeSessionFleetChaosStep.publishDiagnostics(
              peerId: 'node-a',
              atMs: 2000,
            ),
            // Restore node-c, asymmetrically partition node-a -> node-b
            ComputeSessionFleetChaosStep.restorePeer(peerId: 'node-c'),
            ComputeSessionFleetChaosStep.partitionRoute(
              fromPeerId: 'node-a',
              toPeerId: 'node-b',
            ),
            ComputeSessionFleetChaosStep.publishDiagnostics(
              peerId: 'node-a',
              atMs: 3000,
            ),
            // Heal node-a -> node-b, enable hold queue, emit 3 frames, then flush in reverse order
            ComputeSessionFleetChaosStep.healRoute(
              fromPeerId: 'node-a',
              toPeerId: 'node-b',
            ),
            ComputeSessionFleetChaosStep.setRouteHoldQueue(
              fromPeerId: 'node-a',
              toPeerId: 'node-b',
              hold: true,
            ),
            ComputeSessionFleetChaosStep.publishDiagnostics(
              peerId: 'node-a',
              atMs: 4000,
            ),
            ComputeSessionFleetChaosStep.publishDiagnostics(
              peerId: 'node-a',
              atMs: 5000,
            ),
            ComputeSessionFleetChaosStep.publishDiagnostics(
              peerId: 'node-a',
              atMs: 6000,
            ),
            ComputeSessionFleetChaosStep.flushHeldRoute(
              fromPeerId: 'node-a',
              toPeerId: 'node-b',
              reverseOrder: true,
            ),
            // Run control cycles on all three peers
            ComputeSessionFleetChaosStep.runControlCycle(
              peerId: 'node-a',
              atMs: 7000,
            ),
            ComputeSessionFleetChaosStep.runControlCycle(
              peerId: 'node-b',
              atMs: 7000,
            ),
            ComputeSessionFleetChaosStep.runControlCycle(
              peerId: 'node-c',
              atMs: 7000,
            ),
          ],
        );

        final report = await ComputeSessionFleetChaosScenarioRunner.run(scenario);

        expect(report.scenarioId, 'chaos-3peer-full');
        expect(report.sessionId, 'sess-40-t1');
        expect(report.peerIds, <String>['node-a', 'node-b', 'node-c']);
        expect(report.stepResults.length, scenario.steps.length);
        expect(report.stepResults.every((r) => r.succeeded), isTrue);

        // Flush step (index 11) should deliver 3 held frames in reverse order
        final flushResult = report.stepResults[11];
        expect(flushResult.kind, ComputeSessionFleetChaosStepKind.flushHeldRoute);
        expect(flushResult.affectedCount, 3);

        // Mesh snapshot collected before close
        expect(report.meshSnapshot['droppedByPartitionCount'], 2);
        expect(report.meshSnapshot['reorderedFlushCount'], 3);
        expect(report.meshSnapshot['isClosed'], isFalse);
        expect(report.meshClosedAfterRun, isTrue);

        // Per-peer summaries sorted by peerId
        expect(
          report.peerSummaries.map((p) => p.peerId).toList(),
          <String>['node-a', 'node-b', 'node-c'],
        );
        final summaryB = report.peerSummaries.firstWhere((p) => p.peerId == 'node-b');
        expect(summaryB.rejectedInboundFrameCount, greaterThanOrEqualTo(2));
        for (final summary in report.peerSummaries) {
          expect(summary.auditTotalRecordedCount, greaterThanOrEqualTo(1));
          expect(sha256Pattern.hasMatch(summary.auditTrailDigest), isTrue);
          expect(summary.auditJson['trailDigest'], summary.auditTrailDigest);
        }

        // Report digest & permanent honesty locks
        expect(sha256Pattern.hasMatch(report.reportDigest), isTrue);
        expect(report.directRtcAvailable, isFalse);
        expect(report.sixPlatformVerified, isFalse);
        expect(report.previewExportConsistent, isFalse);
      },
    );

    test(
      'T2: JSON round-trip serialization and byte-identical deterministic reportDigest across runs',
      () async {
        final original = ComputeSessionFleetChaosScenario(
          scenarioId: 'chaos-deterministic-rt',
          sessionId: 'sess-40-t2',
          peerIds: const <String>['peer-1', 'peer-2'],
          maxHeldPerRoute: 16,
          maxAuditEntriesPerPeer: 32,
          steps: <ComputeSessionFleetChaosStep>[
            ComputeSessionFleetChaosStep.publishDiagnostics(
              peerId: 'peer-1',
              atMs: 100,
            ),
            ComputeSessionFleetChaosStep.setRouteHoldQueue(
              fromPeerId: 'peer-1',
              toPeerId: 'peer-2',
              hold: true,
            ),
            ComputeSessionFleetChaosStep.publishDiagnostics(
              peerId: 'peer-1',
              atMs: 200,
            ),
            ComputeSessionFleetChaosStep.publishDiagnostics(
              peerId: 'peer-1',
              atMs: 300,
            ),
            ComputeSessionFleetChaosStep.flushHeldRoute(
              fromPeerId: 'peer-1',
              toPeerId: 'peer-2',
              reverseOrder: true,
            ),
            ComputeSessionFleetChaosStep.runControlCycle(
              peerId: 'peer-2',
              atMs: 400,
            ),
          ],
        );

        final encoded = jsonEncode(original.toJson());
        final decoded = ComputeSessionFleetChaosScenario.fromJson(
          jsonDecode(encoded) as Map<String, Object?>,
        );

        final report1 = await ComputeSessionFleetChaosScenarioRunner.run(original);
        final report2 = await ComputeSessionFleetChaosScenarioRunner.run(decoded);

        expect(sha256Pattern.hasMatch(report1.reportDigest), isTrue);
        expect(report1.reportDigest, report2.reportDigest);
        expect(jsonEncode(report1.toJson()), jsonEncode(report2.toJson()));
      },
    );

    test(
      'T3: strict fail-closed validation on constructor and fromJson inputs',
      () {
        // Empty scenarioId / sessionId
        expect(
          () => ComputeSessionFleetChaosScenario(
            scenarioId: '   ',
            sessionId: 'sess-1',
            peerIds: const <String>['a', 'b'],
            steps: const <ComputeSessionFleetChaosStep>[],
          ),
          throwsArgumentError,
        );
        expect(
          () => ComputeSessionFleetChaosScenario(
            scenarioId: 'sc-1',
            sessionId: '',
            peerIds: const <String>['a', 'b'],
            steps: const <ComputeSessionFleetChaosStep>[],
          ),
          throwsArgumentError,
        );

        // Fewer than 2 peers / duplicate peerId
        expect(
          () => ComputeSessionFleetChaosScenario(
            scenarioId: 'sc-1',
            sessionId: 'sess-1',
            peerIds: const <String>['a'],
            steps: const <ComputeSessionFleetChaosStep>[],
          ),
          throwsArgumentError,
        );
        expect(
          () => ComputeSessionFleetChaosScenario(
            scenarioId: 'sc-1',
            sessionId: 'sess-1',
            peerIds: const <String>['a', 'a'],
            steps: const <ComputeSessionFleetChaosStep>[],
          ),
          throwsArgumentError,
        );

        // Unknown peer referenced in step
        expect(
          () => ComputeSessionFleetChaosScenario(
            scenarioId: 'sc-1',
            sessionId: 'sess-1',
            peerIds: const <String>['a', 'b'],
            steps: <ComputeSessionFleetChaosStep>[
              ComputeSessionFleetChaosStep.isolatePeer(peerId: 'ghost'),
            ],
          ),
          throwsArgumentError,
        );

        // Self route fromPeerId == toPeerId
        expect(
          () => ComputeSessionFleetChaosStep.partitionRoute(
            fromPeerId: 'a',
            toPeerId: 'a',
          ),
          throwsArgumentError,
        );

        // Negative atMs
        expect(
          () => ComputeSessionFleetChaosStep.publishDiagnostics(
            peerId: 'a',
            atMs: -1,
          ),
          throwsArgumentError,
        );

        // Non-positive capacities
        expect(
          () => ComputeSessionFleetChaosScenario(
            scenarioId: 'sc-1',
            sessionId: 'sess-1',
            peerIds: const <String>['a', 'b'],
            steps: const <ComputeSessionFleetChaosStep>[],
            maxHeldPerRoute: 0,
          ),
          throwsArgumentError,
        );
        expect(
          () => ComputeSessionFleetChaosScenario(
            scenarioId: 'sc-1',
            sessionId: 'sess-1',
            peerIds: const <String>['a', 'b'],
            steps: const <ComputeSessionFleetChaosStep>[],
            maxAuditEntriesPerPeer: 0,
          ),
          throwsArgumentError,
        );

        // Unknown step kind / missing required field in fromJson
        expect(
          () => ComputeSessionFleetChaosStep.fromJson(const <String, Object?>{
            'kind': 'nonExistentKind',
          }),
          throwsArgumentError,
        );
        expect(
          () => ComputeSessionFleetChaosStep.fromJson(const <String, Object?>{
            'kind': 'publishDiagnostics',
            'peerId': 'a',
          }),
          throwsArgumentError,
        );
        expect(
          () => ComputeSessionFleetChaosScenario.fromJson(const <String, Object?>{
            'schemaVersion': 999,
            'scenarioId': 'sc-1',
            'sessionId': 'sess-1',
            'peerIds': <String>['a', 'b'],
            'steps': <Object?>[],
          }),
          throwsArgumentError,
        );
      },
    );

    test(
      'T4: dropHeldRoute exact drop count, detachPeer stops delivery, and meshClosedAfterRun cleanup',
      () async {
        final scenario = ComputeSessionFleetChaosScenario(
          scenarioId: 'chaos-drop-detach',
          sessionId: 'sess-40-t4',
          peerIds: const <String>['node-a', 'node-b', 'node-c'],
          steps: <ComputeSessionFleetChaosStep>[
            ComputeSessionFleetChaosStep.setRouteHoldQueue(
              fromPeerId: 'node-a',
              toPeerId: 'node-b',
              hold: true,
            ),
            ComputeSessionFleetChaosStep.publishDiagnostics(
              peerId: 'node-a',
              atMs: 1000,
            ),
            ComputeSessionFleetChaosStep.publishDiagnostics(
              peerId: 'node-a',
              atMs: 2000,
            ),
            ComputeSessionFleetChaosStep.dropHeldRoute(
              fromPeerId: 'node-a',
              toPeerId: 'node-b',
            ),
            ComputeSessionFleetChaosStep.detachPeer(peerId: 'node-c'),
            ComputeSessionFleetChaosStep.setRouteHoldQueue(
              fromPeerId: 'node-a',
              toPeerId: 'node-b',
              hold: false,
            ),
            ComputeSessionFleetChaosStep.publishDiagnostics(
              peerId: 'node-a',
              atMs: 3000,
            ),
            ComputeSessionFleetChaosStep.runControlCycle(
              peerId: 'node-b',
              atMs: 4000,
            ),
          ],
        );

        final report = await ComputeSessionFleetChaosScenarioRunner.run(scenario);

        // dropHeldRoute (index 3) dropped 2 held frames
        final dropResult = report.stepResults[3];
        expect(dropResult.kind, ComputeSessionFleetChaosStepKind.dropHeldRoute);
        expect(dropResult.succeeded, isTrue);
        expect(dropResult.affectedCount, 2);

        // detachPeer (index 4) succeeded and removed node-c from attachedPeerIds
        final detachResult = report.stepResults[4];
        expect(detachResult.kind, ComputeSessionFleetChaosStepKind.detachPeer);
        expect(detachResult.succeeded, isTrue);
        expect(detachResult.affectedCount, 1);

        final attached = report.meshSnapshot['attachedPeerIds'] as List<Object?>;
        expect(attached, <Object?>['node-a', 'node-b']);

        // node-c only received the 2 frames before detach (at 1000, 2000), NOT the frame at 3000
        final summaryC = report.peerSummaries.firstWhere((p) => p.peerId == 'node-c');
        final summaryB = report.peerSummaries.firstWhere((p) => p.peerId == 'node-b');
        expect(summaryC.acceptedInboundFrameCount, 2);
        expect(summaryB.acceptedInboundFrameCount, 1);

        // Post-run cleanup flag exposed in JSON
        final reportJson = report.toJson();
        expect(reportJson['meshClosedAfterRun'], isTrue);
        expect(reportJson['directRtcAvailable'], isFalse);
        expect(reportJson['sixPlatformVerified'], isFalse);
        expect(reportJson['previewExportConsistent'], isFalse);
      },
    );
  });
}
