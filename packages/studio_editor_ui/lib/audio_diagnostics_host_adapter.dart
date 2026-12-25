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

import 'package:flutter/foundation.dart' show ValueListenable, ValueNotifier;
import 'package:studio_audio_dsp/studio_audio_dsp.dart' as dsp;
import 'package:studio_editor_ui/audio_diagnostics_dock.dart';
// ignore: implementation_imports
import 'package:studio_sdk/src/audio/i023_pulse_live_telemetry_collector.dart';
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


/// Slice A8: 100% Web-safe live session controller bridging
/// [I023PulseLiveTelemetryCollector] and cached real V-024 DSP baselines to
/// [AudioDiagnosticsDock] via [ValueListenable].
///
/// Honesty invariants:
/// - Evaluates real V-024 DSP parity (and optional 4-slice qualification
///   records) lazily at most once per session instead of re-running DSP on
///   every PulseAudio snapshot.
/// - On Web hosts (`isWebHost == true`), fail-closed rejects all PulseAudio
///   snapshots with `WEB_HOST_PULSE_UNAVAILABLE` and keeps I-023 fields `null`.
/// - After `dispose()`, all mutations fail closed safely without throwing.
/// - Preserves all permanent I-023 & V-024 honesty locks.
final class AudioDiagnosticsLiveSessionController {
  AudioDiagnosticsLiveSessionController({
    this.isWebHost = false,
    double v024DurationSeconds =
        AudioDiagnosticsHostAdapter.defaultV024DurationSeconds,
    this.includeV024QualificationBundle = false,
    List<I023PulseSoakRunInput>? baselineSoakRuns,
    int maxActiveSamples =
        I023PulseLiveTelemetryCollector.defaultMaxActiveSamples,
    int maxCompletedRuns =
        I023PulseLiveTelemetryCollector.defaultMaxCompletedRuns,
  })  : _v024DurationSeconds =
            AudioDiagnosticsHostAdapter._validateDurationSeconds(
          v024DurationSeconds,
        ),
        _baselineSoakRuns = baselineSoakRuns == null || baselineSoakRuns.isEmpty
            ? null
            : List<I023PulseSoakRunInput>.unmodifiable(baselineSoakRuns),
        _collector = I023PulseLiveTelemetryCollector(
          maxActiveSamples: maxActiveSamples,
          maxCompletedRuns: maxCompletedRuns,
        );

  final bool isWebHost;
  final double _v024DurationSeconds;
  final bool includeV024QualificationBundle;
  final List<I023PulseSoakRunInput>? _baselineSoakRuns;
  final I023PulseLiveTelemetryCollector _collector;
  final ValueNotifier<AudioDiagnosticsBundleData?> _bundleNotifier =
      ValueNotifier<AudioDiagnosticsBundleData?>(null);

  dsp.V024AutomationManualGainParityReport? _cachedV024ParityReport;
  List<dsp.V024SliceEvidenceRecord>? _cachedV024QualificationRecords;
  int _v024EvaluationCount = 0;
  bool _disposed = false;

  /// Live listenable consumed by `AudioDiagnosticsDock(dataListenable: ...)`.
  ValueListenable<AudioDiagnosticsBundleData?> get bundleListenable =>
      _bundleNotifier;

  /// Latest published snapshot, or `null` when empty/reset.
  AudioDiagnosticsBundleData? get currentBundle => _bundleNotifier.value;

  /// Underlying bounded fail-closed I-023 telemetry collector.
  I023PulseLiveTelemetryCollector get collector => _collector;

  /// Number of times real V-024 DSP verification was executed in this session
  /// (0 before first accepted live capture; 1 thereafter).
  int get v024EvaluationCount => _v024EvaluationCount;

  // Permanent I-023 & V-024 honesty locks.
  bool get i023Closed => false;
  bool get canCloseI023 => false;
  bool get singleRunPassIsSufficient => false;
  bool get verifiedOnLinuxNullSinkOnly => true;
  bool get provesPhysicalHardwareFix => false;
  bool get defaultExportUsesLimiter => false;
  bool get v024OfficialGateFlipped => false;

  void _ensureV024BaselineCached() {
    if (_cachedV024ParityReport != null) {
      return;
    }
    final parity = AudioDiagnosticsHostAdapter._runRealV024Parity(
      _v024DurationSeconds,
    );
    _cachedV024ParityReport = parity;
    if (includeV024QualificationBundle) {
      _cachedV024QualificationRecords =
          AudioDiagnosticsHostAdapter._buildAllFourV024Records(
        validatedDurationSeconds: _v024DurationSeconds,
        slice3Report: parity,
      );
    }
    _v024EvaluationCount += 1;
  }

  void _publishLiveSnapshot() {
    _ensureV024BaselineCached();

    final completedRuns = _collector.completedRuns;
    final activeSamples = _collector.activeSamples;
    final allSamples = <I023PulsePhaseSample>[
      for (final run in completedRuns) ...run.samples,
      ...activeSamples,
    ];

    I023PulseMultiRunSoakReport? closureSoakReport;
    I023PulseMultiRunSoakReport? trendBaseline;
    I023PulseMultiRunSoakReport? trendCandidate;
    I023PulseSoakTrendComparisonReport? closureTrendReport;

    if (completedRuns.isNotEmpty) {
      final evaluatedCandidate = I023PulseMultiRunSoakEvaluator.evaluate(
        completedRuns,
      );
      closureSoakReport = evaluatedCandidate;
      if (_baselineSoakRuns != null && _baselineSoakRuns.isNotEmpty) {
        trendBaseline = I023PulseMultiRunSoakEvaluator.evaluate(
          _baselineSoakRuns,
        );
        trendCandidate = evaluatedCandidate;
        closureTrendReport = I023PulseSoakTrendComparator.compare(
          baseline: trendBaseline,
          candidate: trendCandidate,
        );
      }
    }

    _bundleNotifier.value = AudioDiagnosticsBundleData(
      underrunSamples: allSamples.isEmpty
          ? null
          : List<I023PulsePhaseSample>.unmodifiable(allSamples),
      soakRuns: completedRuns.isEmpty ? null : completedRuns,
      trendBaseline: trendBaseline,
      trendCandidate: trendCandidate,
      closureSoakReport: closureSoakReport,
      closureTrendReport: closureTrendReport,
      v024ParityReport: _cachedV024ParityReport,
      v024QualificationRecords: _cachedV024QualificationRecords,
    );
  }

  /// Validates and records one `PulsePlayback::publish` JSON snapshot.
  ///
  /// Fail-closed: rejects after `dispose()` (`CONTROLLER_DISPOSED`), on Web
  /// hosts (`WEB_HOST_PULSE_UNAVAILABLE`), or on any invalid/forged Pulse
  /// payload without emitting dirty notifications.
  I023PulseSnapshotIngestResult recordPulseStatusJson(
    Map<String, Object?> statusJson, {
    required I023PulseLifecyclePhase phase,
    required int timestampMs,
  }) {
    if (_disposed) {
      return const I023PulseSnapshotIngestResult.rejected(
        'CONTROLLER_DISPOSED',
      );
    }
    if (isWebHost) {
      return const I023PulseSnapshotIngestResult.rejected(
        'WEB_HOST_PULSE_UNAVAILABLE',
      );
    }
    final result = _collector.ingestPulseStatusJson(
      statusJson,
      phase: phase,
      timestampMs: timestampMs,
    );
    if (result.accepted) {
      _publishLiveSnapshot();
    }
    return result;
  }

  /// Seals the current non-empty active Pulse samples into a bounded soak run
  /// and republishes derived I-023 soak/trend reports alongside cached V-024.
  ///
  /// Returns `null` fail-closed after `dispose()`, on Web hosts, or when the
  /// active buffer is empty / `runId` is blank.
  I023PulseSoakRunInput? completeRun({required String runId}) {
    if (_disposed || isWebHost) {
      return null;
    }
    final completed = _collector.finalizeCurrentRun(runId: runId);
    if (completed == null) {
      return null;
    }
    _publishLiveSnapshot();
    return completed;
  }

  /// Clears captured live samples/runs and pushes `null` so
  /// [AudioDiagnosticsDock] immediately returns to its honest empty state.
  void resetLiveCapture() {
    if (_disposed) {
      return;
    }
    _collector.reset();
    _bundleNotifier.value = null;
  }

  /// Idempotently disposes internal listeners. Post-dispose mutations fail
  /// closed safely without throwing.
  void dispose() {
    if (_disposed) {
      return;
    }
    _disposed = true;
    _bundleNotifier.dispose();
  }
}
