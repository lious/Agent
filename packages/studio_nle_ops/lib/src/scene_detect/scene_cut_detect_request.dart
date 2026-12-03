import 'json_values.dart';

/// Request sent to a [LocalSceneCutDetector]. Identifiers are opaque
/// strings; this contract never opens files or imports `dart:io`.
final class SceneCutDetectRequest {
  SceneCutDetectRequest({
    required this.mediaRef,
    this.sensitivityThreshold = defaultSensitivityThreshold,
    this.minSceneDurationMs = defaultMinSceneDurationMs,
    this.startMs,
    this.endMs,
  }) {
    validate();
  }

  static const double defaultSensitivityThreshold = 0.35;
  static const int defaultMinSceneDurationMs = 400;

  final String mediaRef;

  /// Sensitivity threshold in `(0, 1]`. Lower values are more sensitive.
  final double sensitivityThreshold;

  /// Minimum accepted scene length, used to suppress jittery cuts.
  final int minSceneDurationMs;

  /// Optional inclusive start of the detection window, in milliseconds.
  final int? startMs;

  /// Optional exclusive end of the detection window, in milliseconds.
  final int? endMs;

  /// Re-check constructor invariants. Newly constructed requests are valid.
  void validate() {
    if (mediaRef.isEmpty) {
      throw ArgumentError('mediaRef must not be empty');
    }
    finite(sensitivityThreshold, 'sensitivityThreshold');
    if (sensitivityThreshold <= 0 || sensitivityThreshold > 1) {
      throw ArgumentError('sensitivityThreshold must be in (0, 1]');
    }
    if (minSceneDurationMs <= 0) {
      throw ArgumentError('minSceneDurationMs must be > 0');
    }
    if (startMs != null && startMs! < 0) {
      throw ArgumentError('startMs must be >= 0');
    }
    if (endMs != null && endMs! <= 0) {
      throw ArgumentError('endMs must be > 0');
    }
    if (startMs != null && endMs != null && startMs! >= endMs!) {
      throw ArgumentError('startMs must be < endMs');
    }
  }

  Map<String, dynamic> toJson() => {
    'mediaRef': mediaRef,
    'sensitivityThreshold': sensitivityThreshold,
    'minSceneDurationMs': minSceneDurationMs,
    if (startMs != null) 'startMs': startMs,
    if (endMs != null) 'endMs': endMs,
  };

  factory SceneCutDetectRequest.fromJson(Map<String, dynamic> j) =>
      SceneCutDetectRequest(
        mediaRef:
            (j['mediaRef'] as String?) ?? (j['media_ref'] as String?) ?? '',
        sensitivityThreshold:
            j['sensitivityThreshold'] == null &&
                j['sensitivity_threshold'] == null &&
                j['threshold'] == null
            ? defaultSensitivityThreshold
            : number(
                j['sensitivityThreshold'] ??
                    j['sensitivity_threshold'] ??
                    j['threshold'],
              ),
        minSceneDurationMs:
            j['minSceneDurationMs'] == null &&
                j['min_scene_duration_ms'] == null &&
                j['minSceneMs'] == null
            ? defaultMinSceneDurationMs
            : number(
                j['minSceneDurationMs'] ??
                    j['min_scene_duration_ms'] ??
                    j['minSceneMs'],
              ).round(),
        startMs: _optionalInt(j['startMs'] ?? j['start_ms']),
        endMs: _optionalInt(j['endMs'] ?? j['end_ms']),
      );

  @override
  bool operator ==(Object other) =>
      other is SceneCutDetectRequest &&
      other.mediaRef == mediaRef &&
      other.sensitivityThreshold == sensitivityThreshold &&
      other.minSceneDurationMs == minSceneDurationMs &&
      other.startMs == startMs &&
      other.endMs == endMs;

  @override
  int get hashCode => Object.hash(
    mediaRef,
    sensitivityThreshold,
    minSceneDurationMs,
    startMs,
    endMs,
  );
}

int? _optionalInt(Object? value) {
  if (value == null) return null;
  return number(value).round();
}
