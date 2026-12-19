import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:studio_peer_ui/compute_session_fleet_chaos_regression_suite.dart';
import 'package:studio_peer_ui/compute_session_fleet_chaos_scenario_runner.dart';

void main() {
  final sha256Pattern = RegExp(r'^[0-9a-f]{64}$');

  group('XD10 Batch 41: ComputeSessionFleetChaosRegressionSuite', () {
    test(
      'T1: standardPreset() runs 3 canonical scenarios with sorted entries, digests, and honesty locks',
      () async {
        final manifest = ComputeSessionFleetChaosSuiteManifest.standardPreset();
        expect(manifest.suiteId, 'xd10-standard-chaos-suite-v1');
        expect(
          manifest.scenarios.map((s) => s.scenarioId).toList(),
          <String>[
            'preset-2peer-hold-reorder',
            'preset-3peer-drop-detach',
            'preset-3peer-partition-isolate-recovery',
          ],
        );

        final report = await ComputeSessionFleetChaosRegressionSuite.run(manifest);

        expect(report.suiteId, 'xd10-standard-chaos-suite-v1');
        expect(report.scenarioCount, 3);
        expect(report.allScenariosSucceeded, isTrue);
        expect(report.totalStepCount, greaterThanOrEqualTo(15));
        expect(report.totalRejectedInboundFrames, greaterThanOrEqualTo(0));
        expect(
          report.entries.map((e) => e.scenarioId).toList(),
          <String>[
            'preset-2peer-hold-reorder',
            'preset-3peer-drop-detach',
            'preset-3peer-partition-isolate-recovery',
          ],
        );
        for (final entry in report.entries) {
          expect(entry.allStepsSucceeded, isTrue);
          expect(entry.meshClosedAfterRun, isTrue);
          expect(sha256Pattern.hasMatch(entry.reportDigest), isTrue);
          expect(entry.report.reportDigest, entry.reportDigest);
        }

        expect(sha256Pattern.hasMatch(report.suiteDigest), isTrue);
        expect(report.directRtcAvailable, isFalse);
        expect(report.sixPlatformVerified, isFalse);
        expect(report.previewExportConsistent, isFalse);

        final json = report.toJson();
        expect(json['schemaVersion'], ComputeSessionFleetChaosSuiteReport.schemaVersion);
        expect(json['suiteDigest'], report.suiteDigest);
        expect(json['directRtcAvailable'], isFalse);
        expect(json['sixPlatformVerified'], isFalse);
        expect(json['previewExportConsistent'], isFalse);
      },
    );

    test(
      'T2: JSON round-trip and input-order-invariant byte-identical suiteDigest',
      () async {
        final preset = ComputeSessionFleetChaosSuiteManifest.standardPreset(
          suiteId: 'custom-suite-rt',
        );
        // Reverse scenario input order and round-trip through JSON
        final reordered = ComputeSessionFleetChaosSuiteManifest(
          suiteId: 'custom-suite-rt',
          scenarios: preset.scenarios.reversed.toList(),
        );
        final decoded = ComputeSessionFleetChaosSuiteManifest.fromJson(
          jsonDecode(jsonEncode(reordered.toJson())) as Map<String, Object?>,
        );

        final report1 = await ComputeSessionFleetChaosRegressionSuite.run(preset);
        final report2 = await ComputeSessionFleetChaosRegressionSuite.run(decoded);

        expect(report1.suiteDigest, report2.suiteDigest);
        expect(jsonEncode(report1.toJson()), jsonEncode(report2.toJson()));
      },
    );

    test(
      'T3: compare() detects identical runs, added/removed scenarios, digest drifts, deltas, and step regression',
      () async {
        final baseManifest = ComputeSessionFleetChaosSuiteManifest.standardPreset(
          suiteId: 'baseline-v1',
        );
        final baseReport1 = await ComputeSessionFleetChaosRegressionSuite.run(
          baseManifest,
        );
        final baseReport2 = await ComputeSessionFleetChaosRegressionSuite.run(
          baseManifest,
        );

        final identicalDiff = ComputeSessionFleetChaosRegressionSuite.compare(
          baseline: baseReport1,
          candidate: baseReport2,
        );
        expect(identicalDiff.isIdentical, isTrue);
        expect(identicalDiff.addedScenarioIds, isEmpty);
        expect(identicalDiff.removedScenarioIds, isEmpty);
        expect(identicalDiff.driftedScenarios, isEmpty);
        expect(identicalDiff.unchangedScenarioIds.length, 3);
        expect(identicalDiff.hasStepSuccessRegression, isFalse);
        expect(sha256Pattern.hasMatch(identicalDiff.diffDigest), isTrue);
        expect(identicalDiff.directRtcAvailable, isFalse);
        expect(identicalDiff.sixPlatformVerified, isFalse);
        expect(identicalDiff.previewExportConsistent, isFalse);

        // Candidate: keep preset-2peer-hold-reorder unchanged,
        // remove preset-3peer-partition-isolate-recovery,
        // mutate preset-3peer-drop-detach to include a second detachPeer (step regression),
        // and add a new scenario 'candidate-only-scenario'.
        final unchangedScenario = baseManifest.scenarios.firstWhere(
          (s) => s.scenarioId == 'preset-2peer-hold-reorder',
        );
        final regressedScenario = ComputeSessionFleetChaosScenario(
          scenarioId: 'preset-3peer-drop-detach',
          sessionId: 'sess-preset-drop-detach',
          peerIds: const <String>['node-a', 'node-b', 'node-c'],
          steps: <ComputeSessionFleetChaosStep>[
            ComputeSessionFleetChaosStep.detachPeer(peerId: 'node-c'),
            ComputeSessionFleetChaosStep.detachPeer(peerId: 'node-c'),
          ],
        );
        final addedScenario = ComputeSessionFleetChaosScenario(
          scenarioId: 'candidate-only-scenario',
          sessionId: 'sess-candidate-only',
          peerIds: const <String>['node-x', 'node-y'],
          steps: <ComputeSessionFleetChaosStep>[
            ComputeSessionFleetChaosStep.publishDiagnostics(
              peerId: 'node-x',
              atMs: 500,
            ),
            ComputeSessionFleetChaosStep.runControlCycle(
              peerId: 'node-y',
              atMs: 600,
            ),
          ],
        );

        final candidateReport = await ComputeSessionFleetChaosRegressionSuite.run(
          ComputeSessionFleetChaosSuiteManifest(
            suiteId: 'candidate-v2',
            scenarios: <ComputeSessionFleetChaosScenario>[
              unchangedScenario,
              regressedScenario,
              addedScenario,
            ],
          ),
        );

        final diff = ComputeSessionFleetChaosRegressionSuite.compare(
          baseline: baseReport1,
          candidate: candidateReport,
        );

        expect(diff.isIdentical, isFalse);
        expect(diff.addedScenarioIds, <String>['candidate-only-scenario']);
        expect(
          diff.removedScenarioIds,
          <String>['preset-3peer-partition-isolate-recovery'],
        );
        expect(diff.unchangedScenarioIds, <String>['preset-2peer-hold-reorder']);
        expect(diff.driftedScenarios.length, 1);

        final drift = diff.driftedScenarios.single;
        expect(drift.scenarioId, 'preset-3peer-drop-detach');
        expect(drift.baselineDigest, isNot(drift.candidateDigest));
        expect(drift.baselineAllStepsSucceeded, isTrue);
        expect(drift.candidateAllStepsSucceeded, isFalse);
        expect(diff.hasStepSuccessRegression, isTrue);
        expect(sha256Pattern.hasMatch(diff.diffDigest), isTrue);

        final diffJson = diff.toJson();
        expect(diffJson['diffDigest'], diff.diffDigest);
        expect(diffJson['hasStepSuccessRegression'], isTrue);
        expect(diffJson['directRtcAvailable'], isFalse);
        expect(diffJson['sixPlatformVerified'], isFalse);
        expect(diffJson['previewExportConsistent'], isFalse);
      },
    );

    test(
      'T4: strict fail-closed validation on constructor and fromJson inputs',
      () {
        final sample = ComputeSessionFleetChaosScenario(
          scenarioId: 'sc-1',
          sessionId: 'sess-1',
          peerIds: const <String>['a', 'b'],
          steps: const <ComputeSessionFleetChaosStep>[],
        );

        // Blank suiteId
        expect(
          () => ComputeSessionFleetChaosSuiteManifest(
            suiteId: '   ',
            scenarios: <ComputeSessionFleetChaosScenario>[sample],
          ),
          throwsArgumentError,
        );

        // Empty scenarios
        expect(
          () => ComputeSessionFleetChaosSuiteManifest(
            suiteId: 'suite-1',
            scenarios: const <ComputeSessionFleetChaosScenario>[],
          ),
          throwsArgumentError,
        );

        // Duplicate scenarioId
        expect(
          () => ComputeSessionFleetChaosSuiteManifest(
            suiteId: 'suite-1',
            scenarios: <ComputeSessionFleetChaosScenario>[sample, sample],
          ),
          throwsArgumentError,
        );

        // Wrong schemaVersion in fromJson
        expect(
          () => ComputeSessionFleetChaosSuiteManifest.fromJson(
            <String, Object?>{
              'schemaVersion': 99,
              'suiteId': 'suite-1',
              'scenarios': <Object?>[sample.toJson()],
            },
          ),
          throwsArgumentError,
        );

        // Non-list scenarios in fromJson
        expect(
          () => ComputeSessionFleetChaosSuiteManifest.fromJson(
            const <String, Object?>{
              'schemaVersion': 1,
              'suiteId': 'suite-1',
              'scenarios': 'not-a-list',
            },
          ),
          throwsArgumentError,
        );
      },
    );
  });
}
