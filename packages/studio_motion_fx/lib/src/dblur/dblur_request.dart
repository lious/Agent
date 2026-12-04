/// Planning request: frame size, rate, duration and declared dblur.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'dblur_enums.dart';
import 'dblur_exceptions.dart';
import 'dblur_json.dart';
import 'dblur_preset.dart';

/// Maximum accepted frame width or height (8K inclusive).
const int dblurMaxDimension = 7680;

/// Minimum accepted even frame width or height.
const int dblurMinDimension = 2;

/// Minimum accepted source frame rate, in frames per second.
const double dblurMinFrameRate = 0.1;

/// Maximum accepted source frame rate, in frames per second.
const double dblurMaxFrameRate = 240.0;

/// Inclusive lower bound for a source duration, in seconds.
const double dblurMinDurationSeconds = 0.001;

/// Inclusive upper bound for a source duration, in seconds (24 hours).
const double dblurMaxDurationSeconds = 86400.0;

/// Maximum accepted preview frame index.
const int dblurMaxPreviewFrameIndex = 1000000;

/// Immutable planner input. Web-safe: no `dart:io`.
///
/// [angle] and [radius] are optional request-level overrides of the
/// preset. The planner never invents automatic angle or radius
/// detection. Out-of-range overrides are preserved so the planner
/// can return `invalidDblurSpec` and an empty graph instead of
/// clamping. Non-finite numbers throw [ArgumentError].
final class DblurRequest {
  /// Creates a request after applying geometry and declaration guard-rails.
  factory DblurRequest({
    required DblurPreset preset,
    required int width,
    required int height,
    double durationSeconds = 2.0,
    double frameRate = 24.0,
    double? angle,
    double? radius,
    DblurOutputIntent intent = DblurOutputIntent.export,
    bool generatePreviewFrame = false,
    int previewFrameIndex = 0,
  }) {
    return DblurRequest._(
      preset: preset,
      width: _requireEvenDimension(width, 'width'),
      height: _requireEvenDimension(height, 'height'),
      durationSeconds: requireRange(
        durationSeconds,
        'durationSeconds',
        dblurMinDurationSeconds,
        dblurMaxDurationSeconds,
      ),
      frameRate: requireRange(
        frameRate,
        'frameRate',
        dblurMinFrameRate,
        dblurMaxFrameRate,
      ),
      angle: angle == null ? null : canonicalDouble(angle, 'angle'),
      radius: radius == null ? null : canonicalDouble(radius, 'radius'),
      intent: intent,
      generatePreviewFrame: generatePreviewFrame,
      previewFrameIndex: requireIntRange(
        previewFrameIndex,
        'previewFrameIndex',
        0,
        dblurMaxPreviewFrameIndex,
      ),
    );
  }

  const DblurRequest._({
    required this.preset,
    required this.width,
    required this.height,
    required this.durationSeconds,
    required this.frameRate,
    required this.angle,
    required this.radius,
    required this.intent,
    required this.generatePreviewFrame,
    required this.previewFrameIndex,
  });

  /// Selected built-in or custom preset.
  final DblurPreset preset;

  /// Source / output width in pixels (even).
  final int width;

  /// Source / output height in pixels (even).
  final int height;

  /// Source duration in seconds (preserved by the plan).
  final double durationSeconds;

  /// Source frame rate in frames per second.
  final double frameRate;

  /// Optional request-level `angle` override. Null means use the preset.
  final double? angle;

  /// Optional request-level `radius` override. Null means use the preset.
  final double? radius;

  /// Whether [DblurPlan.filterGraph] is export or preview.
  final DblurOutputIntent intent;

  /// When true and [intent] is preview, emit a single `select` frame.
  final bool generatePreviewFrame;

  /// Zero-based frame index for [generatePreviewFrame].
  final int previewFrameIndex;

  /// `widthxheight` token for logs and Markdown.
  String get sizeToken => '${width}x$height';

  /// Effective `angle` after applying the request override.
  double get effectiveAngle => angle ?? preset.angle;

  /// Effective `radius` after applying the request override.
  double get effectiveRadius => radius ?? preset.radius;

  /// Locked `planes` written on applied graphs (always 15).
  int get effectivePlanes => dblurLockedPlanes;

  /// Whether the effective radius is zero (missing / identity).
  bool get hasZeroRadius => effectiveRadius == 0.0;

  /// Whether the effective angle sits inside [0, 360].
  bool get hasInRangeAngle =>
      effectiveAngle >= dblurAngleMin && effectiveAngle <= dblurAngleMax;

  /// Whether the effective radius sits inside [0, 8192].
  bool get hasInRangeRadius =>
      effectiveRadius >= dblurRadiusMin && effectiveRadius <= dblurRadiusMax;

  /// Whether both effective angle and radius sit inside their intervals.
  bool get hasInRangeDeclaration => hasInRangeAngle && hasInRangeRadius;

  /// Whether the request overrides any preset declaration.
  bool get hasDeclarationOverride => angle != null || radius != null;

  /// Canonical JSON object with lexicographic keys.
  Map<String, dynamic> toJson() => {
    'angle': angle,
    'durationSeconds': durationSeconds,
    'frameRate': frameRate,
    'generatePreviewFrame': generatePreviewFrame,
    'height': height,
    'intent': intent.id,
    'preset': preset.toJson(),
    'previewFrameIndex': previewFrameIndex,
    'radius': radius,
    'width': width,
  };

  /// Canonical pretty-printed JSON string.
  String toCanonicalJson() => canonicalJson(toJson());

  /// Restores a request from JSON.
  ///
  /// Out-of-range `angle` / `radius` are preserved rather than
  /// thrown, so the planner can emit `invalidDblurSpec` and an empty
  /// graph instead of clamping.
  factory DblurRequest.fromJson(Object? json, [String name = 'request']) {
    final object = requireObject(json, name);
    return DblurRequest(
      preset: DblurPreset.fromJson(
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
      angle: object['angle'] == null
          ? null
          : requireFinite(object['angle'], '$name.angle'),
      radius: object['radius'] == null
          ? null
          : requireFinite(object['radius'], '$name.radius'),
      intent: DblurOutputIntent.fromId(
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
      other is DblurRequest &&
      other.preset == preset &&
      other.width == width &&
      other.height == height &&
      other.durationSeconds == durationSeconds &&
      other.frameRate == frameRate &&
      other.angle == angle &&
      other.radius == radius &&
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
    angle,
    radius,
    intent,
    generatePreviewFrame,
    previewFrameIndex,
  );
}

int _requireEvenDimension(int value, String name) {
  requireIntRange(value, name, dblurMinDimension, dblurMaxDimension);
  if (value.isOdd) {
    throw DblurException(
      DblurErrorCode.invalidField,
      '$name must be even, got $value',
    );
  }
  return value;
}
