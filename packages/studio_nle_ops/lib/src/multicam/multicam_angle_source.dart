import 'package:studio_contracts/studio_contracts.dart';

import 'json_values.dart';
import 'multicam_codes.dart';
import 'timecode.dart';

/// Deterministic multicam alignment modes.
enum MulticamSyncMode { timecode, audioPeakOffset, clapMarker }

/// One camera angle that can be placed onto a common sync timeline.
///
/// This model never opens a file and never imports `dart:io`. [mediaRef] is
/// an opaque identifier supplied by the caller.
final class MulticamAngleSource {
  MulticamAngleSource({
    required this.angleId,
    required this.mediaRef,
    required this.durationMs,
    required this.fps,
    this.label = '',
    this.startTimecodeMs,
    this.startTimecode,
    this.audioPeakOffsetMs,
    this.clapMarkerMs,
    this.driftPpm,
    this.measuredDriftMs,
  }) {
    _validate();
  }

  /// Unique non-empty angle identifier.
  final String angleId;

  /// Optional human-readable label. Not used for alignment.
  final String label;

  /// Opaque media identifier. Must be non-empty.
  final String mediaRef;

  /// Source duration in milliseconds. Must be `> 0`.
  final int durationMs;

  /// Frame rate used for timecode frame conversion. Must be finite and `> 0`.
  final double fps;

  /// Optional time-of-day / tape timecode of source frame 0, in milliseconds.
  final int? startTimecodeMs;

  /// Optional standard timecode of source frame 0 (`HH:MM:SS:FF` etc.).
  /// Converted at [fps]; must agree with [startTimecodeMs] when both are set.
  final String? startTimecode;

  /// Signed audio-peak / correlation lag of this angle's start, in
  /// milliseconds. Positive values mean this media starts later (lags).
  final int? audioPeakOffsetMs;

  /// Clap / slate marker position in the source, in milliseconds (`>= 0`).
  final int? clapMarkerMs;

  /// Optional measured clock drift in parts-per-million (may be signed).
  final double? driftPpm;

  /// Optional directly measured drift over this take, in milliseconds.
  /// Takes precedence over [driftPpm] when both are provided.
  final int? measuredDriftMs;

  void _validate() {
    if (angleId.isEmpty) {
      throw ArgumentError('angleId must not be empty');
    }
    if (mediaRef.isEmpty) {
      throw ArgumentError('mediaRef must not be empty');
    }
    if (durationMs <= 0) {
      throw ArgumentError('durationMs must be > 0');
    }
    finite(fps, 'fps');
    if (fps <= 0) {
      throw ArgumentError('fps must be > 0');
    }
    if (startTimecodeMs != null && startTimecodeMs! < 0) {
      throw ArgumentError('startTimecodeMs must be >= 0');
    }
    if (startTimecode != null && startTimecode!.trim().isEmpty) {
      throw ArgumentError('startTimecode must not be empty');
    }
    if (startTimecode != null) {
      final parsed = parseTimecodeToMs(
        startTimecode!,
        fps,
        path: 'angles.$angleId.startTimecode',
      );
      if (startTimecodeMs != null && startTimecodeMs != parsed) {
        throw StudioException(
          multicamSyncInvalid,
          'angles.$angleId.startTimecode',
        );
      }
    }
    if (clapMarkerMs != null && clapMarkerMs! < 0) {
      throw ArgumentError('clapMarkerMs must be >= 0');
    }
    if (driftPpm != null) {
      finite(driftPpm!, 'driftPpm');
    }
  }

  /// Resolved timecode of source frame 0, or `null` when neither field is set.
  int? resolvedStartTimecodeMs() {
    if (startTimecodeMs != null) return startTimecodeMs;
    if (startTimecode != null) {
      return parseTimecodeToMs(
        startTimecode!,
        fps,
        path: 'angles.$angleId.startTimecode',
      );
    }
    return null;
  }

  /// Observed drift used by the quality report, in milliseconds.
  int observedDriftMs() {
    if (measuredDriftMs != null) return measuredDriftMs!;
    if (driftPpm != null) {
      return (driftPpm! * durationMs / 1e6).round();
    }
    return 0;
  }

  Map<String, dynamic> toJson() => {
    'angleId': angleId,
    'label': label,
    'mediaRef': mediaRef,
    'durationMs': durationMs,
    'fps': fps,
    if (startTimecodeMs != null) 'startTimecodeMs': startTimecodeMs,
    if (startTimecode != null) 'startTimecode': startTimecode,
    if (audioPeakOffsetMs != null) 'audioPeakOffsetMs': audioPeakOffsetMs,
    if (clapMarkerMs != null) 'clapMarkerMs': clapMarkerMs,
    if (driftPpm != null) 'driftPpm': driftPpm,
    if (measuredDriftMs != null) 'measuredDriftMs': measuredDriftMs,
  };

  factory MulticamAngleSource.fromJson(
    Map<String, dynamic> j,
  ) => MulticamAngleSource(
    angleId: (j['angleId'] as String?) ?? (j['angle_id'] as String?) ?? '',
    label: (j['label'] as String?) ?? '',
    mediaRef: (j['mediaRef'] as String?) ?? (j['media_ref'] as String?) ?? '',
    durationMs: integer(j['durationMs'] ?? j['duration_ms']),
    fps: number(j['fps']),
    startTimecodeMs: optionalInt(
      j['startTimecodeMs'] ?? j['start_timecode_ms'],
    ),
    startTimecode: optionalString(j['startTimecode'] ?? j['start_timecode']),
    audioPeakOffsetMs: optionalInt(
      j['audioPeakOffsetMs'] ?? j['audio_peak_offset_ms'],
    ),
    clapMarkerMs: optionalInt(j['clapMarkerMs'] ?? j['clap_marker_ms']),
    driftPpm: optionalDouble(j['driftPpm'] ?? j['drift_ppm']),
    measuredDriftMs: optionalInt(
      j['measuredDriftMs'] ?? j['measured_drift_ms'],
    ),
  );

  @override
  bool operator ==(Object other) =>
      other is MulticamAngleSource &&
      other.angleId == angleId &&
      other.label == label &&
      other.mediaRef == mediaRef &&
      other.durationMs == durationMs &&
      other.fps == fps &&
      other.startTimecodeMs == startTimecodeMs &&
      other.startTimecode == startTimecode &&
      other.audioPeakOffsetMs == audioPeakOffsetMs &&
      other.clapMarkerMs == clapMarkerMs &&
      other.driftPpm == driftPpm &&
      other.measuredDriftMs == measuredDriftMs;

  @override
  int get hashCode => Object.hash(
    angleId,
    label,
    mediaRef,
    durationMs,
    fps,
    startTimecodeMs,
    startTimecode,
    audioPeakOffsetMs,
    clapMarkerMs,
    driftPpm,
    measuredDriftMs,
  );
}

/// Planner configuration for a single sync pass.
final class MulticamSyncConfig {
  MulticamSyncConfig({
    required this.mode,
    this.referenceAngleId,
    this.maxAllowedDriftMs = defaultMaxAllowedDriftMs,
    this.clampNegativeOffsets = true,
  }) {
    if (referenceAngleId != null && referenceAngleId!.isEmpty) {
      throw ArgumentError('referenceAngleId must not be empty when provided');
    }
    if (maxAllowedDriftMs <= 0) {
      throw ArgumentError('maxAllowedDriftMs must be > 0');
    }
  }

  static const int defaultMaxAllowedDriftMs = 100;

  final MulticamSyncMode mode;

  /// Optional named reference angle. When omitted, the first supplied angle
  /// is used as the pre-clamp origin (offset 0).
  final String? referenceAngleId;

  /// Maximum tolerated absolute drift, in milliseconds.
  final int maxAllowedDriftMs;

  /// When `true` (default), the common timeline is shifted so every angle
  /// starts at `>= 0`. Relative sync is preserved; the shift is recorded as
  /// [MulticamSyncPlan.clampedOffsetMs].
  final bool clampNegativeOffsets;

  Map<String, dynamic> toJson() => {
    'mode': mode.name,
    if (referenceAngleId != null) 'referenceAngleId': referenceAngleId,
    'maxAllowedDriftMs': maxAllowedDriftMs,
    'clampNegativeOffsets': clampNegativeOffsets,
  };

  factory MulticamSyncConfig.fromJson(
    Map<String, dynamic> j,
  ) => MulticamSyncConfig(
    mode: MulticamSyncMode.values.byName((j['mode'] as String?) ?? 'timecode'),
    referenceAngleId: optionalString(
      j['referenceAngleId'] ?? j['reference_angle_id'],
    ),
    maxAllowedDriftMs:
        j['maxAllowedDriftMs'] == null && j['max_allowed_drift_ms'] == null
        ? defaultMaxAllowedDriftMs
        : integer(j['maxAllowedDriftMs'] ?? j['max_allowed_drift_ms']),
    clampNegativeOffsets:
        j['clampNegativeOffsets'] == null && j['clamp_negative_offsets'] == null
        ? true
        : j['clampNegativeOffsets'] as bool? ??
              j['clamp_negative_offsets'] as bool,
  );

  @override
  bool operator ==(Object other) =>
      other is MulticamSyncConfig &&
      other.mode == mode &&
      other.referenceAngleId == referenceAngleId &&
      other.maxAllowedDriftMs == maxAllowedDriftMs &&
      other.clampNegativeOffsets == clampNegativeOffsets;

  @override
  int get hashCode => Object.hash(
    mode,
    referenceAngleId,
    maxAllowedDriftMs,
    clampNegativeOffsets,
  );
}
