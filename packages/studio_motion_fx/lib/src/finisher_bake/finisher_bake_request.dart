/// Planning request: frame size, rate, duration and ordered bake segments.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'finisher_bake_enums.dart';
import 'finisher_bake_exceptions.dart';
import 'finisher_bake_json.dart';
import 'finisher_bake_preset.dart';

/// Maximum accepted frame width or height (8K inclusive).
const int motionFinisherBakeMaxDimension = 7680;

/// Minimum accepted even frame width or height.
const int motionFinisherBakeMinDimension = 2;

/// Minimum accepted source frame rate, in frames per second.
const double motionFinisherBakeMinFrameRate = 0.1;

/// Maximum accepted source frame rate, in frames per second.
const double motionFinisherBakeMaxFrameRate = 240.0;

/// Inclusive lower bound for a source duration, in seconds.
const double motionFinisherBakeMinDurationSeconds = 0.001;

/// Inclusive upper bound for a source duration, in seconds (24 hours).
const double motionFinisherBakeMaxDurationSeconds = 86400.0;

/// Maximum accepted preview frame index.
const int motionFinisherBakeMaxPreviewFrameIndex = 1000000;

/// Maximum number of ordered bake segments in one request.
const int motionFinisherBakeMaxSegmentCount = 32;

/// Immutable planner input. Web-safe: no `dart:io`.
///
/// Either a built-in [preset] supplies the ordered segment ids, or the
/// caller passes [segmentPresetIds] directly (which overrides the
/// preset list when non-null). Unknown / forbidden segment ids are
/// preserved so the planner can return `invalidBakeSpec` and an empty
/// graph. Non-finite numbers throw [ArgumentError].
final class MotionFinisherBakeRequest {
  /// Creates a request after applying geometry and segment guard-rails.
  factory MotionFinisherBakeRequest({
    required MotionFinisherBakePreset preset,
    required int width,
    required int height,
    double durationSeconds = 2.0,
    double frameRate = 24.0,
    List<String>? segmentPresetIds,
    MotionFinisherBakeOutputIntent intent =
        MotionFinisherBakeOutputIntent.export,
    bool generatePreviewFrame = false,
    int previewFrameIndex = 0,
  }) {
    final segments = <String>[
      for (final raw in (segmentPresetIds ?? preset.segmentPresetIds))
        raw.trim(),
    ];
    if (segments.length > motionFinisherBakeMaxSegmentCount) {
      throw MotionFinisherBakeException(
        MotionFinisherBakeErrorCode.invalidField,
        'segmentPresetIds length must be <= $motionFinisherBakeMaxSegmentCount',
      );
    }
    for (final segment in segments) {
      if (segment.isEmpty) {
        throw const MotionFinisherBakeException(
          MotionFinisherBakeErrorCode.invalidField,
          'segmentPresetIds must not contain empty ids',
        );
      }
    }
    return MotionFinisherBakeRequest._(
      preset: preset,
      width: _requireEvenDimension(width, 'width'),
      height: _requireEvenDimension(height, 'height'),
      durationSeconds: requireRange(
        durationSeconds,
        'durationSeconds',
        motionFinisherBakeMinDurationSeconds,
        motionFinisherBakeMaxDurationSeconds,
      ),
      frameRate: requireRange(
        frameRate,
        'frameRate',
        motionFinisherBakeMinFrameRate,
        motionFinisherBakeMaxFrameRate,
      ),
      segmentPresetIds: List<String>.unmodifiable(segments),
      intent: intent,
      generatePreviewFrame: generatePreviewFrame,
      previewFrameIndex: requireIntRange(
        previewFrameIndex,
        'previewFrameIndex',
        0,
        motionFinisherBakeMaxPreviewFrameIndex,
      ),
    );
  }

  const MotionFinisherBakeRequest._({
    required this.preset,
    required this.width,
    required this.height,
    required this.durationSeconds,
    required this.frameRate,
    required this.segmentPresetIds,
    required this.intent,
    required this.generatePreviewFrame,
    required this.previewFrameIndex,
  });

  /// Selected built-in or custom bake preset.
  final MotionFinisherBakePreset preset;

  /// Source / output width in pixels (even).
  final int width;

  /// Source / output height in pixels (even).
  final int height;

  /// Source duration in seconds (preserved by the plan).
  final double durationSeconds;

  /// Source frame rate in frames per second.
  final double frameRate;

  /// Ordered segment ids actually planned (may override the preset list).
  final List<String> segmentPresetIds;

  /// Whether [MotionFinisherBakePlan.filterGraph] is export or preview.
  final MotionFinisherBakeOutputIntent intent;

  /// When true and [intent] is preview, ask underlying planners for a
  /// single `select` frame. Bake itself still only composes graphs.
  final bool generatePreviewFrame;

  /// Preview frame index forwarded to underlying planners when selected.
  final int previewFrameIndex;

  /// `${width}x${height}` token for warnings and honesty echo.
  String get sizeToken => '${width}x$height';

  /// Whether the caller overrode the preset's segment list.
  bool get hasSegmentOverride {
    final presetIds = preset.segmentPresetIds;
    if (presetIds.length != segmentPresetIds.length) {
      return true;
    }
    for (var i = 0; i < presetIds.length; i++) {
      if (presetIds[i] != segmentPresetIds[i]) {
        return true;
      }
    }
    return false;
  }

  /// Canonical JSON object with lexicographic keys.
  Map<String, dynamic> toJson() => {
        'durationSeconds': durationSeconds,
        'frameRate': frameRate,
        'generatePreviewFrame': generatePreviewFrame,
        'height': height,
        'intent': intent.id,
        'preset': preset.toJson(),
        'previewFrameIndex': previewFrameIndex,
        'segmentPresetIds': segmentPresetIds,
        'width': width,
      };

  /// Canonical pretty-printed JSON string.
  String toCanonicalJson() => canonicalJson(toJson());

  /// Restores a request from JSON.
  factory MotionFinisherBakeRequest.fromJson(
    Object? json, [
    String name = 'request',
  ]) {
    final object = requireObject(json, name);
    final segments = requireList(
      requireField(object, 'segmentPresetIds'),
      '$name.segmentPresetIds',
    );
    return MotionFinisherBakeRequest(
      preset: MotionFinisherBakePreset.fromJson(
        requireField(object, 'preset'),
        '$name.preset',
      ),
      width: requireInt(requireField(object, 'width'), '$name.width'),
      height: requireInt(requireField(object, 'height'), '$name.height'),
      durationSeconds: requireFinite(
        requireField(object, 'durationSeconds'),
        '$name.durationSeconds',
      ),
      frameRate: requireFinite(
        requireField(object, 'frameRate'),
        '$name.frameRate',
      ),
      segmentPresetIds: [
        for (var i = 0; i < segments.length; i++)
          requireNonEmptyString(segments[i], '$name.segmentPresetIds[$i]'),
      ],
      intent: MotionFinisherBakeOutputIntent.fromId(
        requireNonEmptyString(requireField(object, 'intent'), '$name.intent'),
      ),
      generatePreviewFrame: requireBool(
        requireField(object, 'generatePreviewFrame'),
        '$name.generatePreviewFrame',
      ),
      previewFrameIndex: requireInt(
        requireField(object, 'previewFrameIndex'),
        '$name.previewFrameIndex',
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is MotionFinisherBakeRequest &&
      other.preset == preset &&
      other.width == width &&
      other.height == height &&
      other.durationSeconds == durationSeconds &&
      other.frameRate == frameRate &&
      _stringListEquals(other.segmentPresetIds, segmentPresetIds) &&
      other.intent == intent &&
      other.generatePreviewFrame == generatePreviewFrame &&
      other.previewFrameIndex == previewFrameIndex;

  @override
  int get hashCode => Object.hash(
        preset,
        width,
        height,
        durationSeconds,
        frameRate,
        Object.hashAll(segmentPresetIds),
        intent,
        generatePreviewFrame,
        previewFrameIndex,
      );
}

int _requireEvenDimension(int value, String name) {
  if (value < motionFinisherBakeMinDimension ||
      value > motionFinisherBakeMaxDimension ||
      value.isOdd) {
    throw MotionFinisherBakeException(
      MotionFinisherBakeErrorCode.invalidField,
      '$name must be an even integer in '
      '[$motionFinisherBakeMinDimension, $motionFinisherBakeMaxDimension], '
      'got $value',
    );
  }
  return value;
}

bool _stringListEquals(List<String> a, List<String> b) {
  if (identical(a, b)) {
    return true;
  }
  if (a.length != b.length) {
    return false;
  }
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) {
      return false;
    }
  }
  return true;
}
