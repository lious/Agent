/// XD10 Batch 41: Deterministic multi-scenario chaos regression suite & diff
/// engine built strictly on top of [ComputeSessionFleetChaosScenarioRunner].
///
/// Pure Dart, zero I/O, zero Flutter UI dependencies, zero wall-clock/timers.
/// Cloud Linux local unit-test scope only:
/// - `directRtcAvailable` is permanently `false` (managed network policy).
/// - `sixPlatformVerified` is permanently `false`.
/// - `previewExportConsistent` is permanently `false`.
library;

import 'dart:convert';

import 'package:crypto/crypto.dart' as crypto;

import 'compute_session_fleet_chaos_scenario_runner.dart';

/// Immutable manifest describing a deterministic batch of chaos scenarios.
class ComputeSessionFleetChaosSuiteManifest {
  ComputeSessionFleetChaosSuiteManifest({
    required String suiteId,
    required List<ComputeSessionFleetChaosScenario> scenarios,
  }) : suiteId = _requireNonEmpty(suiteId, 'suiteId'),
       scenarios = _validateAndSortScenarios(scenarios);

  /// JSON schema version for suite manifests.
  static const int schemaVersion = 1;

  /// Canonical non-empty suite identifier.
  final String suiteId;

  /// Scenarios sorted lexicographically by [ComputeSessionFleetChaosScenario.scenarioId].
  final List<ComputeSessionFleetChaosScenario> scenarios;

  /// Built-in 3-scenario canonical regression preset covering hold/reorder,
  /// drop/detach, and partition/isolate/recovery.
  factory ComputeSessionFleetChaosSuiteManifest.standardPreset({
    String suiteId = 'xd10-standard-chaos-suite-v1',
  }) {
    return ComputeSessionFleetChaosSuiteManifest(
      suiteId: suiteId,
      scenarios: <ComputeSessionFleetChaosScenario>[
        // 1. 2-peer hold + reverse-order flush + control cycle + release hold
        ComputeSessionFleetChaosScenario(
          scenarioId: 'preset-2peer-hold-reorder',
          sessionId: 'sess-preset-hold-reorder',
          peerIds: const <String>['node-a', 'node-b'],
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
              atMs: 1100,
            ),
            ComputeSessionFleetChaosStep.flushHeldRoute(
              fromPeerId: 'node-a',
              toPeerId: 'node-b',
              reverseOrder: true,
            ),
            ComputeSessionFleetChaosStep.runControlCycle(
              peerId: 'node-b',
              atMs: 1200,
            ),
            ComputeSessionFleetChaosStep.setRouteHoldQueue(
              fromPeerId: 'node-a',
              toPeerId: 'node-b',
              hold: false,
            ),
          ],
        ),
        // 2. 3-peer hold + dropHeldRoute + detachPeer + surviving peer cycle
        ComputeSessionFleetChaosScenario(
          scenarioId: 'preset-3peer-drop-detach',
          sessionId: 'sess-preset-drop-detach',
          peerIds: const <String>['node-a', 'node-b', 'node-c'],
          steps: <ComputeSessionFleetChaosStep>[
            ComputeSessionFleetChaosStep.setRouteHoldQueue(
              fromPeerId: 'node-a',
              toPeerId: 'node-c',
              hold: true,
            ),
            ComputeSessionFleetChaosStep.publishDiagnostics(
              peerId: 'node-a',
              atMs: 2000,
            ),
            ComputeSessionFleetChaosStep.dropHeldRoute(
              fromPeerId: 'node-a',
              toPeerId: 'node-c',
            ),
            ComputeSessionFleetChaosStep.detachPeer(peerId: 'node-c'),
            ComputeSessionFleetChaosStep.publishDiagnostics(
              peerId: 'node-b',
              atMs: 2100,
            ),
            ComputeSessionFleetChaosStep.runControlCycle(
              peerId: 'node-a',
              atMs: 2200,
            ),
          ],
        ),
        // 3. 3-peer partition + isolatePeer + healRoute + restorePeer + recovery
        ComputeSessionFleetChaosScenario(
          scenarioId: 'preset-3peer-partition-isolate-recovery',
          sessionId: 'sess-preset-partition',
          peerIds: const <String>['node-a', 'node-b', 'node-c'],
          steps: <ComputeSessionFleetChaosStep>[
            ComputeSessionFleetChaosStep.partitionRoute(
              fromPeerId: 'node-a',
              toPeerId: 'node-c',
            ),
            ComputeSessionFleetChaosStep.isolatePeer(peerId: 'node-b'),
            ComputeSessionFleetChaosStep.publishDiagnostics(
              peerId: 'node-a',
              atMs: 3000,
            ),
            ComputeSessionFleetChaosStep.healRoute(
              fromPeerId: 'node-a',
              toPeerId: 'node-c',
            ),
            ComputeSessionFleetChaosStep.restorePeer(peerId: 'node-b'),
            ComputeSessionFleetChaosStep.publishDiagnostics(
              peerId: 'node-b',
              atMs: 3100,
            ),
            ComputeSessionFleetChaosStep.runControlCycle(
              peerId: 'node-c',
              atMs: 3200,
            ),
          ],
        ),
      ],
    );
  }

  /// Strictly decodes a JSON manifest, failing closed on any invalid field.
  factory ComputeSessionFleetChaosSuiteManifest.fromJson(
    Map<String, Object?> json,
  ) {
    final version = json['schemaVersion'];
    if (version is! int || version != schemaVersion) {
      throw ArgumentError.value(
        version,
        'schemaVersion',
        'Expected integer schemaVersion == $schemaVersion',
      );
    }
    final rawSuiteId = json['suiteId'];
    if (rawSuiteId is! String) {
      throw ArgumentError.value(rawSuiteId, 'suiteId', 'Must be a String');
    }
    final rawScenarios = json['scenarios'];
    if (rawScenarios is! List<Object?>) {
      throw ArgumentError.value(
        rawScenarios,
        'scenarios',
        'Must be a non-empty JSON list',
      );
    }
    final decoded = <ComputeSessionFleetChaosScenario>[];
    for (var i = 0; i < rawScenarios.length; i++) {
      final item = rawScenarios[i];
      if (item is! Map<Object?, Object?>) {
        throw ArgumentError.value(
          item,
          'scenarios[$i]',
          'Scenario entry must be a JSON object',
        );
      }
      final mapped = <String, Object?>{};
      for (final entry in item.entries) {
        if (entry.key is! String) {
          throw ArgumentError.value(
            entry.key,
            'scenarios[$i]',
            'Scenario keys must be strings',
          );
        }
        mapped[entry.key as String] = entry.value;
      }
      decoded.add(ComputeSessionFleetChaosScenario.fromJson(mapped));
    }
    return ComputeSessionFleetChaosSuiteManifest(
      suiteId: rawSuiteId,
      scenarios: decoded,
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'schemaVersion': schemaVersion,
    'suiteId': suiteId,
    'scenarios': scenarios.map((s) => s.toJson()).toList(growable: false),
  };

  static List<ComputeSessionFleetChaosScenario> _validateAndSortScenarios(
    List<ComputeSessionFleetChaosScenario> scenarios,
  ) {
    if (scenarios.isEmpty) {
      throw ArgumentError.value(
        scenarios,
        'scenarios',
        'Suite manifest must contain at least one scenario',
      );
    }
    final seenIds = <String>{};
    for (final s in scenarios) {
      if (!seenIds.add(s.scenarioId)) {
        throw ArgumentError.value(
          s.scenarioId,
          'scenarios',
          'Duplicate scenarioId "${s.scenarioId}" in suite manifest',
        );
      }
    }
    final sorted = List<ComputeSessionFleetChaosScenario>.of(scenarios)
      ..sort((a, b) => a.scenarioId.compareTo(b.scenarioId));
    return List<ComputeSessionFleetChaosScenario>.unmodifiable(sorted);
  }
}

/// Summary entry for a single scenario executed inside a regression suite.
class ComputeSessionFleetChaosSuiteEntry {
  const ComputeSessionFleetChaosSuiteEntry._({
    required this.scenarioId,
    required this.report,
    required this.allStepsSucceeded,
    required this.stepCount,
    required this.rejectedInboundFrameCount,
    required this.meshClosedAfterRun,
    required this.reportDigest,
  });

  final String scenarioId;
  final ComputeSessionFleetChaosReport report;
  final bool allStepsSucceeded;
  final int stepCount;
  final int rejectedInboundFrameCount;
  final bool meshClosedAfterRun;
  final String reportDigest;

  Map<String, Object?> toJson() => <String, Object?>{
    'scenarioId': scenarioId,
    'allStepsSucceeded': allStepsSucceeded,
    'stepCount': stepCount,
    'rejectedInboundFrameCount': rejectedInboundFrameCount,
    'meshClosedAfterRun': meshClosedAfterRun,
    'reportDigest': reportDigest,
    'report': report.toJson(),
  };
}

/// Immutable report produced by [ComputeSessionFleetChaosRegressionSuite.run].
class ComputeSessionFleetChaosSuiteReport {
  const ComputeSessionFleetChaosSuiteReport._({
    required this.suiteId,
    required this.entries,
    required this.scenarioCount,
    required this.allScenariosSucceeded,
    required this.totalStepCount,
    required this.totalRejectedInboundFrames,
    required this.suiteDigest,
  });

  /// JSON schema version for suite reports.
  static const int schemaVersion = 1;

  final String suiteId;

  /// Entries sorted lexicographically by [ComputeSessionFleetChaosSuiteEntry.scenarioId].
  final List<ComputeSessionFleetChaosSuiteEntry> entries;

  final int scenarioCount;
  final bool allScenariosSucceeded;
  final int totalStepCount;
  final int totalRejectedInboundFrames;

  /// Lowercase 64-hex SHA-256 over canonical sorted suite metadata & entries.
  final String suiteDigest;

  /// Permanent honesty locks.
  bool get directRtcAvailable => false;
  bool get sixPlatformVerified => false;
  bool get previewExportConsistent => false;

  Map<String, Object?> toJson() => <String, Object?>{
    'schemaVersion': schemaVersion,
    'suiteId': suiteId,
    'scenarioCount': scenarioCount,
    'allScenariosSucceeded': allScenariosSucceeded,
    'totalStepCount': totalStepCount,
    'totalRejectedInboundFrames': totalRejectedInboundFrames,
    'entries': entries.map((e) => e.toJson()).toList(growable: false),
    'suiteDigest': suiteDigest,
    'directRtcAvailable': directRtcAvailable,
    'sixPlatformVerified': sixPlatformVerified,
    'previewExportConsistent': previewExportConsistent,
  };
}

/// Per-scenario drift details between a baseline and candidate suite report.
class ComputeSessionFleetChaosScenarioDrift {
  const ComputeSessionFleetChaosScenarioDrift._({
    required this.scenarioId,
    required this.baselineDigest,
    required this.candidateDigest,
    required this.baselineAllStepsSucceeded,
    required this.candidateAllStepsSucceeded,
    required this.stepCountDelta,
    required this.rejectedInboundDelta,
  });

  final String scenarioId;
  final String baselineDigest;
  final String candidateDigest;
  final bool baselineAllStepsSucceeded;
  final bool candidateAllStepsSucceeded;
  final int stepCountDelta;
  final int rejectedInboundDelta;

  /// True iff baseline passed all steps while candidate failed at least one step.
  bool get isStepSuccessRegression =>
      baselineAllStepsSucceeded && !candidateAllStepsSucceeded;

  Map<String, Object?> toJson() => <String, Object?>{
    'scenarioId': scenarioId,
    'baselineDigest': baselineDigest,
    'candidateDigest': candidateDigest,
    'baselineAllStepsSucceeded': baselineAllStepsSucceeded,
    'candidateAllStepsSucceeded': candidateAllStepsSucceeded,
    'isStepSuccessRegression': isStepSuccessRegression,
    'stepCountDelta': stepCountDelta,
    'rejectedInboundDelta': rejectedInboundDelta,
  };
}

/// Immutable structural diff between two [ComputeSessionFleetChaosSuiteReport]s.
class ComputeSessionFleetChaosSuiteDiff {
  const ComputeSessionFleetChaosSuiteDiff._({
    required this.baselineSuiteId,
    required this.candidateSuiteId,
    required this.isIdentical,
    required this.addedScenarioIds,
    required this.removedScenarioIds,
    required this.driftedScenarios,
    required this.unchangedScenarioIds,
    required this.hasStepSuccessRegression,
    required this.diffDigest,
  });

  /// JSON schema version for suite diffs.
  static const int schemaVersion = 1;

  final String baselineSuiteId;
  final String candidateSuiteId;

  /// True iff no scenarios were added, removed, or drifted in digest.
  final bool isIdentical;

  final List<String> addedScenarioIds;
  final List<String> removedScenarioIds;
  final List<ComputeSessionFleetChaosScenarioDrift> driftedScenarios;
  final List<String> unchangedScenarioIds;

  /// True iff at least one shared scenario regressed from all-pass to any-fail.
  final bool hasStepSuccessRegression;

  /// Lowercase 64-hex SHA-256 over canonical diff payload.
  final String diffDigest;

  /// Permanent honesty locks.
  bool get directRtcAvailable => false;
  bool get sixPlatformVerified => false;
  bool get previewExportConsistent => false;

  Map<String, Object?> toJson() => <String, Object?>{
    'schemaVersion': schemaVersion,
    'baselineSuiteId': baselineSuiteId,
    'candidateSuiteId': candidateSuiteId,
    'isIdentical': isIdentical,
    'addedScenarioIds': addedScenarioIds,
    'removedScenarioIds': removedScenarioIds,
    'driftedScenarios': driftedScenarios
        .map((d) => d.toJson())
        .toList(growable: false),
    'unchangedScenarioIds': unchangedScenarioIds,
    'hasStepSuccessRegression': hasStepSuccessRegression,
    'diffDigest': diffDigest,
    'directRtcAvailable': directRtcAvailable,
    'sixPlatformVerified': sixPlatformVerified,
    'previewExportConsistent': previewExportConsistent,
  };
}

/// Deterministic batch runner and regression comparator for XD10 chaos suites.
class ComputeSessionFleetChaosRegressionSuite {
  const ComputeSessionFleetChaosRegressionSuite._();

  /// Sequentially runs every scenario in [manifest] in sorted `scenarioId`
  /// order, aggregates totals, and computes a canonical order-invariant
  /// [ComputeSessionFleetChaosSuiteReport.suiteDigest].
  static Future<ComputeSessionFleetChaosSuiteReport> run(
    ComputeSessionFleetChaosSuiteManifest manifest,
  ) async {
    final entries = <ComputeSessionFleetChaosSuiteEntry>[];
    var allSucceeded = true;
    var totalSteps = 0;
    var totalRejected = 0;

    for (final scenario in manifest.scenarios) {
      final report = await ComputeSessionFleetChaosScenarioRunner.run(scenario);
      final scenarioSucceeded = report.stepResults.every((r) => r.succeeded);
      final scenarioRejected = report.peerSummaries.fold<int>(
        0,
        (sum, summary) => sum + summary.rejectedInboundFrameCount,
      );

      if (!scenarioSucceeded || !report.meshClosedAfterRun) {
        allSucceeded = false;
      }
      totalSteps += report.stepResults.length;
      totalRejected += scenarioRejected;

      entries.add(
        ComputeSessionFleetChaosSuiteEntry._(
          scenarioId: report.scenarioId,
          report: report,
          allStepsSucceeded: scenarioSucceeded,
          stepCount: report.stepResults.length,
          rejectedInboundFrameCount: scenarioRejected,
          meshClosedAfterRun: report.meshClosedAfterRun,
          reportDigest: report.reportDigest,
        ),
      );
    }

    final frozenEntries = List<ComputeSessionFleetChaosSuiteEntry>.unmodifiable(
      entries,
    );
    final digestPayload = <String, Object?>{
      'schemaVersion': ComputeSessionFleetChaosSuiteReport.schemaVersion,
      'suiteId': manifest.suiteId,
      'scenarioCount': frozenEntries.length,
      'allScenariosSucceeded': allSucceeded,
      'totalStepCount': totalSteps,
      'totalRejectedInboundFrames': totalRejected,
      'entries': frozenEntries
          .map(
            (e) => <String, Object?>{
              'scenarioId': e.scenarioId,
              'allStepsSucceeded': e.allStepsSucceeded,
              'stepCount': e.stepCount,
              'rejectedInboundFrameCount': e.rejectedInboundFrameCount,
              'meshClosedAfterRun': e.meshClosedAfterRun,
              'reportDigest': e.reportDigest,
            },
          )
          .toList(growable: false),
      'directRtcAvailable': false,
      'sixPlatformVerified': false,
      'previewExportConsistent': false,
    };
    final suiteDigest = _sha256Hex(jsonEncode(digestPayload));

    return ComputeSessionFleetChaosSuiteReport._(
      suiteId: manifest.suiteId,
      entries: frozenEntries,
      scenarioCount: frozenEntries.length,
      allScenariosSucceeded: allSucceeded,
      totalStepCount: totalSteps,
      totalRejectedInboundFrames: totalRejected,
      suiteDigest: suiteDigest,
    );
  }

  /// Deterministically compares [baseline] against [candidate] by `scenarioId`.
  static ComputeSessionFleetChaosSuiteDiff compare({
    required ComputeSessionFleetChaosSuiteReport baseline,
    required ComputeSessionFleetChaosSuiteReport candidate,
  }) {
    final baseById = <String, ComputeSessionFleetChaosSuiteEntry>{
      for (final e in baseline.entries) e.scenarioId: e,
    };
    final candById = <String, ComputeSessionFleetChaosSuiteEntry>{
      for (final e in candidate.entries) e.scenarioId: e,
    };

    final allIds = <String>{...baseById.keys, ...candById.keys}.toList()..sort();

    final added = <String>[];
    final removed = <String>[];
    final unchanged = <String>[];
    final drifted = <ComputeSessionFleetChaosScenarioDrift>[];
    var hasRegression = false;

    for (final id in allIds) {
      final base = baseById[id];
      final cand = candById[id];
      if (base == null && cand != null) {
        added.add(id);
      } else if (base != null && cand == null) {
        removed.add(id);
      } else if (base != null && cand != null) {
        if (base.reportDigest == cand.reportDigest) {
          unchanged.add(id);
        } else {
          final drift = ComputeSessionFleetChaosScenarioDrift._(
            scenarioId: id,
            baselineDigest: base.reportDigest,
            candidateDigest: cand.reportDigest,
            baselineAllStepsSucceeded: base.allStepsSucceeded,
            candidateAllStepsSucceeded: cand.allStepsSucceeded,
            stepCountDelta: cand.stepCount - base.stepCount,
            rejectedInboundDelta:
                cand.rejectedInboundFrameCount - base.rejectedInboundFrameCount,
          );
          if (drift.isStepSuccessRegression) {
            hasRegression = true;
          }
          drifted.add(drift);
        }
      }
    }

    final isIdentical = added.isEmpty && removed.isEmpty && drifted.isEmpty;
    final frozenAdded = List<String>.unmodifiable(added);
    final frozenRemoved = List<String>.unmodifiable(removed);
    final frozenUnchanged = List<String>.unmodifiable(unchanged);
    final frozenDrifted =
        List<ComputeSessionFleetChaosScenarioDrift>.unmodifiable(drifted);

    final diffPayload = <String, Object?>{
      'schemaVersion': ComputeSessionFleetChaosSuiteDiff.schemaVersion,
      'baselineSuiteId': baseline.suiteId,
      'candidateSuiteId': candidate.suiteId,
      'isIdentical': isIdentical,
      'addedScenarioIds': frozenAdded,
      'removedScenarioIds': frozenRemoved,
      'driftedScenarios': frozenDrifted
          .map((d) => d.toJson())
          .toList(growable: false),
      'unchangedScenarioIds': frozenUnchanged,
      'hasStepSuccessRegression': hasRegression,
      'directRtcAvailable': false,
      'sixPlatformVerified': false,
      'previewExportConsistent': false,
    };
    final diffDigest = _sha256Hex(jsonEncode(diffPayload));

    return ComputeSessionFleetChaosSuiteDiff._(
      baselineSuiteId: baseline.suiteId,
      candidateSuiteId: candidate.suiteId,
      isIdentical: isIdentical,
      addedScenarioIds: frozenAdded,
      removedScenarioIds: frozenRemoved,
      driftedScenarios: frozenDrifted,
      unchangedScenarioIds: frozenUnchanged,
      hasStepSuccessRegression: hasRegression,
      diffDigest: diffDigest,
    );
  }
}

String _requireNonEmpty(String value, String name) {
  final trimmed = value.trim();
  if (trimmed.isEmpty) {
    throw ArgumentError.value(value, name, '$name must be non-empty');
  }
  return trimmed;
}

String _sha256Hex(String input) =>
    crypto.sha256.convert(utf8.encode(input)).toString();
