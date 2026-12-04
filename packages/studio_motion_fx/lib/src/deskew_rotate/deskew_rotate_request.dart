/// Planning request: frame size, rate, duration and deskew angle.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'deskew_rotate_enums.dart';
import 'deskew_rotate_exceptions.dart';
import 'deskew_rotate_json.dart';
import 'deskew_rotate_preset.dart';

/// Maximum accepted frame width or height (8K inclusive).
const int deskewRotateMaxDimension = 7680;

/// Minimum accepted even frame width or height.
const int deskewRotateMinDimension = 2;

/// Minimum accepted frame rate, in frames per second.
const double deskewRotateMinFrameRate = 0.1;

/// Maximum accepted frame rate, in frames per second.
const double deskewRotateMaxFrameRate = 240.0;

/// Inclusive lower bound for a source duration, in seconds.
const double deskewRotateMinDurationSeconds = 0.001;

/// Inclusive upper bound for a source or output duration, in seconds
/// (24 hours).
const double deskewRotateMaxDurationSeconds = 86400.0;

/// Maximum accepted preview frame index.
const int deskewRotateMaxPreviewFrameIndex = 1000000;

/// Immutable planner input. Web-safe: no `dart:io`.
///
/// Optional [angleDegrees], [fillColor] and [bilinear] override the
/// preset defaults when non-null. The planner clamps the effective
/// angle into the inclusive `[-15, 15]` degree window; the request
/// itself only rejects non-finite values so a too-large angle can
/// be reported with an `angle_clamped` warning rather than thrown.
final class DeskewRotateRequest {
  /// Creates a request after applying geometry and override guard-rails.
  factory DeskewRotateRequest({
    required DeskewRotatePreset preset,
    required int width,
    required int height,
    double durationSeconds = 2.0,
    double frameRate = 30.0,
    double? angleDegrees,
    String? fillColor,
    bool? bilinear,
    DeskewRotateOutputIntent intent = DeskewRotateOutputIntent.export,
    bool generatePreviewFrame = false,
    int previewFrameIndex = 0,
  }) {
    return DeskewRotateRequest._(
      preset: preset,
      width: _requireEvenDimension(width, 'width'),
      height: _requireEvenDimension(height, 'height'),
      durationSeconds: requireRange(
        durationSeconds,
        'durationSeconds',
        deskewRotateMinDurationSeconds,
        deskewRotateMaxDurationSeconds,
      ),
      frameRate: requireRange(
        frameRate,
        'frameRate',
        deskewRotateMinFrameRate,
        deskewRotateMaxFrameRate,
      ),
      angleDegrees: angleDegrees == null
          ? null
          : canonicalDouble(angleDegrees, 'angleDegrees'),
      fillColor: fillColor == null
          ? null
          : requireFillColor(fillColor, 'fillColor'),
      bilinear: bilinear,
      intent: intent,
      generatePreviewFrame: generatePreviewFrame,
      previewFrameIndex: requireIntRange(
        previewFrameIndex,
        'previewFrameIndex',
        0,
        deskewRotateMaxPreviewFrameIndex,
      ),
    );
  }

  const DeskewRotateRequest._({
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
  final DeskewRotatePreset preset;

  /// Source / output width in pixels (even). Kept unchanged by `ow=iw`.
  final int width;

  /// Source / output height in pixels (even). Kept unchanged by `oh=ih`.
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

  /// Whether [DeskewRotatePlan.filterGraph] is export or preview.
  final DeskewRotateOutputIntent intent;

  /// When true and [intent] is preview, emit a single `select` frame.
  final bool generatePreviewFrame;

  /// Zero-based frame index for [generatePreviewFrame].
  final int previewFrameIndex;

  /// `widthxheight` token for logs and Markdown.
  String get sizeToken => '${width}x$height';

  /// Effective angle in degrees before planner clamping.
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
  factory DeskewRotateRequest.fromJson(
    Object? json, [
    String name = 'request',
  ]) {
    final object = requireObject(json, name);
    final angleJson = object['angleDegrees'];
    final colorJson = object['fillColor'];
    final bilinearJson = object['bilinear'];
    return DeskewRotateRequest(
      preset: DeskewRotatePreset.fromJson(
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
      intent: DeskewRotateOutputIntent.fromId(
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
      other is DeskewRotateRequest &&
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
    deskewRotateMinDimension,
    deskewRotateMaxDimension,
  );
  if (value.isOdd) {
    throw DeskewRotateException(
      DeskewRotateErrorCode.invalidField,
      '$name must be even, got $value',
    );
  }
  return value;
}
