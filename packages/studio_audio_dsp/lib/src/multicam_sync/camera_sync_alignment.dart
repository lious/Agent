/// Per-camera alignment result. Web-safe: no dart:io.
library;

import 'dart:convert';

import 'multicam_sync_drift_warning.dart';
import 'multicam_sync_method.dart';
import 'multicam_sync_units.dart';

/// Alignment of one camera onto the reference and unified timelines.
///
/// See the sign convention in `multicam_sync_units.dart`:
/// [relativeOffsetMs] is the start of this camera on the *reference
/// camera's* timeline (positive = started later). [timelineStartMs]
/// is that start after shifting the earliest camera to `0.0` ms, and
/// is the FFmpeg `adelay` in milliseconds. [offsetFrames] is
/// `relativeOffsetMs * frameRate / 1000` (signed, fractional).
final class CameraSyncAlignment {
  CameraSyncAlignment({
    required this.cameraId,
    required this.isReference,
    required double relativeOffsetMs,
    required double offsetFrames,
    required double timelineStartMs,
    required double durationMs,
    required double confidence,
    required this.methodUsed,
    required this.meetsConfidenceThreshold,
    List<MulticamSyncDriftWarning> warnings = const [],
  }) : relativeOffsetMs = canonicalizeSyncDouble(
         relativeOffsetMs,
         'relativeOffsetMs',
       ),
       offsetFrames = canonicalizeSyncDouble(offsetFrames, 'offsetFrames'),
       timelineStartMs = canonicalizeSyncDouble(
         timelineStartMs,
         'timelineStartMs',
       ),
       durationMs = canonicalizeSyncDouble(durationMs, 'durationMs'),
       confidence = canonicalizeUnitInterval(confidence, 'confidence'),
       warnings = List<MulticamSyncDriftWarning>.unmodifiable(warnings) {
    requireNonEmpty(cameraId, 'cameraId');
    if (this.timelineStartMs < -multicamUnitEpsilon) {
      throw ArgumentError.value(
        this.timelineStartMs,
        'timelineStartMs',
        'must be >= 0 (unified timeline starts at the earliest camera)',
      );
    }
    if (this.durationMs <= 0) {
      throw ArgumentError.value(this.durationMs, 'durationMs', 'must be > 0');
    }
    if (isReference && this.relativeOffsetMs.abs() > multicamUnitEpsilon) {
      throw ArgumentError.value(
        this.relativeOffsetMs,
        'relativeOffsetMs',
        'must be 0 for the reference camera',
      );
    }
  }

  static const jsonKeys = <String>[
    'cameraId',
    'isReference',
    'relativeOffsetMs',
    'offsetFrames',
    'timelineStartMs',
    'durationMs',
    'confidence',
    'methodUsed',
    'meetsConfidenceThreshold',
    'warnings',
  ];

  final String cameraId;
  final bool isReference;

  /// Start of this camera on the reference camera's native timeline.
  final double relativeOffsetMs;

  /// [relativeOffsetMs] expressed in frames at the plan frame rate.
  final double offsetFrames;

  /// Start of this camera on the unified timeline (`>= 0`).
  final double timelineStartMs;
  final double durationMs;
  final double confidence;
  final MulticamSyncMethod methodUsed;
  final bool meetsConfidenceThreshold;
  final List<MulticamSyncDriftWarning> warnings;

  /// Unified-timeline end of this camera's media.
  double get timelineEndMs => timelineStartMs + durationMs;

  Map<String, Object?> toJson() => {
    'cameraId': cameraId,
    'isReference': isReference,
    'relativeOffsetMs': relativeOffsetMs,
    'offsetFrames': offsetFrames,
    'timelineStartMs': timelineStartMs,
    'durationMs': durationMs,
    'confidence': confidence,
    'methodUsed': methodUsed.id,
    'meetsConfidenceThreshold': meetsConfidenceThreshold,
    'warnings': [for (final warning in warnings) warning.toJson()],
  };

  String toCanonicalJson() => encodeCanonicalSyncJson(toJson());

  static CameraSyncAlignment fromJson(Map<String, Object?> json) {
    return CameraSyncAlignment(
      cameraId: requireJsonStringArg(json, 'cameraId'),
      isReference: requireJsonBoolArg(json, 'isReference'),
      relativeOffsetMs: requireJsonFiniteArg(json, 'relativeOffsetMs'),
      offsetFrames: requireJsonFiniteArg(json, 'offsetFrames'),
      timelineStartMs: requireJsonFiniteArg(json, 'timelineStartMs'),
      durationMs: requireJsonFiniteArg(json, 'durationMs'),
      confidence: requireJsonFiniteArg(json, 'confidence'),
      methodUsed: MulticamSyncMethod.fromId(
        requireJsonStringArg(json, 'methodUsed'),
      ),
      meetsConfidenceThreshold: requireJsonBoolArg(
        json,
        'meetsConfidenceThreshold',
      ),
      warnings: [
        for (final item in requireJsonListArg(json, 'warnings'))
          MulticamSyncDriftWarning.fromJson(asStringKeyedMap(item, 'warning')),
      ],
    );
  }

  static CameraSyncAlignment fromCanonicalJson(String encoded) {
    return CameraSyncAlignment.fromJson(
      asStringKeyedMap(jsonDecode(encoded), 'alignment'),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is CameraSyncAlignment &&
        other.cameraId == cameraId &&
        other.isReference == isReference &&
        other.relativeOffsetMs == relativeOffsetMs &&
        other.offsetFrames == offsetFrames &&
        other.timelineStartMs == timelineStartMs &&
        other.durationMs == durationMs &&
        other.confidence == confidence &&
        other.methodUsed == methodUsed &&
        other.meetsConfidenceThreshold == meetsConfidenceThreshold &&
        listEquals(other.warnings, warnings);
  }

  @override
  int get hashCode => Object.hash(
    cameraId,
    isReference,
    relativeOffsetMs,
    offsetFrames,
    timelineStartMs,
    durationMs,
    confidence,
    methodUsed,
    meetsConfidenceThreshold,
    Object.hashAll(warnings),
  );
}
