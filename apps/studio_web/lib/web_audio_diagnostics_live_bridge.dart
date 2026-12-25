/// Slice A12: 100% Web-safe host bridge connecting `apps/studio_web` to
/// [AudioDiagnosticsDock] inside [StudioDesktopShellApp].
///
/// Honesty invariants:
/// - Browser hosts have no native PulseAudio daemon (`pulseAvailableInBrowser
///   == false`), so [ingestPulseStatusJson] always fails closed with
///   `WEB_HOST_PULSE_UNAVAILABLE` and never fabricates I-023 samples.
/// - Accepts real pure-Dart V-024 parity / qualification evidence records for
///   in-place live refresh and one-tap reset (`resetLiveCapture`).
/// - Idempotent [dispose]; post-dispose writes fail closed (`BRIDGE_DISPOSED`).
/// - Preserves all permanent I-023 & V-024 honesty locks.
library;

import 'package:flutter/foundation.dart' show ValueListenable, ValueNotifier;
import 'package:studio_audio_dsp/studio_audio_dsp.dart' as dsp;
import 'package:studio_editor_ui/audio_diagnostics_dock.dart';
import 'package:studio_editor_ui/audio_diagnostics_host_adapter.dart';

/// Host-level live audio diagnostics bridge for `apps/studio_web`.
final class WebAudioDiagnosticsLiveBridge {
  WebAudioDiagnosticsLiveBridge({
    AudioDiagnosticsBundleData? initialBundle,
    this.v024DurationSeconds =
        AudioDiagnosticsHostAdapter.defaultV024DurationSeconds,
  }) : _bundleNotifier = ValueNotifier<AudioDiagnosticsBundleData?>(
          initialBundle == null ? null : _sanitizeWebBundle(initialBundle),
        );

  /// Deterministic V-024 parity duration used for lazy static fallback bundles.
  final double v024DurationSeconds;
  final ValueNotifier<AudioDiagnosticsBundleData?> _bundleNotifier;
  AudioDiagnosticsBundleData? _cachedFallbackStaticBundle;
  bool _disposed = false;
  int _acceptedV024Updates = 0;
  int _rejectedPulseIngests = 0;
  String? _lastErrorCode;

  /// Live listenable wired into `StudioDesktopShellApp.audioDiagnosticsListenable`.
  ValueListenable<AudioDiagnosticsBundleData?> get bundleListenable =>
      _bundleNotifier;

  /// Whether [dispose] has been called.
  bool get isDisposed => _disposed;

  /// Number of accepted real pure-Dart V-024 updates in this session.
  int get acceptedV024Updates => _acceptedV024Updates;

  /// Number of rejected PulseAudio ingest attempts in this browser host.
  int get rejectedPulseIngests => _rejectedPulseIngests;

  /// Most recent fail-closed error code, or `null` after a successful publish.
  String? get lastErrorCode => _lastErrorCode;

  /// Lazy static Web fallback bundle (pure-Dart V-024 only, I-023 strictly null).
  AudioDiagnosticsBundleData get fallbackStaticBundle {
    return _cachedFallbackStaticBundle ??=
        AudioDiagnosticsHostAdapter.buildWebHostBundle(
          v024DurationSeconds: v024DurationSeconds,
          includeV024QualificationBundle: false,
        );
  }

  // Permanent I-023 & V-024 honesty locks.
  bool get pulseAvailableInBrowser => false;
  bool get i023Closed => false;
  bool get defaultExportUsesLimiter => false;
  bool get v024OfficialGateFlipped => false;
  bool get verifiedOnLinuxCpuOnly => true;
  bool get platformReviewAccepted => false;

  /// Browser hosts never have a local PulseAudio daemon; always fails closed
  /// without fabricating I-023 samples.
  bool ingestPulseStatusJson(Map<String, Object?> snapshot) {
    if (_disposed) {
      _lastErrorCode = 'BRIDGE_DISPOSED';
      return false;
    }
    _rejectedPulseIngests += 1;
    _lastErrorCode = 'WEB_HOST_PULSE_UNAVAILABLE';
    return false;
  }

  /// Publishes real pure-Dart V-024 parity / qualification evidence into
  /// [bundleListenable] while keeping all I-023 fields strictly `null`.
  bool publishV024Diagnostics({
    dsp.V024AutomationManualGainParityReport? parityReport,
    List<dsp.V024SliceEvidenceRecord>? qualificationRecords,
  }) {
    if (_disposed) {
      _lastErrorCode = 'BRIDGE_DISPOSED';
      return false;
    }
    final hasQualification =
        qualificationRecords != null && qualificationRecords.isNotEmpty;
    if (parityReport == null && !hasQualification) {
      _lastErrorCode = 'EMPTY_V024_DIAGNOSTICS';
      return false;
    }
    final immutableRecords = hasQualification
        ? List<dsp.V024SliceEvidenceRecord>.unmodifiable(qualificationRecords)
        : null;
    _acceptedV024Updates += 1;
    _lastErrorCode = null;
    _bundleNotifier.value = AudioDiagnosticsBundleData(
      v024ParityReport: parityReport,
      v024QualificationRecords: immutableRecords,
    );
    return true;
  }

  /// Clears live session V-024 captures back to the honest empty state (`null`).
  void resetLiveCapture() {
    if (_disposed) {
      return;
    }
    _bundleNotifier.value = null;
  }

  /// Idempotently releases the underlying [ValueNotifier].
  void dispose() {
    if (_disposed) {
      return;
    }
    _disposed = true;
    _bundleNotifier.dispose();
  }

  static AudioDiagnosticsBundleData? _sanitizeWebBundle(
    AudioDiagnosticsBundleData source,
  ) {
    final records = source.v024QualificationRecords;
    final hasRecords = records != null && records.isNotEmpty;
    if (source.v024ParityReport == null && !hasRecords) {
      return null;
    }
    return AudioDiagnosticsBundleData(
      v024ParityReport: source.v024ParityReport,
      v024QualificationRecords: hasRecords
          ? List<dsp.V024SliceEvidenceRecord>.unmodifiable(records)
          : null,
    );
  }
}
