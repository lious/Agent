/// Planning request: source size, preset, target geometry and optional
/// caller-supplied reframe window.
/// Web-safe pure Dart: no dart IO imports.
library;

import '../platform_safe_zone.dart';
import 'social_fit_color.dart';
import 'social_fit_enums.dart';
import 'social_fit_exceptions.dart';
import 'social_fit_json.dart';
import 'social_fit_preset.dart';

/// Maximum accepted frame width or height (8K inclusive).
const int socialFitMaxDimension = 7680;

/// Minimum accepted even frame width or height.
const int socialFitMinDimension = 2;

/// Minimum accepted frame rate, in frames per second.
const double socialFitMinFrameRate = 0.1;

/// Maximum accepted frame rate, in frames per second.
const double socialFitMaxFrameRate = 240.0;

/// Inclusive lower bound for a source duration, in seconds.
const double socialFitMinDurationSeconds = 0.001;

/// Inclusive upper bound for a source duration, in seconds (24 hours).
const double socialFitMaxDurationSeconds = 86400.0;

/// Maximum accepted preview frame index.
const int socialFitMaxPreviewFrameIndex = 1000000;

/// Immutable planner input. Web-safe: no `dart:io`.
///
/// [reframeWindow] is an optional caller-supplied normalized rectangle
/// already produced by auto-reframe (or manually). When it is omitted
/// the planner uses a centered crop or a contain-and-pad; it never
/// invents a tracked subject window.
final class SocialFitRequest {
  /// Creates a request after applying geometry and override guard-rails.
  ///
  /// [width] and [height] must be even integers in `[2, 7680]` so the
  /// export graph can legally end in `yuv420p`. When omitted they
  /// default to the preset size, or to the aspect default when
  /// [targetAspect] overrides the preset aspect.
  ///
  /// [padColor], [blurLumaRadius] and [blurLumaPower] override the
  /// preset when non-null.
  factory SocialFitRequest({
    required SocialFitPreset preset,
    required int sourceWidth,
    required int sourceHeight,
    int? width,
    int? height,
    SocialFitAspect? targetAspect,
    double durationSeconds = 1.0,
    double frameRate = 30.0,
    NormalizedRect? reframeWindow,
    SocialFitRgb? padColor,
    int? blurLumaRadius,
    int? blurLumaPower,
    SocialFitOutputIntent intent = SocialFitOutputIntent.export,
    bool generatePreviewFrame = false,
    int previewFrameIndex = 0,
    PlatformSafeZoneId? safeZonePlatformId,
  }) {
    final aspect = targetAspect ?? preset.targetAspect;
    final resolved = _resolveOutputSize(
      aspect: aspect,
      preset: preset,
      width: width,
      height: height,
    );
    return SocialFitRequest._(
      preset: preset,
      sourceWidth: requireEvenDimension(sourceWidth, 'sourceWidth'),
      sourceHeight: requireEvenDimension(sourceHeight, 'sourceHeight'),
      width: resolved.$1,
      height: resolved.$2,
      targetAspect: aspect,
      durationSeconds: requireRange(
        durationSeconds,
        'durationSeconds',
        socialFitMinDurationSeconds,
        socialFitMaxDurationSeconds,
      ),
      frameRate: requireRange(
        frameRate,
        'frameRate',
        socialFitMinFrameRate,
        socialFitMaxFrameRate,
      ),
      reframeWindow: _canonicalReframeWindow(reframeWindow),
      padColor: padColor,
      blurLumaRadius: blurLumaRadius == null
          ? null
          : requireIntRange(
              blurLumaRadius,
              'blurLumaRadius',
              socialFitMinBlurRadius,
              socialFitMaxBlurRadius,
            ),
      blurLumaPower: blurLumaPower == null
          ? null
          : requireIntRange(
              blurLumaPower,
              'blurLumaPower',
              socialFitMinBlurPower,
              socialFitMaxBlurPower,
            ),
      intent: intent,
      generatePreviewFrame: generatePreviewFrame,
      previewFrameIndex: requireIntRange(
        previewFrameIndex,
        'previewFrameIndex',
        0,
        socialFitMaxPreviewFrameIndex,
      ),
      safeZonePlatformId: safeZonePlatformId,
    );
  }

  const SocialFitRequest._({
    required this.preset,
    required this.sourceWidth,
    required this.sourceHeight,
    required this.width,
    required this.height,
    required this.targetAspect,
    required this.durationSeconds,
    required this.frameRate,
    required this.reframeWindow,
    required this.padColor,
    required this.blurLumaRadius,
    required this.blurLumaPower,
    required this.intent,
    required this.generatePreviewFrame,
    required this.previewFrameIndex,
    required this.safeZonePlatformId,
  });

  /// Fit pack applied to the source (or reframe window).
  final SocialFitPreset preset;

  /// Source width in pixels (even, 2–7680).
  final int sourceWidth;

  /// Source height in pixels (even, 2–7680).
  final int sourceHeight;

  /// Output width in pixels (even, 2–7680).
  final int width;

  /// Output height in pixels (even, 2–7680).
  final int height;

  /// Effective admitted target aspect.
  final SocialFitAspect targetAspect;

  /// Source duration in seconds. The compiled graph must not change it.
  final double durationSeconds;

  /// Nominal source / output frame rate (metadata; the graph does not
  /// resample with `fps`).
  final double frameRate;

  /// Optional caller-supplied normalized reframe window, or `null`.
  final NormalizedRect? reframeWindow;

  /// Optional pad-color override; `null` uses the preset.
  final SocialFitRgb? padColor;

  /// Optional `boxblur` radius override; `null` uses the preset.
  final int? blurLumaRadius;

  /// Optional `boxblur` power override; `null` uses the preset.
  final int? blurLumaPower;

  /// Whether [SocialFitPlan.filterGraph] is the preview or export graph.
  final SocialFitOutputIntent intent;

  /// When true, the preview graph keeps a single frame with `select`.
  final bool generatePreviewFrame;

  /// Zero-based frame index used by the preview `select` filter.
  final int previewFrameIndex;

  /// Optional platform whose conservative safe-zone rect is reported
  /// on the output frame. The planner does not burn safe-zone guides.
  final PlatformSafeZoneId? safeZonePlatformId;

  /// Effective pad color after applying the optional override.
  SocialFitRgb get effectivePadColor => padColor ?? preset.padColor;

  /// Effective blur radius after applying the optional override.
  int get effectiveBlurLumaRadius => blurLumaRadius ?? preset.blurLumaRadius;

  /// Effective blur power after applying the optional override.
  int get effectiveBlurLumaPower => blurLumaPower ?? preset.blurLumaPower;

  /// Whether a caller-supplied reframe window is present.
  bool get hasReframeWindow => reframeWindow != null;

  /// FFmpeg `s=WIDTHxHEIGHT` argument for the output.
  String get sizeToken => '${width}x$height';

  /// FFmpeg `s=WIDTHxHEIGHT` argument for the source.
  String get sourceSizeToken => '${sourceWidth}x$sourceHeight';

  /// Canonical JSON object with lexicographic keys.
  Map<String, dynamic> toJson() => {
    'blurLumaPower': blurLumaPower,
    'blurLumaRadius': blurLumaRadius,
    'durationSeconds': durationSeconds,
    'frameRate': frameRate,
    'generatePreviewFrame': generatePreviewFrame,
    'height': height,
    'intent': intent.id,
    'padColor': padColor?.toJson(),
    'preset': preset.toJson(),
    'previewFrameIndex': previewFrameIndex,
    'reframeWindow': _reframeWindowJson(reframeWindow),
    'safeZonePlatformId': safeZonePlatformId?.name,
    'sourceHeight': sourceHeight,
    'sourceWidth': sourceWidth,
    'targetAspect': targetAspect.id,
    'width': width,
  };

  /// Canonical pretty-printed JSON string.
  String toCanonicalJson() => canonicalJson(toJson());

  /// Restores a request from JSON.
  factory SocialFitRequest.fromJson(Object? json, [String name = 'request']) {
    final object = requireObject(json, name);
    return SocialFitRequest(
      preset: SocialFitPreset.fromJson(
        requireField(object, 'preset'),
        '$name.preset',
      ),
      sourceWidth: requireInt(
        requireField(object, 'sourceWidth'),
        '$name.sourceWidth',
      ),
      sourceHeight: requireInt(
        requireField(object, 'sourceHeight'),
        '$name.sourceHeight',
      ),
      width: requireInt(requireField(object, 'width'), '$name.width'),
      height: requireInt(requireField(object, 'height'), '$name.height'),
      targetAspect: SocialFitAspect.fromId(
        requireNonEmptyString(
          requireField(object, 'targetAspect'),
          '$name.targetAspect',
        ),
      ),
      durationSeconds: requireFinite(
        requireField(object, 'durationSeconds'),
        '$name.durationSeconds',
      ),
      frameRate: requireFinite(
        requireField(object, 'frameRate'),
        '$name.frameRate',
      ),
      reframeWindow: _reframeWindowFromJson(
        object['reframeWindow'],
        '$name.reframeWindow',
      ),
      padColor: object['padColor'] == null
          ? null
          : SocialFitRgb.fromJson(object['padColor'], '$name.padColor'),
      blurLumaRadius: object['blurLumaRadius'] == null
          ? null
          : requireInt(object['blurLumaRadius'], '$name.blurLumaRadius'),
      blurLumaPower: object['blurLumaPower'] == null
          ? null
          : requireInt(object['blurLumaPower'], '$name.blurLumaPower'),
      intent: SocialFitOutputIntent.fromId(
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
      safeZonePlatformId: _safeZoneIdFromJson(
        object['safeZonePlatformId'],
        '$name.safeZonePlatformId',
      ),
    );
  }

  static (int, int) _resolveOutputSize({
    required SocialFitAspect aspect,
    required SocialFitPreset preset,
    required int? width,
    required int? height,
  }) {
    if ((width == null) != (height == null)) {
      throw const SocialFitException(
        SocialFitErrorCode.invalidField,
        'width and height must both be provided or both omitted',
      );
    }
    final resolvedWidth =
        width ??
        (aspect == preset.targetAspect
            ? preset.defaultWidth
            : aspect.defaultWidth);
    final resolvedHeight =
        height ??
        (aspect == preset.targetAspect
            ? preset.defaultHeight
            : aspect.defaultHeight);
    requireEvenDimension(resolvedWidth, 'width');
    requireEvenDimension(resolvedHeight, 'height');
    if (!aspect.matchesSize(resolvedWidth, resolvedHeight)) {
      throw SocialFitException(
        SocialFitErrorCode.aspectMismatch,
        'output size ${resolvedWidth}x$resolvedHeight does not match '
        'aspect ${aspect.id}',
      );
    }
    return (resolvedWidth, resolvedHeight);
  }

  static NormalizedRect? _canonicalReframeWindow(NormalizedRect? window) {
    if (window == null) {
      return null;
    }
    return NormalizedRect(
      canonicalDouble(window.x, 'reframeWindow.x'),
      canonicalDouble(window.y, 'reframeWindow.y'),
      canonicalDouble(window.width, 'reframeWindow.width'),
      canonicalDouble(window.height, 'reframeWindow.height'),
    );
  }

  static Map<String, dynamic>? _reframeWindowJson(NormalizedRect? window) {
    if (window == null) {
      return null;
    }
    return {
      'height': canonicalDouble(window.height, 'reframeWindow.height'),
      'width': canonicalDouble(window.width, 'reframeWindow.width'),
      'x': canonicalDouble(window.x, 'reframeWindow.x'),
      'y': canonicalDouble(window.y, 'reframeWindow.y'),
    };
  }

  static NormalizedRect? _reframeWindowFromJson(Object? json, String name) {
    if (json == null) {
      return null;
    }
    if (json is List) {
      if (json.length != 4) {
        throw SocialFitException(
          SocialFitErrorCode.invalidJson,
          'Field "$name" must be a 4-number list or an object',
        );
      }
      return NormalizedRect(
        requireFinite(json[0], '$name.x'),
        requireFinite(json[1], '$name.y'),
        requireFinite(json[2], '$name.width'),
        requireFinite(json[3], '$name.height'),
      );
    }
    final object = requireObject(json, name);
    return NormalizedRect(
      requireFinite(requireField(object, 'x'), '$name.x'),
      requireFinite(requireField(object, 'y'), '$name.y'),
      requireFinite(requireField(object, 'width'), '$name.width'),
      requireFinite(requireField(object, 'height'), '$name.height'),
    );
  }

  static PlatformSafeZoneId? _safeZoneIdFromJson(Object? json, String name) {
    if (json == null) {
      return null;
    }
    final id = requireNonEmptyString(json, name);
    for (final value in PlatformSafeZoneId.values) {
      if (value.name == id) {
        return value;
      }
    }
    throw SocialFitException(
      SocialFitErrorCode.invalidField,
      '$name "$id" is not a known platform safe-zone id',
    );
  }

  @override
  bool operator ==(Object other) =>
      other is SocialFitRequest &&
      other.preset == preset &&
      other.sourceWidth == sourceWidth &&
      other.sourceHeight == sourceHeight &&
      other.width == width &&
      other.height == height &&
      other.targetAspect == targetAspect &&
      other.durationSeconds == durationSeconds &&
      other.frameRate == frameRate &&
      _reframeWindowEquals(other.reframeWindow, reframeWindow) &&
      other.padColor == padColor &&
      other.blurLumaRadius == blurLumaRadius &&
      other.blurLumaPower == blurLumaPower &&
      other.intent == intent &&
      other.generatePreviewFrame == generatePreviewFrame &&
      other.previewFrameIndex == previewFrameIndex &&
      other.safeZonePlatformId == safeZonePlatformId;

  @override
  int get hashCode => Object.hash(
    preset,
    sourceWidth,
    sourceHeight,
    width,
    height,
    targetAspect,
    durationSeconds,
    frameRate,
    reframeWindow == null
        ? null
        : Object.hash(
            reframeWindow!.x,
            reframeWindow!.y,
            reframeWindow!.width,
            reframeWindow!.height,
          ),
    padColor,
    blurLumaRadius,
    blurLumaPower,
    intent,
    generatePreviewFrame,
    previewFrameIndex,
    safeZonePlatformId,
  );
}

/// Rejects a dimension outside the even `[2, 7680]` delivery range.
int requireEvenDimension(int value, String name) {
  if (value < socialFitMinDimension ||
      value > socialFitMaxDimension ||
      value.isOdd) {
    throw SocialFitException(
      SocialFitErrorCode.invalidField,
      '$name must be an even integer in '
      '[$socialFitMinDimension, $socialFitMaxDimension], got $value',
    );
  }
  return value;
}

bool _reframeWindowEquals(NormalizedRect? a, NormalizedRect? b) {
  if (identical(a, b)) {
    return true;
  }
  if (a == null || b == null) {
    return false;
  }
  return a.x == b.x && a.y == b.y && a.width == b.width && a.height == b.height;
}
