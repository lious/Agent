/// Drift / disagreement warning raised by the sync engine.
/// Web-safe: no dart:io.
library;

import 'dart:convert';

import 'multicam_sync_units.dart';

/// Kind of hybrid-verify or clock-drift warning.
enum MulticamSyncDriftKind {
  /// SMPTE offset and audio-NCC offset disagree by more than the
  /// configured threshold.
  timecodeAudioMismatch('timecode_audio_mismatch'),

  /// First-half and second-half audio-NCC offsets disagree by more
  /// than the configured threshold (clock drift / stretch).
  clockDrift('clock_drift'),

  /// The audio estimate did not meet the confidence threshold.
  lowConfidence('low_confidence'),

  /// The camera's envelope was effectively silent, so NCC is undefined.
  insufficientAudioEnergy('insufficient_audio_energy');

  const MulticamSyncDriftKind(this.id);

  final String id;

  static const List<MulticamSyncDriftKind> catalog = <MulticamSyncDriftKind>[
    MulticamSyncDriftKind.timecodeAudioMismatch,
    MulticamSyncDriftKind.clockDrift,
    MulticamSyncDriftKind.lowConfidence,
    MulticamSyncDriftKind.insufficientAudioEnergy,
  ];

  static MulticamSyncDriftKind fromId(String id) {
    return MulticamSyncDriftKind.values.firstWhere(
      (value) => value.id == id,
      orElse: () => throw ArgumentError.value(
        id,
        'kind',
        'unknown multicam drift warning kind',
      ),
    );
  }
}

/// A deterministic, serializable warning attached to a camera or to
/// the plan as a whole.
final class MulticamSyncDriftWarning {
  MulticamSyncDriftWarning({
    required this.cameraId,
    required this.kind,
    required this.message,
    required double measuredDeltaMs,
    required double thresholdMs,
    double? primaryValueMs,
    double? secondaryValueMs,
  }) : measuredDeltaMs = canonicalizeSyncDouble(
         measuredDeltaMs,
         'measuredDeltaMs',
       ),
       thresholdMs = canonicalizeSyncDouble(thresholdMs, 'thresholdMs'),
       primaryValueMs = primaryValueMs == null
           ? null
           : canonicalizeSyncDouble(primaryValueMs, 'primaryValueMs'),
       secondaryValueMs = secondaryValueMs == null
           ? null
           : canonicalizeSyncDouble(secondaryValueMs, 'secondaryValueMs') {
    requireNonEmpty(cameraId, 'cameraId');
    requireNonEmpty(message, 'message');
    if (this.thresholdMs < 0) {
      throw ArgumentError.value(
        this.thresholdMs,
        'thresholdMs',
        'must be >= 0',
      );
    }
  }

  static const jsonKeys = <String>[
    'cameraId',
    'kind',
    'message',
    'measuredDeltaMs',
    'thresholdMs',
    'primaryValueMs',
    'secondaryValueMs',
  ];

  final String cameraId;
  final MulticamSyncDriftKind kind;
  final String message;
  final double measuredDeltaMs;
  final double thresholdMs;
  final double? primaryValueMs;
  final double? secondaryValueMs;

  Map<String, Object?> toJson() => {
    'cameraId': cameraId,
    'kind': kind.id,
    'message': message,
    'measuredDeltaMs': measuredDeltaMs,
    'thresholdMs': thresholdMs,
    'primaryValueMs': primaryValueMs,
    'secondaryValueMs': secondaryValueMs,
  };

  String toCanonicalJson() => encodeCanonicalSyncJson(toJson());

  static MulticamSyncDriftWarning fromJson(Map<String, Object?> json) {
    return MulticamSyncDriftWarning(
      cameraId: requireJsonStringArg(json, 'cameraId'),
      kind: MulticamSyncDriftKind.fromId(requireJsonStringArg(json, 'kind')),
      message: requireJsonStringArg(json, 'message'),
      measuredDeltaMs: requireJsonFiniteArg(json, 'measuredDeltaMs'),
      thresholdMs: requireJsonFiniteArg(json, 'thresholdMs'),
      primaryValueMs: requireJsonNullableFiniteArg(json, 'primaryValueMs'),
      secondaryValueMs: requireJsonNullableFiniteArg(json, 'secondaryValueMs'),
    );
  }

  static MulticamSyncDriftWarning fromCanonicalJson(String encoded) {
    return MulticamSyncDriftWarning.fromJson(
      asStringKeyedMap(jsonDecode(encoded), 'warning'),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is MulticamSyncDriftWarning &&
        other.cameraId == cameraId &&
        other.kind == kind &&
        other.message == message &&
        other.measuredDeltaMs == measuredDeltaMs &&
        other.thresholdMs == thresholdMs &&
        other.primaryValueMs == primaryValueMs &&
        other.secondaryValueMs == secondaryValueMs;
  }

  @override
  int get hashCode => Object.hash(
    cameraId,
    kind,
    message,
    measuredDeltaMs,
    thresholdMs,
    primaryValueMs,
    secondaryValueMs,
  );
}
