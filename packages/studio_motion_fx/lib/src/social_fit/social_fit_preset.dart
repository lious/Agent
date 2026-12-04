/// Built-in and custom social-frame fit presets.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'social_fit_color.dart';
import 'social_fit_enums.dart';
import 'social_fit_exceptions.dart';
import 'social_fit_json.dart';

/// Inclusive lower bound for a `boxblur` luma / chroma radius.
const int socialFitMinBlurRadius = 1;

/// Inclusive upper bound for a requested `boxblur` radius. The planner
/// still clamps the applied radius below half the output short side.
const int socialFitMaxBlurRadius = 256;

/// Inclusive lower bound for a `boxblur` power (repeat count).
const int socialFitMinBlurPower = 1;

/// Inclusive upper bound for a `boxblur` power (repeat count).
const int socialFitMaxBlurPower = 8;

/// Built-in preset id for YouTube 16:9 letterbox / pillarbox.
const String youtubeLetterboxId = 'youtube_letterbox';

/// Built-in preset id for Shorts 9:16 blur fill.
const String shortsBlurFillId = 'shorts_blur_fill';

/// Built-in preset id for feed 1:1 (or 4:5) center crop.
const String feedCenterCropId = 'feed_center_crop';

/// Built-in preset id for 1:1 pad without cropping the subject.
const String squarePadId = 'square_pad';

/// Immutable social-fit settings: mode, admitted target aspect, default
/// output size, pad color and optional `boxblur` parameters.
///
/// Four built-in presets are exposed through [builtInPresets] and
/// [byId]:
/// - [youtubeLetterbox] / `youtube_letterbox`: full-frame letterbox or
///   pillarbox into 16:9 (default 1920×1080), black pads, no crop
/// - [shortsBlurFill] / `shorts_blur_fill`: 16:9→9:16 (default
///   1080×1920) sharp fit plus `boxblur` cover fill
/// - [feedCenterCrop] / `feed_center_crop`: centered crop to 1:1
///   (default 1080×1080); the request may retarget 4:5
/// - [squarePad] / `square_pad`: letterbox / pillarbox into 1:1
///   (default 1080×1080) without cropping the subject
///
/// `NaN` / `Infinity` are rejected and `-0.0` is folded to `0.0`.
/// Web-safe: no `dart:io`.
final class SocialFitPreset {
  /// Creates a preset after applying the documented guard-rails.
  factory SocialFitPreset({
    required String id,
    required String nameEn,
    required String nameZh,
    required SocialFitMode mode,
    required SocialFitAspect targetAspect,
    int? defaultWidth,
    int? defaultHeight,
    SocialFitRgb padColor = SocialFitRgb.black,
    int blurLumaRadius = 24,
    int blurLumaPower = 2,
  }) {
    final trimmedId = id.trim();
    if (trimmedId.isEmpty) {
      throw const SocialFitException(
        SocialFitErrorCode.invalidField,
        'id must be a non-empty string',
      );
    }
    final trimmedNameEn = nameEn.trim();
    if (trimmedNameEn.isEmpty) {
      throw const SocialFitException(
        SocialFitErrorCode.invalidField,
        'nameEn must be a non-empty string',
      );
    }
    final trimmedNameZh = nameZh.trim();
    if (trimmedNameZh.isEmpty) {
      throw const SocialFitException(
        SocialFitErrorCode.invalidField,
        'nameZh must be a non-empty string',
      );
    }
    final width = defaultWidth ?? targetAspect.defaultWidth;
    final height = defaultHeight ?? targetAspect.defaultHeight;
    _requireEvenDimension(width, 'defaultWidth');
    _requireEvenDimension(height, 'defaultHeight');
    if (!targetAspect.matchesSize(width, height)) {
      throw SocialFitException(
        SocialFitErrorCode.aspectMismatch,
        'default size ${width}x$height does not match aspect '
        '${targetAspect.id}',
      );
    }
    return SocialFitPreset._(
      id: trimmedId,
      nameEn: trimmedNameEn,
      nameZh: trimmedNameZh,
      mode: mode,
      targetAspect: targetAspect,
      defaultWidth: width,
      defaultHeight: height,
      padColor: padColor,
      blurLumaRadius: requireIntRange(
        blurLumaRadius,
        'blurLumaRadius',
        socialFitMinBlurRadius,
        socialFitMaxBlurRadius,
      ),
      blurLumaPower: requireIntRange(
        blurLumaPower,
        'blurLumaPower',
        socialFitMinBlurPower,
        socialFitMaxBlurPower,
      ),
    );
  }

  const SocialFitPreset._({
    required this.id,
    required this.nameEn,
    required this.nameZh,
    required this.mode,
    required this.targetAspect,
    required this.defaultWidth,
    required this.defaultHeight,
    required this.padColor,
    required this.blurLumaRadius,
    required this.blurLumaPower,
  });

  /// YouTube 16:9 full-frame letterbox / pillarbox (black pads).
  static const youtubeLetterbox = SocialFitPreset._(
    id: youtubeLetterboxId,
    nameEn: 'YouTube Letterbox',
    nameZh: 'YouTube 衬边',
    mode: SocialFitMode.letterbox,
    targetAspect: SocialFitAspect.landscape16x9,
    defaultWidth: 1920,
    defaultHeight: 1080,
    padColor: SocialFitRgb.black,
    blurLumaRadius: 24,
    blurLumaPower: 2,
  );

  /// Shorts / Reels 9:16 blur fill (16:9 source fitted over a blur).
  static const shortsBlurFill = SocialFitPreset._(
    id: shortsBlurFillId,
    nameEn: 'Shorts Blur Fill',
    nameZh: '短视频模糊铺底',
    mode: SocialFitMode.blurFill,
    targetAspect: SocialFitAspect.portrait9x16,
    defaultWidth: 1080,
    defaultHeight: 1920,
    padColor: SocialFitRgb.black,
    blurLumaRadius: 24,
    blurLumaPower: 2,
  );

  /// Feed center crop, default 1:1. Retarget to 4:5 on the request.
  static const feedCenterCrop = SocialFitPreset._(
    id: feedCenterCropId,
    nameEn: 'Feed Center Crop',
    nameZh: '信息流居中裁切',
    mode: SocialFitMode.centerCrop,
    targetAspect: SocialFitAspect.square1x1,
    defaultWidth: 1080,
    defaultHeight: 1080,
    padColor: SocialFitRgb.black,
    blurLumaRadius: 24,
    blurLumaPower: 2,
  );

  /// Square pad: fit the full subject into 1:1 without cropping it.
  static const squarePad = SocialFitPreset._(
    id: squarePadId,
    nameEn: 'Square Pad',
    nameZh: '方形衬边',
    mode: SocialFitMode.letterbox,
    targetAspect: SocialFitAspect.square1x1,
    defaultWidth: 1080,
    defaultHeight: 1080,
    padColor: SocialFitRgb.black,
    blurLumaRadius: 24,
    blurLumaPower: 2,
  );

  /// The four built-in presets, in documented order.
  static const builtInPresets = [
    youtubeLetterbox,
    shortsBlurFill,
    feedCenterCrop,
    squarePad,
  ];

  /// Looks up a built-in preset by [id], trimming surrounding whitespace.
  static SocialFitPreset byId(String id) {
    final trimmed = id.trim();
    if (trimmed.isEmpty) {
      throw const SocialFitException(
        SocialFitErrorCode.invalidField,
        'id must be a non-empty string',
      );
    }
    for (final preset in builtInPresets) {
      if (preset.id == trimmed) {
        return preset;
      }
    }
    throw SocialFitException(
      SocialFitErrorCode.unknownPreset,
      'Unknown social-fit preset "$trimmed"',
    );
  }

  /// Stable non-empty identifier.
  final String id;

  /// English display name.
  final String nameEn;

  /// Chinese display name.
  final String nameZh;

  /// Spatial fit strategy compiled into the filter graph.
  final SocialFitMode mode;

  /// Default admitted target aspect.
  final SocialFitAspect targetAspect;

  /// Default even output width for [targetAspect].
  final int defaultWidth;

  /// Default even output height for [targetAspect].
  final int defaultHeight;

  /// Solid color used by [SocialFitMode.letterbox] pads.
  final SocialFitRgb padColor;

  /// Requested `boxblur` luma / chroma radius for blur-fill.
  final int blurLumaRadius;

  /// Requested `boxblur` luma / chroma power for blur-fill.
  final int blurLumaPower;

  /// Canonical JSON object with lexicographic keys.
  Map<String, dynamic> toJson() => {
    'blurLumaPower': blurLumaPower,
    'blurLumaRadius': blurLumaRadius,
    'defaultHeight': defaultHeight,
    'defaultWidth': defaultWidth,
    'id': id,
    'mode': mode.id,
    'nameEn': nameEn,
    'nameZh': nameZh,
    'padColor': padColor.toJson(),
    'targetAspect': targetAspect.id,
  };

  /// Canonical pretty-printed JSON string.
  String toCanonicalJson() => canonicalJson(toJson());

  /// Restores a preset (built-in or custom) from JSON.
  factory SocialFitPreset.fromJson(Object? json, [String name = 'preset']) {
    final object = requireObject(json, name);
    return SocialFitPreset(
      id: requireNonEmptyString(requireField(object, 'id'), '$name.id'),
      nameEn: requireNonEmptyString(
        requireField(object, 'nameEn'),
        '$name.nameEn',
      ),
      nameZh: requireNonEmptyString(
        requireField(object, 'nameZh'),
        '$name.nameZh',
      ),
      mode: SocialFitMode.fromId(
        requireNonEmptyString(requireField(object, 'mode'), '$name.mode'),
      ),
      targetAspect: SocialFitAspect.fromId(
        requireNonEmptyString(
          requireField(object, 'targetAspect'),
          '$name.targetAspect',
        ),
      ),
      defaultWidth: requireInt(
        requireField(object, 'defaultWidth'),
        '$name.defaultWidth',
      ),
      defaultHeight: requireInt(
        requireField(object, 'defaultHeight'),
        '$name.defaultHeight',
      ),
      padColor: SocialFitRgb.fromJson(
        requireField(object, 'padColor'),
        '$name.padColor',
      ),
      blurLumaRadius: requireInt(
        requireField(object, 'blurLumaRadius'),
        '$name.blurLumaRadius',
      ),
      blurLumaPower: requireInt(
        requireField(object, 'blurLumaPower'),
        '$name.blurLumaPower',
      ),
    );
  }

  static int _requireEvenDimension(int value, String name) {
    if (value < 2 || value > 7680 || value.isOdd) {
      throw SocialFitException(
        SocialFitErrorCode.invalidField,
        '$name must be an even integer in [2, 7680], got $value',
      );
    }
    return value;
  }

  @override
  bool operator ==(Object other) =>
      other is SocialFitPreset &&
      other.id == id &&
      other.nameEn == nameEn &&
      other.nameZh == nameZh &&
      other.mode == mode &&
      other.targetAspect == targetAspect &&
      other.defaultWidth == defaultWidth &&
      other.defaultHeight == defaultHeight &&
      other.padColor == padColor &&
      other.blurLumaRadius == blurLumaRadius &&
      other.blurLumaPower == blurLumaPower;

  @override
  int get hashCode => Object.hash(
    id,
    nameEn,
    nameZh,
    mode,
    targetAspect,
    defaultWidth,
    defaultHeight,
    padColor,
    blurLumaRadius,
    blurLumaPower,
  );
}
