/// I-023 Slice 6: Pure-Dart baseline vs candidate multi-run PulseAudio soak
/// regression comparator across all [I023PulseLifecyclePhase] phases.
///
/// Pure Dart, Web-safe: zero platform I/O, FFI, or UI framework imports.
/// Importable directly via
/// `package:studio_sdk/src/audio/i023_pulse_soak_trend_comparator.dart`
/// without touching the `studio_sdk.dart` barrel.
///
/// Anti-greenwashing & honesty invariants:
/// - Either side having `< 5` runs (`totalRuns < 5` or `minRequiredRuns < 5`)
///   forces `verdict == I023SoakTrendVerdict.insufficientEvidence`.
/// - Any single-phase regression forces `verdict == I023SoakTrendVerdict.regressed`
///   and cannot be masked by net-total reductions in other phases.
/// - `clockSource` is always `'pulse-service-noninterpolated'`.
/// - `physicalPresentationVerified` is always `false`.
/// - `i023Closed` is always `false`.
/// - `verifiedOnLinuxNullSinkOnly` is always `true`.
/// - `singleRunPassIsSufficient` is always `false`.
/// - `provesPhysicalHardwareFix` is always `false`.
library;

import 'i023_pulse_multi_run_soak_evaluator.dart';
import 'i023_pulse_underrun_phase_classifier.dart';

/// Overall trend verdict comparing baseline vs candidate multi-run Pulse soak reports.
enum I023SoakTrendVerdict {
  improved,
  unchanged,
  regressed,
  insufficientEvidence,
}

/// Per-lifecycle-phase delta between baseline and candidate soak reports.
final class I023PhaseTrendDelta {
  const I023PhaseTrendDelta({
    required this.phase,
    required this.baselineAffectedRunCount,
    required this.candidateAffectedRunCount,
    required this.baselineTotalUnderruns,
    required this.candidateTotalUnderruns,
    required this.baselineMaxSingleRunUnderruns,
    required this.candidateMaxSingleRunUnderruns,
  });

  final I023PulseLifecyclePhase phase;
  final int baselineAffectedRunCount;
  final int candidateAffectedRunCount;
  final int baselineTotalUnderruns;
  final int candidateTotalUnderruns;
  final int baselineMaxSingleRunUnderruns;
  final int candidateMaxSingleRunUnderruns;

  int get deltaAffectedRunCount =>
      candidateAffectedRunCount - baselineAffectedRunCount;
  int get deltaTotalUnderruns =>
      candidateTotalUnderruns - baselineTotalUnderruns;
  int get deltaMaxSingleRunUnderruns =>
      candidateMaxSingleRunUnderruns - baselineMaxSingleRunUnderruns;

  bool get regressed =>
      deltaAffectedRunCount > 0 ||
      deltaTotalUnderruns > 0 ||
      deltaMaxSingleRunUnderruns > 0;

  bool get improved =>
      !regressed &&
      (deltaAffectedRunCount < 0 ||
          deltaTotalUnderruns < 0 ||
          deltaMaxSingleRunUnderruns < 0);

  Map<String, Object?> toJson() => <String, Object?>{
        'phase': phase.name,
        'baselineAffectedRunCount': baselineAffectedRunCount,
        'candidateAffectedRunCount': candidateAffectedRunCount,
        'deltaAffectedRunCount': deltaAffectedRunCount,
        'baselineTotalUnderruns': baselineTotalUnderruns,
        'candidateTotalUnderruns': candidateTotalUnderruns,
        'deltaTotalUnderruns': deltaTotalUnderruns,
        'baselineMaxSingleRunUnderruns': baselineMaxSingleRunUnderruns,
        'candidateMaxSingleRunUnderruns': candidateMaxSingleRunUnderruns,
        'deltaMaxSingleRunUnderruns': deltaMaxSingleRunUnderruns,
        'regressed': regressed,
        'improved': improved,
      };
}

/// Deterministic, honesty-bounded trend comparison report for I-023 Slice 6.
final class I023PulseSoakTrendComparisonReport {
  static const String schemaId =
      'studio.audio.i023PulseSoakTrendComparison.v1';

  const I023PulseSoakTrendComparisonReport({
    required this.baselineLabel,
    required this.candidateLabel,
    required this.baselineTotalRuns,
    required this.candidateTotalRuns,
    required this.baselineIntermittencyRate,
    required this.candidateIntermittencyRate,
    required this.verdict,
    required this.regressedPhases,
    required this.improvedPhases,
    required this.blockingReasons,
    required this.phaseDeltas,
  });

  final String baselineLabel;
  final String candidateLabel;
  final int baselineTotalRuns;
  final int candidateTotalRuns;
  final double baselineIntermittencyRate;
  final double candidateIntermittencyRate;
  final I023SoakTrendVerdict verdict;
  final List<I023PulseLifecyclePhase> regressedPhases;
  final List<I023PulseLifecyclePhase> improvedPhases;
  final List<String> blockingReasons;
  final List<I023PhaseTrendDelta> phaseDeltas;

  String get schema => schemaId;
  double get deltaIntermittencyRate =>
      candidateIntermittencyRate - baselineIntermittencyRate;

  /// Hard-coded honesty invariants: null-sink trend comparisons never close
  /// I-023 or prove physical audio hardware presentation.
  String get clockSource => i023ExpectedPulseClockSource;
  bool get physicalPresentationVerified => false;
  bool get i023Closed => false;
  bool get verifiedOnLinuxNullSinkOnly => true;
  bool get singleRunPassIsSufficient => false;
  bool get provesPhysicalHardwareFix => false;

  Map<String, Object?> toJson() => <String, Object?>{
        'schema': schema,
        'baselineLabel': baselineLabel,
        'candidateLabel': candidateLabel,
        'baselineTotalRuns': baselineTotalRuns,
        'candidateTotalRuns': candidateTotalRuns,
        'baselineIntermittencyRate': baselineIntermittencyRate,
        'candidateIntermittencyRate': candidateIntermittencyRate,
        'deltaIntermittencyRate': deltaIntermittencyRate,
        'verdict': verdict.name,
        'regressedPhases': <String>[for (final p in regressedPhases) p.name],
        'improvedPhases': <String>[for (final p in improvedPhases) p.name],
        'blockingReasons': blockingReasons,
        'clockSource': clockSource,
        'physicalPresentationVerified': physicalPresentationVerified,
        'i023Closed': i023Closed,
        'verifiedOnLinuxNullSinkOnly': verifiedOnLinuxNullSinkOnly,
        'singleRunPassIsSufficient': singleRunPassIsSufficient,
        'provesPhysicalHardwareFix': provesPhysicalHardwareFix,
        'phaseDeltas': <Map<String, Object?>>[
          for (final d in phaseDeltas) d.toJson(),
        ],
      };
}

/// Fail-closed comparator evaluating baseline vs candidate I-023 soak reports.
final class I023PulseSoakTrendComparator {
  I023PulseSoakTrendComparator._();

  static I023PulseSoakTrendComparisonReport compare({
    required I023PulseMultiRunSoakReport baseline,
    required I023PulseMultiRunSoakReport candidate,
    String baselineLabel = 'baseline',
    String candidateLabel = 'candidate',
  }) {
    final trimmedBaseline = baselineLabel.trim();
    if (trimmedBaseline.isEmpty) {
      throw ArgumentError.value(
        baselineLabel,
        'baselineLabel',
        'must not be blank',
      );
    }
    final trimmedCandidate = candidateLabel.trim();
    if (trimmedCandidate.isEmpty) {
      throw ArgumentError.value(
        candidateLabel,
        'candidateLabel',
        'must not be blank',
      );
    }

    _validateReportIntegrity(baseline, 'baseline');
    _validateReportIntegrity(candidate, 'candidate');

    final phaseDeltas = <I023PhaseTrendDelta>[];
    final regressedPhases = <I023PulseLifecyclePhase>[];
    final improvedPhases = <I023PulseLifecyclePhase>[];

    for (final phase in I023PulseLifecyclePhase.values) {
      final baseSummary = baseline.phaseSummaries[phase]!;
      final candSummary = candidate.phaseSummaries[phase]!;
      final delta = I023PhaseTrendDelta(
        phase: phase,
        baselineAffectedRunCount: baseSummary.affectedRunCount,
        candidateAffectedRunCount: candSummary.affectedRunCount,
        baselineTotalUnderruns: baseSummary.totalUnderruns,
        candidateTotalUnderruns: candSummary.totalUnderruns,
        baselineMaxSingleRunUnderruns: baseSummary.maxSingleRunUnderruns,
        candidateMaxSingleRunUnderruns: candSummary.maxSingleRunUnderruns,
      );
      phaseDeltas.add(delta);
      if (delta.regressed) {
        regressedPhases.add(phase);
      } else if (delta.improved) {
        improvedPhases.add(phase);
      }
    }

    final blockingReasons = <String>[];
    final baselineShort =
        baseline.totalRuns < i023MinimumSoakRunsFloor ||
        baseline.minRequiredRuns < i023MinimumSoakRunsFloor;
    final candidateShort =
        candidate.totalRuns < i023MinimumSoakRunsFloor ||
        candidate.minRequiredRuns < i023MinimumSoakRunsFloor;

    if (baselineShort) {
      blockingReasons.add('BASELINE_INSUFFICIENT_RUNS');
    }
    if (candidateShort) {
      blockingReasons.add('CANDIDATE_INSUFFICIENT_RUNS');
    }
    for (final phase in regressedPhases) {
      blockingReasons.add('PHASE_REGRESSION:${phase.name}');
    }
    if (candidate.intermittencyRate > baseline.intermittencyRate) {
      blockingReasons.add('INTERMITTENCY_RATE_REGRESSED');
    }
    blockingReasons.sort();

    final I023SoakTrendVerdict verdict;
    if (baselineShort || candidateShort) {
      verdict = I023SoakTrendVerdict.insufficientEvidence;
    } else if (regressedPhases.isNotEmpty ||
        candidate.intermittencyRate > baseline.intermittencyRate) {
      verdict = I023SoakTrendVerdict.regressed;
    } else if (improvedPhases.isNotEmpty ||
        candidate.intermittencyRate < baseline.intermittencyRate) {
      verdict = I023SoakTrendVerdict.improved;
    } else {
      verdict = I023SoakTrendVerdict.unchanged;
    }

    return I023PulseSoakTrendComparisonReport(
      baselineLabel: trimmedBaseline,
      candidateLabel: trimmedCandidate,
      baselineTotalRuns: baseline.totalRuns,
      candidateTotalRuns: candidate.totalRuns,
      baselineIntermittencyRate: baseline.intermittencyRate,
      candidateIntermittencyRate: candidate.intermittencyRate,
      verdict: verdict,
      regressedPhases: List<I023PulseLifecyclePhase>.unmodifiable(
        regressedPhases,
      ),
      improvedPhases: List<I023PulseLifecyclePhase>.unmodifiable(
        improvedPhases,
      ),
      blockingReasons: List<String>.unmodifiable(blockingReasons),
      phaseDeltas: List<I023PhaseTrendDelta>.unmodifiable(phaseDeltas),
    );
  }

  static void _validateReportIntegrity(
    I023PulseMultiRunSoakReport report,
    String paramName,
  ) {
    if (report.clockSource != i023ExpectedPulseClockSource) {
      throw ArgumentError.value(
        report.clockSource,
        '$paramName.clockSource',
        'must equal $i023ExpectedPulseClockSource',
      );
    }
    if (report.physicalPresentationVerified ||
        report.i023Closed ||
        report.singleRunPassIsSufficient ||
        !report.verifiedOnLinuxNullSinkOnly) {
      throw ArgumentError(
        '$paramName violated I-023 honesty invariants (forged closure or hardware claim)',
      );
    }
    for (final phase in I023PulseLifecyclePhase.values) {
      if (!report.phaseSummaries.containsKey(phase)) {
        throw ArgumentError.value(
          phase.name,
          '$paramName.phaseSummaries',
          'missing required lifecycle phase summary "${phase.name}"',
        );
      }
    }
  }
}
