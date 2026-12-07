/// Planning request: frame size, rate, duration and declared smartblur.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'smartblur_enums.dart';
import 'smartblur_exceptions.dart';
import 'smartblur_json.dart';
import 'smartblur_preset.dart';

/// Maximum accepted frame width or height (8K inclusive).
const int smartblurMaxDimension = 7680;

/// Minimum accepted even frame width or height.
const int smartblurMinDimension = 2;

/// Minimum accepted source frame rate, in frames per second.
const double smartblurMinFrameRate = 0.1;

/// Maximum accepted source frame rate, in frames per second.
const double smartblurMaxFrameRate = 240.0;

/// Inclusive lower bound for a source duration, in seconds.
const double smartblurMinDurationSeconds = 0.001;

/// Inclusive upper bound for a source duration, in seconds (24 hours).
const double smartblurMaxDurationSeconds = 86400.0;

/// Maximum accepted preview frame index.
const int smartblurMaxPreviewFrameIndex = 1000000;

/// Immutable planner input. Web-safe: no `dart:io`.
///
/// Optional request-level overrides of the preset are preserved even
/// when out of range so the planner can return `invalidSmartblurSpec`
/// and an empty graph instead of clamping. Non-finite numbers throw
/// [ArgumentError]. A missing strength, or `ls=0`, is treated as
/// insufficient by the planner.
final class SmartblurRequest {
  /// Creates a request after applying geometry and declaration guard-rails.
  factory SmartblurRequest({
    required SmartblurPreset preset,
    required int width,
    required int height,
    double durationSeconds = 2.0,
    double frameRate = 24.0,
    double? lumaRadius,
    double? lumaStrength,
    int? lumaThreshold,
    double? chromaRadius,
    double? chromaStrength,
    int? chromaThreshold,
    SmartblurOutputIntent intent = SmartblurOutputIntent.export,
    bool generatePreviewFrame = false,
    int previewFrameIndex = 0,
  }) {
    return SmartblurRequest._(
      preset: preset,
      width: _requireEvenDimension(width, 'width'),
      height: _requireEvenDimension(height, 'height'),
      durationSeconds: requireRange(
        durationSeconds,
        'durationSeconds',
        smartblurMinDurationSeconds,
        smartblurMaxDurationSeconds,
      ),
      frameRate: requireRange(
        frameRate,
        'frameRate',
        smartblurMinFrameRate,
        smartblurMaxFrameRate,
      ),
      lumaRadius:
          lumaRadius == null ? null : canonicalDouble(lumaRadius, 'lumaRadius'),
      lumaStrength: lumaStrength == null
          ? null
          : canonicalDouble(lumaStrength, 'lumaStrength'),
      lumaThreshold: lumaThreshold,
      chromaRadius: chromaRadius == null
          ? null
          : canonicalDouble(chromaRadius, 'chromaRadius'),
      chromaStrength: chromaStrength == null
          ? null
          : canonicalDouble(chromaStrength, 'chromaStrength'),
      chromaThreshold: chromaThreshold,
      intent: intent,
      generatePreviewFrame: generatePreviewFrame,
      previewFrameIndex: requireIntRange(
        previewFrameIndex,
        'previewFrameIndex',
        0,
        smartblurMaxPreviewFrameIndex,
      ),
    );
  }

  const SmartblurRequest._({
    required this.preset,
    required this.width,
    required this.height,
    required this.durationSeconds,
    required this.frameRate,
    required this.lumaRadius,
    required this.lumaStrength,
    required this.lumaThreshold,
    required this.chromaRadius,
    required this.chromaStrength,
    required this.chromaThreshold,
    required this.intent,
    required this.generatePreviewFrame,
    required this.previewFrameIndex,
  });

  /// Selected built-in or custom preset.
  final SmartblurPreset preset;

  /// Source / output width in pixels (even).
  final int width;

  /// Source / output height in pixels (even).
  final int height;

  /// Source duration in seconds (preserved by the plan).
  final double durationSeconds;

  /// Source frame rate in frames per second.
  final double frameRate;

  /// Optional request-level `lr` override. Null means use the preset.
  final double? lumaRadius;

  /// Optional request-level `ls` override. Null means use the preset.
  final double? lumaStrength;

  /// Optional request-level `lt` override. Null means use the preset.
  final int? lumaThreshold;

  /// Optional request-level `cr` override. Null means use the preset.
  final double? chromaRadius;

  /// Optional request-level `cs` override. Null means use the preset.
  final double? chromaStrength;

  /// Optional request-level `ct` override. Null means use the preset.
  final int? chromaThreshold;

  /// Whether [SmartblurPlan.filterGraph] is export or preview.
  final SmartblurOutputIntent intent;

  /// When true and [intent] is preview, emit a single `select` frame.
  final bool generatePreviewFrame;

  /// Zero-based frame index for [generatePreviewFrame].
  final int previewFrameIndex;

  /// `widthxheight` token for logs and Markdown.
  String get sizeToken => '${width}x$height';

  /// Effective `lr` after applying the request override.
  double get effectiveLumaRadius => lumaRadius ?? preset.lumaRadius;

  /// Effective `ls` after applying the request override.
  double get effectiveLumaStrength => lumaStrength ?? preset.lumaStrength;

  /// Effective `lt` after applying the request override.
  int get effectiveLumaThreshold => lumaThreshold ?? preset.lumaThreshold;

  /// Effective `cr` after applying the request override.
  double get effectiveChromaRadius => chromaRadius ?? preset.chromaRadius;

  /// Effective `cs` after applying the request override.
  double get effectiveChromaStrength =>
      chromaStrength ?? preset.chromaStrength;

  /// Effective `ct` after applying the request override.
  int get effectiveChromaThreshold =>
      chromaThreshold ?? preset.chromaThreshold;

  /// Whether the effective luma strength is zero (missing / identity).
  bool get hasZeroLumaStrength => effectiveLumaStrength == 0.0;

  /// Whether the effective luma radius sits inside [0.1, 5].
  bool get hasInRangeLumaRadius =>
      effectiveLumaRadius >= smartblurLumaRadiusMin &&
      effectiveLumaRadius <= smartblurLumaRadiusMax;

  /// Whether the effective luma strength sits inside [-1, 1].
  bool get hasInRangeLumaStrength =>
      effectiveLumaStrength >= smartblurLumaStrengthMin &&
      effectiveLumaStrength <= smartblurLumaStrengthMax;

  /// Whether the effective luma threshold sits inside [-30, 30].
  bool get hasInRangeLumaThreshold =>
      effectiveLumaThreshold >= smartblurLumaThresholdMin &&
      effectiveLumaThreshold <= smartblurLumaThresholdMax;

  /// Whether the effective chroma radius sits inside [-0.9, 5].
  bool get hasInRangeChromaRadius =>
      effectiveChromaRadius >= smartblurChromaRadiusMin &&
      effectiveChromaRadius <= smartblurChromaRadiusMax;

  /// Whether the effective chroma strength sits inside [-2, 1].
  bool get hasInRangeChromaStrength =>
      effectiveChromaStrength >= smartblurChromaStrengthMin &&
      effectiveChromaStrength <= smartblurChromaStrengthMax;

  /// Whether the effective chroma threshold sits inside [-31, 30].
  bool get hasInRangeChromaThreshold =>
      effectiveChromaThreshold >= smartblurChromaThresholdMin &&
      effectiveChromaThreshold <= smartblurChromaThresholdMax;

  /// Whether every effective option sits inside its closed interval.
  bool get hasInRangeDeclaration =>
      hasInRangeLumaRadius &&
      hasInRangeLumaStrength &&
      hasInRangeLumaThreshold &&
      hasInRangeChromaRadius &&
      hasInRangeChromaStrength &&
      hasInRangeChromaThreshold;

  /// Whether the request overrides any preset declaration.
  bool get hasDeclarationOverride =>
      lumaRadius != null ||
      lumaStrength != null ||
      lumaThreshold != null ||
      chromaRadius != null ||
      chromaStrength != null ||
      chromaThreshold != null;

  /// Canonical JSON object with lexicographic keys.
  Map<String, dynamic> toJson() => {
        'chromaRadius': chromaRadius,
        'chromaStrength': chromaStrength,
        'chromaThreshold': chromaThreshold,
        'durationSeconds': durationSeconds,
        'frameRate': frameRate,
        'generatePreviewFrame': generatePreviewFrame,
        'height': height,
        'intent': intent.id,
        'lumaRadius': lumaRadius,
        'lumaStrength': lumaStrength,
        'lumaThreshold': lumaThreshold,
        'preset': preset.toJson(),
        'previewFrameIndex': previewFrameIndex,
        'width': width,
      };

  /// Canonical pretty-printed JSON string.
  String toCanonicalJson() => canonicalJson(toJson());

  /// Restores a request from JSON.
  ///
  /// Out-of-range declaration fields are preserved rather than
  /// thrown, so the planner can emit `invalidSmartblurSpec` and an
  /// empty graph instead of clamping.
  factory SmartblurRequest.fromJson(Object? json, [String name = 'request']) {
    final object = requireObject(json, name);
    return SmartblurRequest(
      preset: SmartblurPreset.fromJson(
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
      lumaRadius: object['lumaRadius'] == null
          ? null
          : requireFinite(object['lumaRadius'], '$name.lumaRadius'),
      lumaStrength: object['lumaStrength'] == null
          ? null
          : requireFinite(object['lumaStrength'], '$name.lumaStrength'),
      lumaThreshold: object['lumaThreshold'] == null
          ? null
          : requireInt(object['lumaThreshold'], '$name.lumaThreshold'),
      chromaRadius: object['chromaRadius'] == null
          ? null
          : requireFinite(object['chromaRadius'], '$name.chromaRadius'),
      chromaStrength: object['chromaStrength'] == null
          ? null
          : requireFinite(object['chromaStrength'], '$name.chromaStrength'),
      chromaThreshold: object['chromaThreshold'] == null
          ? null
          : requireInt(object['chromaThreshold'], '$name.chromaThreshold'),
      intent: SmartblurOutputIntent.fromId(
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
      other is SmartblurRequest &&
      other.preset == preset &&
      other.width == width &&
      other.height == height &&
      other.durationSeconds == durationSeconds &&
      other.frameRate == frameRate &&
      other.lumaRadius == lumaRadius &&
      other.lumaStrength == lumaStrength &&
      other.lumaThreshold == lumaThreshold &&
      other.chromaRadius == chromaRadius &&
      other.chromaStrength == chromaStrength &&
      other.chromaThreshold == chromaThreshold &&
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
        lumaRadius,
        lumaStrength,
        lumaThreshold,
        chromaRadius,
        chromaStrength,
        chromaThreshold,
        intent,
        generatePreviewFrame,
        previewFrameIndex,
      );
}

int _requireEvenDimension(int value, String name) {
  requireIntRange(value, name, smartblurMinDimension, smartblurMaxDimension);
  if (value.isOdd) {
    throw SmartblurException(
      SmartblurErrorCode.invalidField,
      '$name must be even, got $value',
    );
  }
  return value;
}
