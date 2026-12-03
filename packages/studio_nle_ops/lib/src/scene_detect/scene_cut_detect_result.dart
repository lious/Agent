import 'dart:convert';

import 'json_values.dart';
import 'scene_cut_point.dart';

/// Version id for the external local scene-cut detector JSON contract.
const String localSceneCutDetectSchemaVersion = 'studio.localSceneCutDetect.v1';

/// Engine id emitted by `tools/local_scene/detect_scenes.py`.
const String localSceneCutDetectEngineId =
    'studio.local_scene.hsv_framediff.v1';

enum SceneCutDetectStatus { available, unavailable, degraded }

/// Honest reason codes used when a detector cannot produce cuts.
abstract final class SceneCutUnavailableReasons {
  static const runnerUnavailable = 'runnerUnavailable';
  static const webUnsupported = 'webUnsupported';
  static const runnerMissing = 'runnerMissing';
  static const invalidRequest = 'invalidRequest';
  static const detectionFailed = 'detectionFailed';
  static const emptyMedia = 'emptyMedia';
}

/// Parsed (or runner-produced) scene-cut detection report.
final class SceneCutDetectResult {
  SceneCutDetectResult({
    required this.available,
    required this.status,
    required this.engineId,
    required this.fps,
    required this.durationMs,
    required this.sceneCount,
    this.performsModelInference = false,
    this.frameCount,
    this.threshold,
    this.minSceneDurationMs,
    this.reasonCode,
    this.message = '',
    this.honestyNote = defaultHonesty,
    this.mediaRef = '',
    this.schemaVersion = localSceneCutDetectSchemaVersion,
    List<int> cutTimestampsMs = const [],
    List<SceneCutPoint> cuts = const [],
  }) : cutTimestampsMs = List.unmodifiable(_copyInts(cutTimestampsMs)),
       cuts = List.unmodifiable(List<SceneCutPoint>.from(cuts)) {
    if (schemaVersion != localSceneCutDetectSchemaVersion) {
      throw FormatException('Unsupported schemaVersion: $schemaVersion');
    }
    finite(fps, 'fps');
    if (fps < 0) throw ArgumentError('fps must be >= 0');
    if (durationMs < 0) throw ArgumentError('durationMs must be >= 0');
    if (sceneCount < 0) throw ArgumentError('sceneCount must be >= 0');
    if (frameCount != null && frameCount! < 0) {
      throw ArgumentError('frameCount must be >= 0');
    }
    if (threshold != null) {
      finite(threshold!, 'threshold');
      if (threshold! <= 0 || threshold! > 1) {
        throw ArgumentError('threshold must be in (0, 1]');
      }
    }
    if (minSceneDurationMs != null && minSceneDurationMs! <= 0) {
      throw ArgumentError('minSceneDurationMs must be > 0');
    }
    for (final ts in this.cutTimestampsMs) {
      if (ts < 0) {
        throw ArgumentError('cutTimestampsMs entries must be >= 0');
      }
    }
    if (available && status == SceneCutDetectStatus.unavailable) {
      throw ArgumentError('Available results cannot use status=unavailable');
    }
    if (!available && status == SceneCutDetectStatus.available) {
      throw ArgumentError('Unavailable results cannot use status=available');
    }
    if (performsModelInference && (!available || engineId.isEmpty)) {
      throw ArgumentError(
        'A scene-cut result must not claim model inference unless '
        'available is true and engineId is non-empty',
      );
    }
    _assertConsistency();
  }

  factory SceneCutDetectResult.unavailable({
    required String reasonCode,
    String engineId = 'studio.local_scene.unavailable',
    String honestyNote = unavailableHonesty,
    String message = '',
    String mediaRef = '',
    double fps = 0,
    int durationMs = 0,
    int frameCount = 0,
    double? threshold,
    int? minSceneDurationMs,
  }) => SceneCutDetectResult(
    available: false,
    status: SceneCutDetectStatus.unavailable,
    engineId: engineId,
    fps: fps,
    durationMs: durationMs,
    sceneCount: 0,
    performsModelInference: false,
    frameCount: frameCount,
    threshold: threshold,
    minSceneDurationMs: minSceneDurationMs,
    reasonCode: reasonCode,
    message: message,
    honestyNote: honestyNote,
    mediaRef: mediaRef,
  );

  final bool available;
  final SceneCutDetectStatus status;
  final String engineId;
  final double fps;
  final int durationMs;
  final int sceneCount;
  final bool performsModelInference;
  final int? frameCount;
  final double? threshold;
  final int? minSceneDurationMs;
  final String? reasonCode;
  final String message, honestyNote, mediaRef;
  final String schemaVersion;
  final List<int> cutTimestampsMs;
  final List<SceneCutPoint> cuts;

  static const defaultHonesty =
      'Local open-source scene cuts produced by an explicit runner. '
      'This is classical computer vision (HSV histogram + frame difference), '
      'not a cloud AI service and not a claim of production-grade shot '
      'detection on every edit style.';

  static const unavailableHonesty =
      'Local scene-cut detection is unavailable. No cut points were invented. '
      'Callers should leave the source clip unsplit.';

  void _assertConsistency() {
    if (!available) {
      if (cutTimestampsMs.isNotEmpty || cuts.isNotEmpty || sceneCount != 0) {
        throw ArgumentError(
          'Unavailable results must have empty cuts, empty '
          'cutTimestampsMs, and sceneCount == 0',
        );
      }
      return;
    }
    if (!_isSortedUnique(cutTimestampsMs)) {
      throw ArgumentError('cutTimestampsMs must be strictly ascending');
    }
    if (cuts.isNotEmpty) {
      if (cuts.length != cutTimestampsMs.length) {
        throw ArgumentError(
          'cuts and cutTimestampsMs must have the same length',
        );
      }
      for (var i = 0; i < cuts.length; i++) {
        if (cuts[i].timestampMs != cutTimestampsMs[i]) {
          throw ArgumentError(
            'cuts[$i].timestampMs does not match cutTimestampsMs[$i]',
          );
        }
      }
    }
    final expectedScenes = durationMs > 0 ? cutTimestampsMs.length + 1 : 0;
    if (sceneCount != expectedScenes) {
      throw ArgumentError(
        'sceneCount must equal cutTimestampsMs.length + 1 when '
        'durationMs > 0, otherwise 0 (expected $expectedScenes, '
        'got $sceneCount)',
      );
    }
  }

  Map<String, dynamic> toJson() => {
    'schemaVersion': schemaVersion,
    'available': available,
    'status': status.name,
    'engineId': engineId,
    'performsModelInference': performsModelInference,
    'fps': fps,
    'durationMs': durationMs,
    'sceneCount': sceneCount,
    'cutTimestampsMs': List<int>.from(cutTimestampsMs),
    'cuts': cuts.map((c) => c.toJson()).toList(),
    'honestyNote': honestyNote,
    'message': message,
    if (frameCount != null) 'frameCount': frameCount,
    if (threshold != null) 'threshold': threshold,
    if (minSceneDurationMs != null) 'minSceneDurationMs': minSceneDurationMs,
    if (reasonCode != null) 'reasonCode': reasonCode,
    if (mediaRef.isNotEmpty) 'mediaRef': mediaRef,
  };

  factory SceneCutDetectResult.fromJson(Map<String, dynamic> j) =>
      LocalSceneCutDetectJsonParser.parse(j);

  @override
  bool operator ==(Object other) =>
      other is SceneCutDetectResult &&
      other.available == available &&
      other.status == status &&
      other.engineId == engineId &&
      other.fps == fps &&
      other.durationMs == durationMs &&
      other.sceneCount == sceneCount &&
      other.performsModelInference == performsModelInference &&
      other.frameCount == frameCount &&
      other.threshold == threshold &&
      other.minSceneDurationMs == minSceneDurationMs &&
      other.reasonCode == reasonCode &&
      other.message == message &&
      other.honestyNote == honestyNote &&
      other.mediaRef == mediaRef &&
      other.schemaVersion == schemaVersion &&
      listEquals(other.cutTimestampsMs, cutTimestampsMs) &&
      listEquals(other.cuts, cuts);

  @override
  int get hashCode => Object.hash(
    available,
    status,
    engineId,
    fps,
    durationMs,
    sceneCount,
    performsModelInference,
    frameCount,
    threshold,
    minSceneDurationMs,
    reasonCode,
    message,
    honestyNote,
    mediaRef,
    schemaVersion,
    Object.hashAll(cutTimestampsMs),
    Object.hashAll(cuts),
  );
}

/// Deterministic parser for `studio.localSceneCutDetect.v1` runner output.
abstract final class LocalSceneCutDetectJsonParser {
  static SceneCutDetectResult parse(Object? raw) {
    final j = object(raw);
    final schema =
        j['schemaVersion'] as String? ??
        j['schema_version'] as String? ??
        (j['version'] == 1 ? localSceneCutDetectSchemaVersion : null);
    if (schema != localSceneCutDetectSchemaVersion) {
      throw FormatException(
        'Expected schemaVersion $localSceneCutDetectSchemaVersion',
      );
    }
    final cuts = <SceneCutPoint>[
      for (final item in (j['cuts'] as List? ?? const []))
        SceneCutPoint.fromJson(object(item)),
    ];
    final rawTimestamps = j['cutTimestampsMs'] ?? j['cut_timestamps_ms'];
    final timestamps = <int>[
      if (rawTimestamps is List)
        for (final item in rawTimestamps) number(item).round()
      else
        for (final cut in cuts) cut.timestampMs,
    ];
    if (cuts.isEmpty && timestamps.isNotEmpty) {
      cuts.addAll([
        for (final ts in timestamps) SceneCutPoint.fromTimestamp(ts),
      ]);
    }
    final available = j['available'] as bool? ?? timestamps.isNotEmpty;
    final statusName = j['status'] as String?;
    final status = statusName == null
        ? (available
              ? SceneCutDetectStatus.available
              : SceneCutDetectStatus.unavailable)
        : SceneCutDetectStatus.values.byName(statusName);
    final durationMs = number(j['durationMs'] ?? j['duration_ms'] ?? 0).round();
    final derivedScenes = !available
        ? 0
        : (durationMs > 0 ? timestamps.length + 1 : 0);
    final sceneCountRaw = j['sceneCount'] ?? j['scene_count'];
    final sceneCount = sceneCountRaw == null
        ? derivedScenes
        : number(sceneCountRaw).round();
    return SceneCutDetectResult(
      available: available,
      status: status,
      engineId: j['engineId'] as String? ?? j['engine_id'] as String? ?? '',
      fps: j['fps'] == null ? 0 : number(j['fps']),
      durationMs: durationMs,
      sceneCount: sceneCount,
      performsModelInference:
          j['performsModelInference'] as bool? ??
          j['performs_model_inference'] as bool? ??
          false,
      frameCount: _optionalInt(j['frameCount'] ?? j['frame_count']),
      threshold: j['threshold'] == null && j['sensitivityThreshold'] == null
          ? null
          : number(j['threshold'] ?? j['sensitivityThreshold']),
      minSceneDurationMs: _optionalInt(
        j['minSceneDurationMs'] ?? j['min_scene_duration_ms'],
      ),
      reasonCode:
          j['reasonCode'] as String? ??
          j['reason_code'] as String? ??
          j['unavailableReasonCode'] as String?,
      message: j['message'] as String? ?? '',
      honestyNote:
          j['honestyNote'] as String? ??
          j['honesty_note'] as String? ??
          j['honesty'] as String? ??
          SceneCutDetectResult.defaultHonesty,
      mediaRef: j['mediaRef'] as String? ?? j['media_ref'] as String? ?? '',
      schemaVersion: localSceneCutDetectSchemaVersion,
      cutTimestampsMs: timestamps,
      cuts: cuts,
    );
  }

  static SceneCutDetectResult parseString(String jsonText) =>
      parse(jsonDecode(jsonText));
}

int? _optionalInt(Object? value) {
  if (value == null) return null;
  return number(value).round();
}

List<int> _copyInts(List<int> values) => [for (final v in values) v];

bool _isSortedUnique(List<int> values) {
  for (var i = 1; i < values.length; i++) {
    if (values[i] <= values[i - 1]) return false;
  }
  return true;
}
