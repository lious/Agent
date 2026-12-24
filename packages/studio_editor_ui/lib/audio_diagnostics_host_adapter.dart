/// Pure-Dart Web-safe adapter that builds real [AudioDiagnosticsBundleData]
/// instances for `apps/studio_demo` and `apps/studio_web`.
///
/// Honesty invariants:
/// - Always executes real [dsp.V024AutomationManualGainParityHarness.run] DSP
///   verification; never fabricates passing parity or soak samples.
/// - Preserves V-024 honesty locks (`defaultExportUsesLimiter == false`,
///   `v024OfficialGateFlipped == false`, `verifiedOnLinuxCpuOnly == true`).
/// - Web host always keeps I-023 PulseAudio fields strictly `null`.
/// - Linux desktop host only passes through or derives from real host-captured
///   I-023 inputs and keeps omitted/empty fields `null` (never fakes PulseAudio
///   telemetry).
library;

import 'package:studio_audio_dsp/studio_audio_dsp.dart' as dsp;
import 'package:studio_editor_ui/audio_diagnostics_dock.dart';
// ignore: implementation_imports
import 'package:studio_sdk/src/audio/i023_pulse_multi_run_soak_evaluator.dart';
// ignore: implementation_imports
import 'package:studio_sdk/src/audio/i023_pulse_soak_trend_comparator.dart';
// ignore: implementation_imports
import 'package:studio_sdk/src/audio/i023_pulse_underrun_phase_classifier.dart';

/// Builds real [AudioDiagnosticsBundleData] snapshots for desktop and web
/// product shells without fabricating passing I-023 or V-024 samples.
final class AudioDiagnosticsHostAdapter {
  const AudioDiagnosticsHostAdapter._();

  /// Default short deterministic V-024 DSP parity duration for host startup.
  static const double defaultV024DurationSeconds = 0.25;

  /// Minimum duration for Slice 4 ITU-R BS.1770-4 integrated LUFS gating
  /// (requires >= 400 ms gating blocks; shorter durations produce NaN LUFS).
  static const double minV024LoudnessDurationSeconds = 1.0;

  /// Upper bound to prevent accidental multi-second UI startup stalls.
  static const double maxV024DurationSeconds = 10.0;

  static double _validateDurationSeconds(double durationSeconds) {
    if (!durationSeconds.isFinite ||
        durationSeconds <= 0.0 ||
        durationSeconds > maxV024DurationSeconds) {
      throw ArgumentError.value(
        durationSeconds,
        'v024DurationSeconds',
        'Must be finite, > 0.0, and <= $maxV024DurationSeconds seconds.',
      );
    }
    return durationSeconds;
  }

  static dsp.V024AutomationManualGainParityReport _runRealV024Parity(
    double durationSeconds,
  ) {
    final validated = _validateDurationSeconds(durationSeconds);
    return dsp.V024AutomationManualGainParityHarness.run(
      sampleRate: 48000,
      durationSeconds: validated,
    );
  }

  static List<dsp.V024SliceEvidenceRecord> _buildAllFourV024Records({
    required double validatedDurationSeconds,
    required dsp.V024AutomationManualGainParityReport slice3Report,
  }) {
    final slice1Report = dsp.V024LimiterQualificationRunner().runAll();
    final slice2Report = const dsp.V024BusMixParityRunner().runAll();
    final slice4DurationSeconds =
        validatedDurationSeconds < minV024LoudnessDurationSeconds
            ? minV024LoudnessDurationSeconds
            : validatedDurationSeconds;
    final slice4Report = dsp.V024DuckingLoudnessParityHarness.run(
      sampleRate: 48000,
      durationSeconds: slice4DurationSeconds,
    );
    return List<dsp.V024SliceEvidenceRecord>.unmodifiable(
      <dsp.V024SliceEvidenceRecord>[
        dsp.V024SliceEvidenceRecord.fromSlice1Report(slice1Report),
        dsp.V024SliceEvidenceRecord.fromSlice2Report(slice2Report),
        dsp.V024SliceEvidenceRecord.fromSlice3Report(slice3Report),
        dsp.V024SliceEvidenceRecord.fromSlice4Report(slice4Report),
      ],
    );
  }

  /// Runs all four deterministic pure-Dart V-024 Linux CPU qualification
  /// harnesses (Slices 1–4) and returns immutable [dsp.V024SliceEvidenceRecord]
  /// entries for [AudioV024QualificationBundleStrip].
  ///
  /// Preserves all V-024 honesty locks (`defaultExportUsesLimiter == false`,
  /// `v024OfficialGateFlipped == false`, `verifiedOnLinuxCpuOnly == true`).
  static List<dsp.V024SliceEvidenceRecord> buildV024QualificationRecords({
    double v024DurationSeconds = defaultV024DurationSeconds,
  }) {
    final validated = _validateDurationSeconds(v024DurationSeconds);
    final slice3Report = dsp.V024AutomationManualGainParityHarness.run(
      sampleRate: 48000,
      durationSeconds: validated,
    );
    return _buildAllFourV024Records(
      validatedDurationSeconds: validated,
      slice3Report: slice3Report,
    );
  }

  /// Builds a real bundle for the Web product shell (`apps/studio_web`).
  ///
  /// Web has no PulseAudio daemon, so all I-023 fields remain strictly `null`.
  /// When [v024QualificationRecords] is omitted and
  /// [includeV024QualificationBundle] is `true`, derives all 4 real V-024
  /// slice records while reusing the Slice 3 parity run.
  static AudioDiagnosticsBundleData buildWebHostBundle({
    double v024DurationSeconds = defaultV024DurationSeconds,
    List<dsp.V024SliceEvidenceRecord>? v024QualificationRecords,
    bool includeV024QualificationBundle = false,
  }) {
    final validated = _validateDurationSeconds(v024DurationSeconds);
    final parity = _runRealV024Parity(validated);
    final resolvedQualificationRecords = v024QualificationRecords ??
        (includeV024QualificationBundle
            ? _buildAllFourV024Records(
                validatedDurationSeconds: validated,
                slice3Report: parity,
              )
            : null);
    return AudioDiagnosticsBundleData(
      v024ParityReport: parity,
      v024QualificationRecords: resolvedQualificationRecords,
    );
  }

  /// Builds a real bundle for the Linux desktop shell (`apps/studio_demo`).
  ///
  /// Runs real V-024 DSP parity and passes through only genuinely captured
  /// host I-023 telemetry. Any omitted I-023 capture stays honestly `null`.
  /// When [deriveI023ReportsFromSoakRuns] is `true` and real non-empty
  /// [soakRuns] are provided, derives missing `closureSoakReport` (and
  /// `trendBaseline`/`trendCandidate`/`closureTrendReport` when non-empty
  /// [baselineSoakRuns] are also provided) using the real I-023 evaluators.
  static AudioDiagnosticsBundleData buildLinuxDesktopHostBundle({
    double v024DurationSeconds = defaultV024DurationSeconds,
    List<I023PulsePhaseSample>? underrunSamples,
    List<I023PulseSoakRunInput>? soakRuns,
    List<I023PulseSoakRunInput>? baselineSoakRuns,
    I023PulseMultiRunSoakReport? trendBaseline,
    I023PulseMultiRunSoakReport? trendCandidate,
    I023PulseMultiRunSoakReport? closureSoakReport,
    I023PulseSoakTrendComparisonReport? closureTrendReport,
    List<dsp.V024SliceEvidenceRecord>? v024QualificationRecords,
    bool includeV024QualificationBundle = false,
    bool deriveI023ReportsFromSoakRuns = false,
  }) {
    final validated = _validateDurationSeconds(v024DurationSeconds);
    final parity = _runRealV024Parity(validated);
    final resolvedQualificationRecords = v024QualificationRecords ??
        (includeV024QualificationBundle
            ? _buildAllFourV024Records(
                validatedDurationSeconds: validated,
                slice3Report: parity,
              )
            : null);

    I023PulseMultiRunSoakReport? resolvedTrendBaseline = trendBaseline;
    I023PulseMultiRunSoakReport? resolvedTrendCandidate = trendCandidate;
    I023PulseMultiRunSoakReport? resolvedClosureSoakReport = closureSoakReport;
    I023PulseSoakTrendComparisonReport? resolvedClosureTrendReport =
        closureTrendReport;

    if (deriveI023ReportsFromSoakRuns &&
        soakRuns != null &&
        soakRuns.isNotEmpty) {
      final evaluatedCandidate = I023PulseMultiRunSoakEvaluator.evaluate(
        soakRuns,
      );
      resolvedClosureSoakReport ??= evaluatedCandidate;
      if (baselineSoakRuns != null && baselineSoakRuns.isNotEmpty) {
        final evaluatedBaseline = I023PulseMultiRunSoakEvaluator.evaluate(
          baselineSoakRuns,
        );
        resolvedTrendBaseline ??= evaluatedBaseline;
        resolvedTrendCandidate ??= evaluatedCandidate;
        resolvedClosureTrendReport ??= I023PulseSoakTrendComparator.compare(
          baseline: resolvedTrendBaseline,
          candidate: resolvedTrendCandidate,
        );
      }
    }

    return AudioDiagnosticsBundleData(
      underrunSamples: underrunSamples,
      soakRuns: soakRuns,
      trendBaseline: resolvedTrendBaseline,
      trendCandidate: resolvedTrendCandidate,
      closureSoakReport: resolvedClosureSoakReport,
      closureTrendReport: resolvedClosureTrendReport,
      v024ParityReport: parity,
      v024QualificationRecords: resolvedQualificationRecords,
    );
  }
}
