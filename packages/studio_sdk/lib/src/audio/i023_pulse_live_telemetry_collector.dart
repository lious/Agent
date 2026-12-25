/// Slice A7: Pure-Dart Web-safe live PulseAudio telemetry collector for I-023.
///
/// Bridges `PulsePlayback::publish` JSON snapshots into strongly-typed
/// [I023PulsePhaseSample] and bounded [I023PulseSoakRunInput] collections
/// consumed by [I023PulseUnderrunPhaseClassifier],
/// [I023PulseMultiRunSoakEvaluator], [I023PulseClosureEvidenceGate], and
/// `AudioDiagnosticsDock`.
///
/// Pure Dart, Web-safe: zero native I/O, FFI, isolate,
/// browser DOM, Flutter UI, or wall-clock dependencies.
library;

import 'i023_pulse_multi_run_soak_evaluator.dart';
import 'i023_pulse_underrun_phase_classifier.dart';

/// Official PulseAudio mainloop pump policy required by I-023
/// (`pa_mainloop_prepare(loop, 2000)/poll/dispatch`).
const String i023ExpectedPulsePumpPolicy = 'pulse-event-poll-max2000us';

/// Result of attempting to ingest one PulseAudio status JSON snapshot.
final class I023PulseSnapshotIngestResult {
  const I023PulseSnapshotIngestResult._({
    required this.accepted,
    this.rejectionCode,
    this.sample,
  });

  const I023PulseSnapshotIngestResult.accepted(I023PulsePhaseSample sample)
      : this._(accepted: true, sample: sample);

  const I023PulseSnapshotIngestResult.rejected(String rejectionCode)
      : this._(accepted: false, rejectionCode: rejectionCode);

  final bool accepted;
  final String? rejectionCode;
  final I023PulsePhaseSample? sample;
}

/// Bounded, fail-closed collector for live I-023 PulseAudio telemetry snapshots.
final class I023PulseLiveTelemetryCollector {
  I023PulseLiveTelemetryCollector({
    this.maxActiveSamples = defaultMaxActiveSamples,
    this.maxCompletedRuns = defaultMaxCompletedRuns,
  }) {
    if (maxActiveSamples < 1 || maxActiveSamples > hardMaxActiveSamples) {
      throw ArgumentError.value(
        maxActiveSamples,
        'maxActiveSamples',
        'Must be between 1 and $hardMaxActiveSamples inclusive.',
      );
    }
    if (maxCompletedRuns < 1 || maxCompletedRuns > hardMaxCompletedRuns) {
      throw ArgumentError.value(
        maxCompletedRuns,
        'maxCompletedRuns',
        'Must be between 1 and $hardMaxCompletedRuns inclusive.',
      );
    }
  }

  static const int defaultMaxActiveSamples = 256;
  static const int hardMaxActiveSamples = 1024;
  static const int defaultMaxCompletedRuns = 32;
  static const int hardMaxCompletedRuns = 128;

  final int maxActiveSamples;
  final int maxCompletedRuns;

  final List<I023PulsePhaseSample> _activeSamples = <I023PulsePhaseSample>[];
  final List<I023PulseSoakRunInput> _completedRuns = <I023PulseSoakRunInput>[];
  int _rejectedSnapshotCount = 0;
  String? _lastRejectionCode;

  // Permanent I-023 honesty locks.
  bool get i023Closed => false;
  bool get canCloseI023 => false;
  bool get singleRunPassIsSufficient => false;
  bool get verifiedOnLinuxNullSinkOnly => true;
  bool get provesPhysicalHardwareFix => false;

  List<I023PulsePhaseSample> get activeSamples =>
      List<I023PulsePhaseSample>.unmodifiable(_activeSamples);

  List<I023PulseSoakRunInput> get completedRuns =>
      List<I023PulseSoakRunInput>.unmodifiable(_completedRuns);

  int get rejectedSnapshotCount => _rejectedSnapshotCount;
  String? get lastRejectionCode => _lastRejectionCode;

  I023PulseSnapshotIngestResult _reject(String code) {
    _rejectedSnapshotCount += 1;
    _lastRejectionCode = code;
    return I023PulseSnapshotIngestResult.rejected(code);
  }

  /// Validates and ingests one `PulsePlayback::publish` JSON snapshot.
  ///
  /// Fail-closed: rejects invalid clockSource, non-official pumpPolicy,
  /// negative presentedSample or underruns, forged
  /// `physicalPresentationVerified == true`, or non-monotonic timestamps.
  I023PulseSnapshotIngestResult ingestPulseStatusJson(
    Map<String, Object?> statusJson, {
    required I023PulseLifecyclePhase phase,
    required int timestampMs,
  }) {
    final clockSource = statusJson['clockSource'];
    if (clockSource is! String || clockSource != i023ExpectedPulseClockSource) {
      return _reject('INVALID_CLOCK_SOURCE');
    }

    final pumpPolicy = statusJson['pumpPolicy'];
    if (pumpPolicy is! String || pumpPolicy != i023ExpectedPulsePumpPolicy) {
      return _reject('INVALID_PUMP_POLICY');
    }

    final presentedSample = statusJson['presentedSample'];
    if (presentedSample is! int || presentedSample < 0) {
      return _reject('INVALID_PRESENTED_SAMPLE');
    }

    final underruns = statusJson['underruns'];
    if (underruns is! int || underruns < 0) {
      return _reject('INVALID_UNDERFLOW_COUNT');
    }

    final physicalVerified = statusJson['physicalPresentationVerified'];
    if (physicalVerified == true) {
      return _reject('PHYSICAL_PRESENTATION_UNVERIFIED');
    }

    if (timestampMs < 0 ||
        (_activeSamples.isNotEmpty &&
            timestampMs < _activeSamples.last.timestampMs)) {
      return _reject('NON_MONOTONIC_TIMESTAMP');
    }

    final sample = I023PulsePhaseSample(
      phase: phase,
      timestampMs: timestampMs,
      underflowCount: underruns,
      presentedFrames: presentedSample,
      clockSource: i023ExpectedPulseClockSource,
      physicalPresentationVerified: false,
    );

    if (_activeSamples.length >= maxActiveSamples) {
      _activeSamples.removeAt(0);
    }
    _activeSamples.add(sample);
    return I023PulseSnapshotIngestResult.accepted(sample);
  }

  /// Seals the current non-empty active samples into a bounded
  /// [I023PulseSoakRunInput] and clears the active buffer.
  ///
  /// Returns `null` fail-closed when active samples are empty or `runId` is
  /// blank.
  I023PulseSoakRunInput? finalizeCurrentRun({required String runId}) {
    final trimmedId = runId.trim();
    if (trimmedId.isEmpty || _activeSamples.isEmpty) {
      return null;
    }
    final run = I023PulseSoakRunInput(
      runId: trimmedId,
      samples: List<I023PulsePhaseSample>.unmodifiable(_activeSamples),
    );
    _activeSamples.clear();
    if (_completedRuns.length >= maxCompletedRuns) {
      _completedRuns.removeAt(0);
    }
    _completedRuns.add(run);
    return run;
  }

  /// Clears all active samples, completed runs, and rejection counters.
  void reset() {
    _activeSamples.clear();
    _completedRuns.clear();
    _rejectedSnapshotCount = 0;
    _lastRejectionCode = null;
  }
}
