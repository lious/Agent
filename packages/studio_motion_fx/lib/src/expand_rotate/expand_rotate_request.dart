/// Planning request: frame size, rate, duration and expand-rotate angle.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'expand_rotate_enums.dart';
import 'expand_rotate_exceptions.dart';
import 'expand_rotate_json.dart';
import 'expand_rotate_preset.dart';

/// Maximum accepted source frame width or height (8K inclusive).
const int expandRotateMaxDimension = 7680;

/// Minimum accepted even source frame width or height.
const int expandRotateMinDimension = 2;

/// Inclusive maximum for a planned even output dimension.
///
/// A 7680×7680 source at 45° expands to 10862 on each side; 16384
/// leaves headroom without leaving the 53-bit safe-integer range.
const int expandRotateMaxOutputDimension = 16384;

/// Minimum accepted frame rate, in frames per second.
const double expandRotateMinFrameRate = 0.1;

/// Maximum accepted frame rate, in frames per second.
const double expandRotateMaxFrameRate = 240.0;

/// Inclusive lower bound for a source duration, in seconds.
const double expandRotateMinDurationSeconds = 0.001;

/// Inclusive upper bound for a source or output duration, in seconds
/// (24 hours).
const double expandRotateMaxDurationSeconds = 86400.0;

/// Maximum accepted preview frame index.
const int expandRotateMaxPreviewFrameIndex = 1000000;

/// Immutable planner input. Web-safe: no `dart:io`.
///
/// Optional [angleDegrees], [fillColor] and [bilinear] override the
/// preset defaults when non-null. The request itself only rejects
/// non-finite angle values so a 90° (or larger) angle can be reported
/// with `right_angle_use_orientation_or_flip` on the plan rather than
/// thrown. Angles are not clamped into `(-90, 90)`.
final class ExpandRotateRequest {
  /// Creates a request after applying geometry and override guard-rails.
  factory ExpandRotateRequest({
    required ExpandRotatePreset preset,
    required int width,
    required int height,
    double durationSeconds = 2.0,
    double frameRate = 30.0,
    double? angleDegrees,
    String? fillColor,
    bool? bilinear,
    ExpandRotateOutputIntent intent = ExpandRotateOutputIntent.export,
    bool generatePreviewFrame = false,
    int previewFrameIndex = 0,
  }) {
    return ExpandRotateRequest._(
      preset: preset,
      width: _requireEvenDimension(width, 'width'),
      height: _requireEvenDimension(height, 'height'),
      durationSeconds: requireRange(
        durationSeconds,
        'durationSeconds',
        expandRotateMinDurationSeconds,
        expandRotateMaxDurationSeconds,
      ),
      frameRate: requireRange(
        frameRate,
        'frameRate',
        expandRotateMinFrameRate,
        expandRotateMaxFrameRate,
      ),
      angleDegrees: angleDegrees == null
          ? null
          : canonicalDouble(angleDegrees, 'angleDegrees'),
      fillColor: fillColor == null
          ? null
          : requireExpandRotateFillColor(fillColor, 'fillColor'),
      bilinear: bilinear,
      intent: intent,
      generatePreviewFrame: generatePreviewFrame,
      previewFrameIndex: requireIntRange(
        previewFrameIndex,
        'previewFrameIndex',
        0,
        expandRotateMaxPreviewFrameIndex,
      ),
    );
  }

  const ExpandRotateRequest._({
    required this.preset,
    required this.width,
    required this.height,
    required this.durationSeconds,
    required this.frameRate,
    required this.angleDegrees,
    required this.fillColor,
    required this.bilinear,
    required this.intent,
    required this.generatePreviewFrame,
    required this.previewFrameIndex,
  });

  /// Selected built-in or custom preset.
  final ExpandRotatePreset preset;

  /// Source width in pixels (even). Output width is the even bounding box.
  final int width;

  /// Source height in pixels (even). Output height is the even bounding box.
  final int height;

  /// Source duration in seconds (unchanged by rotate).
  final double durationSeconds;

  /// Source frame rate in frames per second.
  final double frameRate;

  /// Optional angle override in degrees. When null the preset is used.
  final double? angleDegrees;

  /// Optional fill-color override. When null the preset is used.
  final String? fillColor;

  /// Optional bilinear override. When null the preset is used.
  final bool? bilinear;

  /// Whether [ExpandRotatePlan.filterGraph] is export or preview.
  final ExpandRotateOutputIntent intent;

  /// When true and [intent] is preview, emit a single `select` frame.
  final bool generatePreviewFrame;

  /// Zero-based frame index for [generatePreviewFrame].
  final int previewFrameIndex;

  /// `widthxheight` token for logs and Markdown.
  String get sizeToken => '${width}x$height';

  /// Effective angle in degrees before planner accept / reject.
  double get requestedAngleDegrees => angleDegrees ?? preset.angleDegrees;

  /// Effective fill color before planning.
  String get requestedFillColor => fillColor ?? preset.fillColor;

  /// Effective bilinear flag before planning.
  bool get requestedBilinear => bilinear ?? preset.bilinear;

  /// Canonical JSON object with lexicographic keys.
  Map<String, dynamic> toJson() => {
    'angleDegrees': angleDegrees,
    'bilinear': bilinear,
    'durationSeconds': durationSeconds,
    'fillColor': fillColor,
    'frameRate': frameRate,
    'generatePreviewFrame': generatePreviewFrame,
    'height': height,
    'intent': intent.id,
    'preset': preset.toJson(),
    'previewFrameIndex': previewFrameIndex,
    'width': width,
  };

  /// Canonical pretty-printed JSON string.
  String toCanonicalJson() => canonicalJson(toJson());

  /// Restores a request from JSON.
  factory ExpandRotateRequest.fromJson(
    Object? json, [
    String name = 'request',
  ]) {
    final object = requireObject(json, name);
    final angleJson = object['angleDegrees'];
    final colorJson = object['fillColor'];
    final bilinearJson = object['bilinear'];
    return ExpandRotateRequest(
      preset: ExpandRotatePreset.fromJson(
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
      angleDegrees: angleJson == null
          ? null
          : requireFinite(angleJson, '$name.angleDegrees'),
      fillColor: colorJson == null
          ? null
          : requireNonEmptyString(colorJson, '$name.fillColor'),
      bilinear: bilinearJson == null
          ? null
          : requireBool(bilinearJson, '$name.bilinear'),
      intent: ExpandRotateOutputIntent.fromId(
        requireNonEmptyString(requireField(object, 'intent'), '$name.intent'),
        '$name.intent',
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
      other is ExpandRotateRequest &&
      other.preset == preset &&
      other.width == width &&
      other.height == height &&
      other.durationSeconds == durationSeconds &&
      other.frameRate == frameRate &&
      other.angleDegrees == angleDegrees &&
      other.fillColor == fillColor &&
      other.bilinear == bilinear &&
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
    angleDegrees,
    fillColor,
    bilinear,
    intent,
    generatePreviewFrame,
    previewFrameIndex,
  );
}

/// Rejects a non-even dimension outside `[2, 7680]`.
int _requireEvenDimension(int value, String name) {
  requireIntRange(
    value,
    name,
    expandRotateMinDimension,
    expandRotateMaxDimension,
  );
  if (value.isOdd) {
    throw ExpandRotateException(
      ExpandRotateErrorCode.invalidField,
      '$name must be even, got $value',
    );
  }
  return value;
}
