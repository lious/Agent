/// FFmpeg 7.1.5 audio alignment filter description for one camera.
/// Web-safe: no dart:io.
library;

import 'dart:convert';

import 'multicam_sync_units.dart';

/// Delay / trim parameters consumed by the Phase 19.01 E2E script
/// (and by callers that want to apply a [MulticamSyncPlan]).
///
/// [audioFilter] is a complete FFmpeg 7.1.5 `adelay` fragment using
/// milliseconds and `all=1` so it is valid for any channel count.
/// [delayMs] equals [CameraSyncAlignment.timelineStartMs].
final class CameraAlignFilter {
  CameraAlignFilter({
    required this.cameraId,
    required double delayMs,
    required this.audioFilter,
  }) : delayMs = canonicalizeSyncDouble(delayMs, 'delayMs') {
    requireNonEmpty(cameraId, 'cameraId');
    requireNonEmpty(audioFilter, 'audioFilter');
    if (this.delayMs < -multicamUnitEpsilon) {
      throw ArgumentError.value(this.delayMs, 'delayMs', 'must be >= 0');
    }
  }

  /// Build an `adelay` description from a unified-timeline start.
  factory CameraAlignFilter.fromTimelineStart({
    required String cameraId,
    required double timelineStartMs,
  }) {
    final delayMs = canonicalizeSyncDouble(timelineStartMs, 'timelineStartMs');
    if (delayMs < -multicamUnitEpsilon) {
      throw ArgumentError.value(delayMs, 'timelineStartMs', 'must be >= 0');
    }
    final clamped = delayMs < 0 ? 0.0 : delayMs;
    final audioFilter = clamped <= multicamUnitEpsilon
        ? 'anull'
        : 'adelay=${formatCanonicalDouble(clamped)}:all=1';
    return CameraAlignFilter(
      cameraId: cameraId,
      delayMs: clamped,
      audioFilter: audioFilter,
    );
  }

  static const jsonKeys = <String>['cameraId', 'delayMs', 'audioFilter'];

  final String cameraId;
  final double delayMs;
  final String audioFilter;

  Map<String, Object?> toJson() => {
    'cameraId': cameraId,
    'delayMs': delayMs,
    'audioFilter': audioFilter,
  };

  String toCanonicalJson() => encodeCanonicalSyncJson(toJson());

  static CameraAlignFilter fromJson(Map<String, Object?> json) {
    return CameraAlignFilter(
      cameraId: requireJsonStringArg(json, 'cameraId'),
      delayMs: requireJsonFiniteArg(json, 'delayMs'),
      audioFilter: requireJsonStringArg(json, 'audioFilter'),
    );
  }

  static CameraAlignFilter fromCanonicalJson(String encoded) {
    return CameraAlignFilter.fromJson(
      asStringKeyedMap(jsonDecode(encoded), 'alignFilter'),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is CameraAlignFilter &&
        other.cameraId == cameraId &&
        other.delayMs == delayMs &&
        other.audioFilter == audioFilter;
  }

  @override
  int get hashCode => Object.hash(cameraId, delayMs, audioFilter);
}
