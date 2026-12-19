/// Pure-Dart Web-safe adapter that builds real [AudioDiagnosticsBundleData]
/// instances for `apps/studio_demo` and `apps/studio_web`.
///
/// Honesty invariants:
/// - Always executes real [dsp.V024AutomationManualGainParityHarness.run] DSP
///   verification; never fabricates passing parity or soak samples.
/// - Preserves V-024 honesty locks (`defaultExportUsesLimiter == false`,
///   `v024OfficialGateFlipped == false`, `verifiedOnLinuxCpuOnly == true`).
/// - Web host always keeps I-023 PulseAudio fields strictly `null`.
/// - Linux desktop host only passes through real host-captured I-023 inputs
///   and keeps omitted fields `null` (never fakes PulseAudio telemetry).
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

  /// Builds a real bundle for the Web product shell (`apps/studio_web`).
  ///
  /// Web has no PulseAudio daemon, so all I-023 fields remain strictly `null`.
  static AudioDiagnosticsBundleData buildWebHostBundle({
    double v024DurationSeconds = defaultV024DurationSeconds,
    List<dsp.V024SliceEvidenceRecord>? v024QualificationRecords,
  }) {
    final parity = _runRealV024Parity(v024DurationSeconds);
    return AudioDiagnosticsBundleData(
      v024ParityReport: parity,
      v024QualificationRecords: v024QualificationRecords,
    );
  }

  /// Builds a real bundle for the Linux desktop shell (`apps/studio_demo`).
  ///
  /// Runs real V-024 DSP parity and passes through only genuinely captured
  /// host I-023 telemetry. Any omitted I-023 capture stays honestly `null`.
  static AudioDiagnosticsBundleData buildLinuxDesktopHostBundle({
    double v024DurationSeconds = defaultV024DurationSeconds,
    List<I023PulsePhaseSample>? underrunSamples,
    List<I023PulseSoakRunInput>? soakRuns,
    I023PulseMultiRunSoakReport? trendBaseline,
    I023PulseMultiRunSoakReport? trendCandidate,
    I023PulseMultiRunSoakReport? closureSoakReport,
    I023PulseSoakTrendComparisonReport? closureTrendReport,
    List<dsp.V024SliceEvidenceRecord>? v024QualificationRecords,
  }) {
    final parity = _runRealV024Parity(v024DurationSeconds);
    return AudioDiagnosticsBundleData(
      underrunSamples: underrunSamples,
      soakRuns: soakRuns,
      trendBaseline: trendBaseline,
      trendCandidate: trendCandidate,
      closureSoakReport: closureSoakReport,
      closureTrendReport: closureTrendReport,
      v024ParityReport: parity,
      v024QualificationRecords: v024QualificationRecords,
    );
  }
}
