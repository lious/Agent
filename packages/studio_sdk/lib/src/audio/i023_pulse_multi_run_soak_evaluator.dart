/// I-023 Slice 5: Pure-Dart multi-run PulseAudio startup/resume underrun
/// intermittency aggregator and soak-gate evaluator.
///
/// Pure Dart, Web-safe: zero `dart:io`, zero `dart:ffi`, zero
/// `package:flutter/`. Importable directly via
/// `package:studio_sdk/src/audio/i023_pulse_multi_run_soak_evaluator.dart`.
///
/// Honesty invariants:
/// - Rejects single-run or `< 5`-run greenwashing (`minRequiredRuns >= 5`).
/// - `clockSource` is always `'pulse-service-noninterpolated'`.
/// - `physicalPresentationVerified` is always `false`.
/// - `i023Closed` is always `false`.
/// - `verifiedOnLinuxNullSinkOnly` is always `true`.
/// - `singleRunPassIsSufficient` is always `false`.
library;

import 'dart:math' as math;

import 'i023_pulse_underrun_phase_classifier.dart';

/// Minimum number of independent soak runs required to avoid single-run
/// greenwashing of intermittent startup/resume underruns.
const int i023MinimumSoakRunsFloor = 5;

/// One independent PulseAudio playback run supplied to
/// [I023PulseMultiRunSoakEvaluator].
final class I023PulseSoakRunInput {
  const I023PulseSoakRunInput({
    required this.runId,
    required this.samples,
  });

  final String runId;
  final List<I023PulsePhaseSample> samples;
}

/// Aggregated multi-run underrun statistics for one [I023PulseLifecyclePhase].
final class I023PulsePhaseSoakSummary {
  const I023PulsePhaseSoakSummary({
    required this.phase,
    required this.affectedRunCount,
    required this.affectedRunIds,
    required this.totalUnderruns,
    required this.maxSingleRunUnderruns,
  });

  final I023PulseLifecyclePhase phase;
  final int affectedRunCount;
  final List<String> affectedRunIds;
  final int totalUnderruns;
  final int maxSingleRunUnderruns;

  Map<String, Object?> toJson() => {
        'phase': phase.name,
        'affectedRunCount': affectedRunCount,
        'affectedRunIds': affectedRunIds,
        'totalUnderruns': totalUnderruns,
        'maxSingleRunUnderruns': maxSingleRunUnderruns,
      };
}

/// Structured, deterministic multi-run soak evaluation report for I-023.
final class I023PulseMultiRunSoakReport {
  static const String schemaId = 'studio.audio.i023MultiRunSoak.v1';

  const I023PulseMultiRunSoakReport({
    required this.totalRuns,
    required this.minRequiredRuns,
    required this.passedRuns,
    required this.failedRuns,
    required this.intermittencyRate,
    required this.soakGatePassed,
    required this.failureReasons,
    required this.phaseSummaries,
  });

  final int totalRuns;
  final int minRequiredRuns;
  final int passedRuns;
  final int failedRuns;
  final double intermittencyRate;
  final bool soakGatePassed;
  final List<String> failureReasons;
  final Map<I023PulseLifecyclePhase, I023PulsePhaseSoakSummary> phaseSummaries;

  String get clockSource => i023ExpectedPulseClockSource;
  bool get physicalPresentationVerified => false;
  bool get i023Closed => false;
  bool get verifiedOnLinuxNullSinkOnly => true;
  bool get singleRunPassIsSufficient => false;

  I023PulsePhaseSoakSummary summaryFor(I023PulseLifecyclePhase phase) =>
      phaseSummaries[phase]!;

  Map<String, Object?> toJson() => {
        'schema': schemaId,
        'totalRuns': totalRuns,
        'minRequiredRuns': minRequiredRuns,
        'passedRuns': passedRuns,
        'failedRuns': failedRuns,
        'intermittencyRate': intermittencyRate,
        'soakGatePassed': soakGatePassed,
        'failureReasons': failureReasons,
        'clockSource': clockSource,
        'physicalPresentationVerified': physicalPresentationVerified,
        'i023Closed': i023Closed,
        'verifiedOnLinuxNullSinkOnly': verifiedOnLinuxNullSinkOnly,
        'singleRunPassIsSufficient': singleRunPassIsSufficient,
        'phaseSummaries': {
          for (final phase in I023PulseLifecyclePhase.values)
            phase.name: phaseSummaries[phase]!.toJson(),
        },
      };
}

/// Pure-Dart fail-closed multi-run soak evaluator composing
/// [I023PulseUnderrunPhaseClassifier.evaluate].
final class I023PulseMultiRunSoakEvaluator {
  I023PulseMultiRunSoakEvaluator._();

  static I023PulseMultiRunSoakReport evaluate(
    List<I023PulseSoakRunInput> runs, {
    int minRequiredRuns = i023MinimumSoakRunsFloor,
  }) {
    if (minRequiredRuns < i023MinimumSoakRunsFloor) {
      throw ArgumentError.value(
        minRequiredRuns,
        'minRequiredRuns',
        'Must be >= $i023MinimumSoakRunsFloor to prevent single-run greenwashing.',
      );
    }

    final seenRunIds = <String>{};
    for (final run in runs) {
      final trimmed = run.runId.trim();
      if (trimmed.isEmpty) {
        throw ArgumentError.value(
          run.runId,
          'runId',
          'Run identifier must be non-empty.',
        );
      }
      if (!seenRunIds.add(trimmed)) {
        throw ArgumentError.value(
          run.runId,
          'runId',
          'Duplicate runId "$trimmed" is not allowed.',
        );
      }
    }

    final affectedByPhase = <I023PulseLifecyclePhase, Set<String>>{
      for (final phase in I023PulseLifecyclePhase.values) phase: <String>{},
    };
    final totalUnderrunsByPhase = <I023PulseLifecyclePhase, int>{
      for (final phase in I023PulseLifecyclePhase.values) phase: 0,
    };
    final maxSingleRunByPhase = <I023PulseLifecyclePhase, int>{
      for (final phase in I023PulseLifecyclePhase.values) phase: 0,
    };

    var passedRuns = 0;
    var failedRuns = 0;
    final failureReasonSet = <String>{};

    for (final run in runs) {
      final runId = run.runId.trim();
      I023PulseUnderrunPhaseReport phaseReport;
      try {
        phaseReport = I023PulseUnderrunPhaseClassifier.evaluate(run.samples);
      } on ArgumentError {
        failedRuns++;
        failureReasonSet.add('INVALID_RUN_TELEMETRY:$runId');
        continue;
      }

      if (phaseReport.passed &&
          phaseReport.totalNewUnderruns == 0 &&
          !phaseReport.unrecoveredStallDetected) {
        passedRuns++;
      } else {
        failedRuns++;
        if (phaseReport.unrecoveredStallDetected) {
          failureReasonSet.add('UNRECOVERED_STALL_DETECTED:$runId');
        }
      }

      for (final phase in I023PulseLifecyclePhase.values) {
        final bucket = phaseReport.bucketFor(phase);
        if (bucket.underrunEvents > 0 || bucket.unrecoveredStalls > 0) {
          affectedByPhase[phase]!.add(runId);
          totalUnderrunsByPhase[phase] =
              totalUnderrunsByPhase[phase]! + bucket.underrunEvents;
          maxSingleRunByPhase[phase] = math.max(
            maxSingleRunByPhase[phase]!,
            bucket.underrunEvents,
          );
          failureReasonSet.add('INTERMITTENT_UNDERRUN_DETECTED:${phase.name}');
        }
      }
    }

    final totalRuns = runs.length;
    if (totalRuns < minRequiredRuns) {
      failureReasonSet.add('INSUFFICIENT_SOAK_RUNS');
    }

    final intermittencyRate =
        totalRuns == 0 ? 1.0 : failedRuns / totalRuns.toDouble();
    final sortedFailureReasons = failureReasonSet.toList()..sort();
    final soakGatePassed =
        totalRuns >= minRequiredRuns && failedRuns == 0 && sortedFailureReasons.isEmpty;

    final phaseSummaries = <I023PulseLifecyclePhase, I023PulsePhaseSoakSummary>{
      for (final phase in I023PulseLifecyclePhase.values)
        phase: I023PulsePhaseSoakSummary(
          phase: phase,
          affectedRunCount: affectedByPhase[phase]!.length,
          affectedRunIds: List<String>.unmodifiable(
            affectedByPhase[phase]!.toList()..sort(),
          ),
          totalUnderruns: totalUnderrunsByPhase[phase]!,
          maxSingleRunUnderruns: maxSingleRunByPhase[phase]!,
        ),
    };

    return I023PulseMultiRunSoakReport(
      totalRuns: totalRuns,
      minRequiredRuns: minRequiredRuns,
      passedRuns: passedRuns,
      failedRuns: failedRuns,
      intermittencyRate: intermittencyRate,
      soakGatePassed: soakGatePassed,
      failureReasons: List<String>.unmodifiable(sortedFailureReasons),
      phaseSummaries: Map<I023PulseLifecyclePhase,
          I023PulsePhaseSoakSummary>.unmodifiable(phaseSummaries),
    );
  }
}
