/// Planning request: frame size, rate, duration and declared shear.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'shear_enums.dart';
import 'shear_exceptions.dart';
import 'shear_json.dart';
import 'shear_preset.dart';

/// Maximum accepted frame width or height (8K inclusive).
const int shearMaxDimension = 7680;

/// Minimum accepted even frame width or height.
const int shearMinDimension = 2;

/// Minimum accepted source frame rate, in frames per second.
const double shearMinFrameRate = 0.1;

/// Maximum accepted source frame rate, in frames per second.
const double shearMaxFrameRate = 240.0;

/// Inclusive lower bound for a source duration, in seconds.
const double shearMinDurationSeconds = 0.001;

/// Inclusive upper bound for a source duration, in seconds (24 hours).
const double shearMaxDurationSeconds = 86400.0;

/// Maximum accepted preview frame index.
const int shearMaxPreviewFrameIndex = 1000000;

/// Immutable planner input. Web-safe: no `dart:io`.
///
/// [shx], [shy], [fillColor] and [interpolation] are optional
/// request-level overrides of the preset. The planner never invents
/// automatic skew detection and never reads a stabilization
/// rolling-shutter field. Out-of-range or illegal overrides are
/// preserved so the planner can return `invalidShearSpec` and an
/// empty graph instead of clamping. Non-finite numbers throw
/// [ArgumentError].
final class ShearRequest {
  /// Creates a request after applying geometry and declaration guard-rails.
  factory ShearRequest({
    required ShearPreset preset,
    required int width,
    required int height,
    double durationSeconds = 2.0,
    double frameRate = 24.0,
    double? shx,
    double? shy,
    String? fillColor,
    String? interpolation,
    ShearOutputIntent intent = ShearOutputIntent.export,
    bool generatePreviewFrame = false,
    int previewFrameIndex = 0,
  }) {
    return ShearRequest._(
      preset: preset,
      width: _requireEvenDimension(width, 'width'),
      height: _requireEvenDimension(height, 'height'),
      durationSeconds: requireRange(
        durationSeconds,
        'durationSeconds',
        shearMinDurationSeconds,
        shearMaxDurationSeconds,
      ),
      frameRate: requireRange(
        frameRate,
        'frameRate',
        shearMinFrameRate,
        shearMaxFrameRate,
      ),
      shx: shx == null ? null : canonicalDouble(shx, 'shx'),
      shy: shy == null ? null : canonicalDouble(shy, 'shy'),
      fillColor: fillColor,
      interpolation: interpolation,
      intent: intent,
      generatePreviewFrame: generatePreviewFrame,
      previewFrameIndex: requireIntRange(
        previewFrameIndex,
        'previewFrameIndex',
        0,
        shearMaxPreviewFrameIndex,
      ),
    );
  }

  const ShearRequest._({
    required this.preset,
    required this.width,
    required this.height,
    required this.durationSeconds,
    required this.frameRate,
    required this.shx,
    required this.shy,
    required this.fillColor,
    required this.interpolation,
    required this.intent,
    required this.generatePreviewFrame,
    required this.previewFrameIndex,
  });

  /// Selected built-in or custom preset.
  final ShearPreset preset;

  /// Source / output width in pixels (even).
  final int width;

  /// Source / output height in pixels (even).
  final int height;

  /// Source duration in seconds (preserved by the plan).
  final double durationSeconds;

  /// Source frame rate in frames per second.
  final double frameRate;

  /// Optional request-level `shx` override. Null means use the preset.
  final double? shx;

  /// Optional request-level `shy` override. Null means use the preset.
  final double? shy;

  /// Optional request-level `fillcolor` override. Null means use the preset.
  final String? fillColor;

  /// Optional request-level `interp` override. Null means use the preset.
  final String? interpolation;

  /// Whether [ShearPlan.filterGraph] is export or preview.
  final ShearOutputIntent intent;

  /// When true and [intent] is preview, emit a single `select` frame.
  final bool generatePreviewFrame;

  /// Zero-based frame index for [generatePreviewFrame].
  final int previewFrameIndex;

  /// `widthxheight` token for logs and Markdown.
  String get sizeToken => '${width}x$height';

  /// Effective `shx` after applying the request override.
  double get effectiveShx => shx ?? preset.shx;

  /// Effective `shy` after applying the request override.
  double get effectiveShy => shy ?? preset.shy;

  /// Effective `fillcolor` after applying the request override.
  String get effectiveFillColor {
    final override = fillColor;
    if (override == null) {
      return preset.fillColor;
    }
    final trimmed = override.trim();
    return trimmed.isEmpty ? override : trimmed;
  }

  /// Effective raw `interp` token after applying the request override.
  String get effectiveInterpolationToken {
    final override = interpolation;
    if (override == null) {
      return preset.interpolationToken;
    }
    final trimmed = override.trim();
    return trimmed.isEmpty ? override : trimmed;
  }

  /// Parsed effective interpolation, or `null` when the token is illegal.
  ShearInterpolation? get effectiveInterpolation =>
      ShearInterpolation.tryFromId(effectiveInterpolationToken);

  /// Whether both effective factors are zero.
  bool get hasZeroFactors => effectiveShx == 0.0 && effectiveShy == 0.0;

  /// Whether both effective factors sit inside [-2, 2].
  bool get hasInRangeFactors =>
      effectiveShx >= shearFactorMin &&
      effectiveShx <= shearFactorMax &&
      effectiveShy >= shearFactorMin &&
      effectiveShy <= shearFactorMax;

  /// Whether the effective fill color is a legal FFmpeg token.
  bool get hasLegalFillColor => isLegalShearFillColor(effectiveFillColor);

  /// Whether the effective interpolation is `bilinear` or `nearest`.
  bool get hasLegalInterpolation => effectiveInterpolation != null;

  /// Whether the request overrides any preset declaration.
  bool get hasDeclarationOverride =>
      shx != null || shy != null || fillColor != null || interpolation != null;

  /// Canonical JSON object with lexicographic keys.
  Map<String, dynamic> toJson() => {
    'durationSeconds': durationSeconds,
    'fillColor': fillColor,
    'frameRate': frameRate,
    'generatePreviewFrame': generatePreviewFrame,
    'height': height,
    'intent': intent.id,
    'interpolation': interpolation,
    'preset': preset.toJson(),
    'previewFrameIndex': previewFrameIndex,
    'shx': shx,
    'shy': shy,
    'width': width,
  };

  /// Canonical pretty-printed JSON string.
  String toCanonicalJson() => canonicalJson(toJson());

  /// Restores a request from JSON.
  ///
  /// Illegal `interpolation` / `fillColor` tokens and out-of-range
  /// factors are preserved rather than thrown, so the planner can
  /// emit `invalidShearSpec` and an empty graph instead of clamping.
  factory ShearRequest.fromJson(Object? json, [String name = 'request']) {
    final object = requireObject(json, name);
    return ShearRequest(
      preset: ShearPreset.fromJson(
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
      shx: object['shx'] == null
          ? null
          : requireFinite(object['shx'], '$name.shx'),
      shy: object['shy'] == null
          ? null
          : requireFinite(object['shy'], '$name.shy'),
      fillColor: object['fillColor'] == null
          ? null
          : requireString(object['fillColor'], '$name.fillColor'),
      interpolation: object['interpolation'] == null
          ? null
          : requireString(object['interpolation'], '$name.interpolation'),
      intent: ShearOutputIntent.fromId(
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
      other is ShearRequest &&
      other.preset == preset &&
      other.width == width &&
      other.height == height &&
      other.durationSeconds == durationSeconds &&
      other.frameRate == frameRate &&
      other.shx == shx &&
      other.shy == shy &&
      other.fillColor == fillColor &&
      other.interpolation == interpolation &&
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
    shx,
    shy,
    fillColor,
    interpolation,
    intent,
    generatePreviewFrame,
    previewFrameIndex,
  );
}

int _requireEvenDimension(int value, String name) {
  requireIntRange(value, name, shearMinDimension, shearMaxDimension);
  if (value.isOdd) {
    throw ShearException(
      ShearErrorCode.invalidField,
      '$name must be even, got $value',
    );
  }
  return value;
}
