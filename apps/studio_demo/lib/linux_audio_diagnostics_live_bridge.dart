/// Slice A10: 100% Web-safe desktop host bridge connecting `apps/studio_demo`
/// to [AudioDiagnosticsLiveSessionController] and [AudioDiagnosticsDock].
///
/// Honesty invariants:
/// - Preserves official I-023 PulseAudio path (`pa_mainloop_prepare(loop, 2000)/
///   poll/dispatch`); never polls via periodic timers or non-blocking `iterate + sleep`.
/// - Defaults `isWebHost` to `kIsWeb` and fails closed on Web hosts with
///   `WEB_HOST_PULSE_UNAVAILABLE` without fabricating samples.
/// - Idempotent `dispose()`; post-dispose writes/resets fail closed safely.
/// - Preserves all permanent I-023 & V-024 honesty locks.
library;

import 'package:flutter/foundation.dart' show ValueListenable, kIsWeb;
import 'package:studio_editor_ui/audio_diagnostics_dock.dart';
import 'package:studio_editor_ui/audio_diagnostics_host_adapter.dart';
// ignore: implementation_imports
import 'package:studio_sdk/src/audio/i023_pulse_live_telemetry_collector.dart';
// ignore: implementation_imports
import 'package:studio_sdk/src/audio/i023_pulse_multi_run_soak_evaluator.dart';
// ignore: implementation_imports
import 'package:studio_sdk/src/audio/i023_pulse_underrun_phase_classifier.dart';

/// Host-level live audio diagnostics bridge for `apps/studio_demo`.
final class LinuxAudioDiagnosticsLiveBridge {
  LinuxAudioDiagnosticsLiveBridge({
    bool isWebHost = kIsWeb,
    double v024DurationSeconds =
        AudioDiagnosticsHostAdapter.defaultV024DurationSeconds,
    bool includeV024QualificationBundle = true,
    List<I023PulseSoakRunInput>? baselineSoakRuns,
    AudioDiagnosticsBundleData? fallbackStaticBundle,
    int maxActiveSamples =
        I023PulseLiveTelemetryCollector.defaultMaxActiveSamples,
    int maxCompletedRuns =
        I023PulseLiveTelemetryCollector.defaultMaxCompletedRuns,
  })  : _v024DurationSeconds = v024DurationSeconds,
        _cachedFallbackStaticBundle = fallbackStaticBundle,
        _controller = AudioDiagnosticsLiveSessionController(
          isWebHost: isWebHost,
          v024DurationSeconds: v024DurationSeconds,
          includeV024QualificationBundle: includeV024QualificationBundle,
          baselineSoakRuns: baselineSoakRuns,
          maxActiveSamples: maxActiveSamples,
          maxCompletedRuns: maxCompletedRuns,
        );

  final double _v024DurationSeconds;
  final AudioDiagnosticsLiveSessionController _controller;
  AudioDiagnosticsBundleData? _cachedFallbackStaticBundle;
  bool _disposed = false;

  /// Whether this bridge is running on a Web host (PulseAudio unavailable).
  bool get isWebHost => _controller.isWebHost;

  /// Whether [dispose] has been called.
  bool get isDisposed => _disposed;

  /// Underlying live session controller.
  AudioDiagnosticsLiveSessionController get controller => _controller;

  /// Live listenable wired into `StudioDesktopShellApp.audioDiagnosticsListenable`.
  ValueListenable<AudioDiagnosticsBundleData?> get diagnosticsListenable =>
      _controller.bundleListenable;

  /// Latest published live snapshot, or `null` when empty/reset.
  AudioDiagnosticsBundleData? get currentBundle => _controller.currentBundle;

  /// Backward-compatible static fallback bundle wired into
  /// `StudioDesktopShellApp.audioDiagnostics`. Evaluated lazily once.
  AudioDiagnosticsBundleData get fallbackStaticBundle {
    return _cachedFallbackStaticBundle ??= isWebHost
        ? AudioDiagnosticsHostAdapter.buildWebHostBundle(
            v024DurationSeconds: _v024DurationSeconds,
            includeV024QualificationBundle: false,
          )
        : AudioDiagnosticsHostAdapter.buildLinuxDesktopHostBundle(
            v024DurationSeconds: _v024DurationSeconds,
          );
  }

  /// Number of real V-024 DSP evaluations executed by the live session.
  int get v024EvaluationCount => _controller.v024EvaluationCount;

  // Permanent I-023 & V-024 honesty locks.
  String get expectedClockSource => i023ExpectedPulseClockSource;
  String get expectedPumpPolicy => i023ExpectedPulsePumpPolicy;
  bool get i023Closed => _controller.i023Closed;
  bool get canCloseI023 => _controller.canCloseI023;
  bool get physicalPresentationVerified => false;
  bool get verifiedOnLinuxNullSinkOnly =>
      _controller.verifiedOnLinuxNullSinkOnly;
  bool get singleRunPassIsSufficient => _controller.singleRunPassIsSufficient;
  bool get provesPhysicalHardwareFix => _controller.provesPhysicalHardwareFix;
  bool get defaultExportUsesLimiter => _controller.defaultExportUsesLimiter;
  bool get v024OfficialGateFlipped => _controller.v024OfficialGateFlipped;
  bool get verifiedOnLinuxCpuOnly => true;
  bool get platformReviewAccepted => false;

  /// Validates and records one `PulsePlayback::publish` JSON snapshot.
  I023PulseSnapshotIngestResult recordPulseStatusJson(
    Map<String, Object?> statusJson, {
    required I023PulseLifecyclePhase phase,
    required int timestampMs,
  }) {
    return _controller.recordPulseStatusJson(
      statusJson,
      phase: phase,
      timestampMs: timestampMs,
    );
  }

  /// Seals the current active Pulse samples into a bounded soak run.
  I023PulseSoakRunInput? completePulseSoakRun({required String runId}) {
    return _controller.completeRun(runId: runId);
  }

  /// Resets live capture back to the honest empty state (`null`).
  void resetLiveCapture() {
    _controller.resetLiveCapture();
  }

  /// Idempotently disposes the underlying controller.
  void dispose() {
    if (_disposed) {
      return;
    }
    _disposed = true;
    _controller.dispose();
  }
}
