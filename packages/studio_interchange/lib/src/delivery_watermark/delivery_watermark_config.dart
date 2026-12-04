/// Built-in persistent delivery-watermark presets and resolved planner
/// configuration. Web-safe: no dart:io.
///
/// This module only plans persistent watermark burn-in for
/// caller-provided text and/or logo geometry (or catalogued preset
/// defaults). It does not invent logo detection boxes, auto-find
/// corner bugs, or substitute for `delivery_bumpers` timed cards /
/// `caption_burnin` ASS. It does not replace `social_fit`,
/// letterbox_crop, privacy_blur, or safe-zone geometry.
///
/// Numeric defaults are not given in
/// `docs/studio/plan/phase-27-master-delivery-bookend-and-finish-polish-v1.md`;
/// the values below are chosen so the four catalogued grades stay
/// clearly distinguishable while staying inside conservative FFmpeg
/// 7.1.5 `drawtext` / `overlay` ranges.
library;

import 'delivery_watermark_json.dart';

/// Default copyright / bug text for [DeliveryWatermarkPreset.cornerBugText]
/// and the report_only echo summary.
const String deliveryWatermarkCornerBugDefaultText = '© Studio';

/// Default centered watermark text for
/// [DeliveryWatermarkPreset.centerWatermark].
const String deliveryWatermarkCenterDefaultText = 'WATERMARK';

/// Default portable font family name (fontconfig). Callers may override
/// with a concrete `fontfile` path; the library never hard-codes an
/// absolute host font path.
const String deliveryWatermarkDefaultFont = 'DejaVu Sans';

/// Corner-bug font size in pixels.
const int deliveryWatermarkCornerBugFontSize = 24;

/// Center-watermark font size in pixels.
const int deliveryWatermarkCenterFontSize = 48;

/// Corner-bug alpha (`drawtext` alpha expression, 0..1).
const double deliveryWatermarkCornerBugAlpha = 0.55;

/// Center-watermark alpha.
const double deliveryWatermarkCenterAlpha = 0.35;

/// Default font color (FFmpeg color name / hex without alpha).
const String deliveryWatermarkDefaultFontColor = 'white';

/// Corner-bug right margin used in `x=w-tw-N` expressions.
const int deliveryWatermarkCornerBugMarginX = 24;

/// Corner-bug bottom margin used in `y=h-th-N` expressions.
const int deliveryWatermarkCornerBugMarginY = 16;

/// Lower-right logo default right inset, in pixels.
const int deliveryWatermarkLogoRightInset = 24;

/// Lower-right logo default bottom inset, in pixels.
const int deliveryWatermarkLogoBottomInset = 16;

/// Second-input pad name convention for logo overlay.
const String deliveryWatermarkDefaultLogoPadName = 'wm_logo';

/// Default corner-bug box fill (`boxcolor`) for readability.
const String deliveryWatermarkCornerBugBoxColor = 'black@0.35';

/// Default corner-bug box border width.
const int deliveryWatermarkCornerBugBoxBorderW = 4;

/// Catalogued persistent delivery-watermark grades.
///
/// Identifiers are stable snake_case wire keys matching Increment
/// 27.02 and the Phase 27 plan.
enum DeliveryWatermarkPreset {
  /// Lower-right semi-transparent copyright / bug text via `drawtext`.
  cornerBugText(
    'corner_bug_text',
    'Corner Bug Text',
    '右下角版权字',
  ),

  /// Centered semi-transparent watermark text via `drawtext`.
  centerWatermark(
    'center_watermark',
    'Center Watermark',
    '居中半透明水印',
  ),

  /// Lower-right logo overlay using caller geometry or default insets.
  lowerRightLogo(
    'lower_right_logo',
    'Lower Right Logo',
    '右下角 Logo 叠加',
  ),

  /// Echo clamped geometry / text summary only; empty filter graph.
  reportOnly(
    'report_only',
    'Report Only',
    '仅回显几何/文案',
  );

  const DeliveryWatermarkPreset(this.id, this.nameEn, this.nameZh);

  /// Stable wire name, e.g. `corner_bug_text`.
  final String id;

  /// Short English display name.
  final String nameEn;

  /// Short Chinese display name.
  final String nameZh;

  /// All four catalogued presets, in declaration order.
  static const List<DeliveryWatermarkPreset> catalog =
      <DeliveryWatermarkPreset>[
    DeliveryWatermarkPreset.cornerBugText,
    DeliveryWatermarkPreset.centerWatermark,
    DeliveryWatermarkPreset.lowerRightLogo,
    DeliveryWatermarkPreset.reportOnly,
  ];

  /// Look up a catalogued preset by its stable [id].
  static DeliveryWatermarkPreset fromId(String id) {
    for (final value in DeliveryWatermarkPreset.values) {
      if (value.id == id) return value;
    }
    throw ArgumentError.value(
      id,
      'preset',
      'unknown delivery watermark preset',
    );
  }

  static DeliveryWatermarkPreset fromJson(Object? json) {
    if (json is! String) {
      throw ArgumentError.value(json, 'preset', 'must be a string');
    }
    return fromId(json);
  }

  String toJson() => id;

  /// Whether this preset emits a delivery watermark filter graph.
  bool get emitsWatermarkGraph => this != DeliveryWatermarkPreset.reportOnly;

  /// Whether catalogued text defaults apply when the request omits text.
  bool get suppliesTextDefaults =>
      this == DeliveryWatermarkPreset.cornerBugText ||
      this == DeliveryWatermarkPreset.centerWatermark ||
      this == DeliveryWatermarkPreset.reportOnly;

  /// Whether catalogued logo inset defaults apply when the request
  /// omits logo geometry.
  bool get suppliesLogoDefaults =>
      this == DeliveryWatermarkPreset.lowerRightLogo;
}

/// Text placement anchors for `drawtext` x/y expressions.
enum DeliveryWatermarkAnchor {
  lowerRight('lower_right'),
  center('center'),
  lowerLeft('lower_left'),
  upperRight('upper_right'),
  upperLeft('upper_left');

  const DeliveryWatermarkAnchor(this.id);
  final String id;

  static DeliveryWatermarkAnchor fromId(String id) {
    for (final value in DeliveryWatermarkAnchor.values) {
      if (value.id == id) return value;
    }
    throw ArgumentError.value(id, 'anchor', 'unknown watermark anchor');
  }

  static DeliveryWatermarkAnchor fromJson(Object? json) {
    if (json is! String) {
      throw ArgumentError.value(json, 'anchor', 'must be a string');
    }
    return fromId(json);
  }

  String toJson() => id;
}

/// How logo placement was specified by the caller (or preset).
enum DeliveryWatermarkLogoPlacementKind {
  /// Pixel insets from frame edges; overlay uses `main_w`/`overlay_w`
  /// expressions.
  inset('inset'),

  /// Normalized `0..1` rectangle (placement origin + reported size).
  normalized('normalized'),

  /// Absolute pixel `x`/`y` (optional reported size).
  pixel('pixel');

  const DeliveryWatermarkLogoPlacementKind(this.id);
  final String id;

  static DeliveryWatermarkLogoPlacementKind fromId(String id) {
    for (final value in DeliveryWatermarkLogoPlacementKind.values) {
      if (value.id == id) return value;
    }
    throw ArgumentError.value(
      id,
      'placementKind',
      'unknown logo placement kind',
    );
  }

  String toJson() => id;
}

/// Resolved, validated parameters for one [DeliveryWatermarkPreset].
final class DeliveryWatermarkConfig {
  factory DeliveryWatermarkConfig({
    required DeliveryWatermarkPreset preset,
    required String defaultText,
    required DeliveryWatermarkAnchor defaultAnchor,
    required int defaultFontSize,
    required String defaultFontColor,
    required double defaultAlpha,
    required String defaultFont,
    required int marginX,
    required int marginY,
    required int defaultLogoRightInset,
    required int defaultLogoBottomInset,
    required String defaultLogoPadName,
    required bool defaultDrawBox,
    required String defaultBoxColor,
    required int defaultBoxBorderW,
  }) {
    deliveryWatermarkRequireNonEmptyString(defaultText, 'defaultText');
    deliveryWatermarkRequireSafePositiveInt(defaultFontSize, 'defaultFontSize');
    deliveryWatermarkRequireNonEmptyString(
      defaultFontColor,
      'defaultFontColor',
    );
    deliveryWatermarkRequireUnitInterval(defaultAlpha, 'defaultAlpha');
    deliveryWatermarkRequireNonEmptyString(defaultFont, 'defaultFont');
    deliveryWatermarkRequireSafeNonNegativeInt(marginX, 'marginX');
    deliveryWatermarkRequireSafeNonNegativeInt(marginY, 'marginY');
    deliveryWatermarkRequireSafeNonNegativeInt(
      defaultLogoRightInset,
      'defaultLogoRightInset',
    );
    deliveryWatermarkRequireSafeNonNegativeInt(
      defaultLogoBottomInset,
      'defaultLogoBottomInset',
    );
    deliveryWatermarkRequireNonEmptyString(
      defaultLogoPadName,
      'defaultLogoPadName',
    );
    deliveryWatermarkRequireNonEmptyString(defaultBoxColor, 'defaultBoxColor');
    deliveryWatermarkRequireSafeNonNegativeInt(
      defaultBoxBorderW,
      'defaultBoxBorderW',
    );
    return DeliveryWatermarkConfig._(
      preset: preset,
      defaultText: defaultText,
      defaultAnchor: defaultAnchor,
      defaultFontSize: defaultFontSize,
      defaultFontColor: defaultFontColor,
      defaultAlpha: deliveryWatermarkCanonicalDouble(
        defaultAlpha,
        'defaultAlpha',
      ),
      defaultFont: defaultFont,
      marginX: marginX,
      marginY: marginY,
      defaultLogoRightInset: defaultLogoRightInset,
      defaultLogoBottomInset: defaultLogoBottomInset,
      defaultLogoPadName: defaultLogoPadName,
      defaultDrawBox: defaultDrawBox,
      defaultBoxColor: defaultBoxColor,
      defaultBoxBorderW: defaultBoxBorderW,
    );
  }

  const DeliveryWatermarkConfig._({
    required this.preset,
    required this.defaultText,
    required this.defaultAnchor,
    required this.defaultFontSize,
    required this.defaultFontColor,
    required this.defaultAlpha,
    required this.defaultFont,
    required this.marginX,
    required this.marginY,
    required this.defaultLogoRightInset,
    required this.defaultLogoBottomInset,
    required this.defaultLogoPadName,
    required this.defaultDrawBox,
    required this.defaultBoxColor,
    required this.defaultBoxBorderW,
  });

  /// Catalogued defaults for [preset].
  factory DeliveryWatermarkConfig.fromPreset(DeliveryWatermarkPreset preset) {
    switch (preset) {
      case DeliveryWatermarkPreset.cornerBugText:
        return DeliveryWatermarkConfig(
          preset: preset,
          defaultText: deliveryWatermarkCornerBugDefaultText,
          defaultAnchor: DeliveryWatermarkAnchor.lowerRight,
          defaultFontSize: deliveryWatermarkCornerBugFontSize,
          defaultFontColor: deliveryWatermarkDefaultFontColor,
          defaultAlpha: deliveryWatermarkCornerBugAlpha,
          defaultFont: deliveryWatermarkDefaultFont,
          marginX: deliveryWatermarkCornerBugMarginX,
          marginY: deliveryWatermarkCornerBugMarginY,
          defaultLogoRightInset: deliveryWatermarkLogoRightInset,
          defaultLogoBottomInset: deliveryWatermarkLogoBottomInset,
          defaultLogoPadName: deliveryWatermarkDefaultLogoPadName,
          defaultDrawBox: true,
          defaultBoxColor: deliveryWatermarkCornerBugBoxColor,
          defaultBoxBorderW: deliveryWatermarkCornerBugBoxBorderW,
        );
      case DeliveryWatermarkPreset.centerWatermark:
        return DeliveryWatermarkConfig(
          preset: preset,
          defaultText: deliveryWatermarkCenterDefaultText,
          defaultAnchor: DeliveryWatermarkAnchor.center,
          defaultFontSize: deliveryWatermarkCenterFontSize,
          defaultFontColor: deliveryWatermarkDefaultFontColor,
          defaultAlpha: deliveryWatermarkCenterAlpha,
          defaultFont: deliveryWatermarkDefaultFont,
          marginX: 0,
          marginY: 0,
          defaultLogoRightInset: deliveryWatermarkLogoRightInset,
          defaultLogoBottomInset: deliveryWatermarkLogoBottomInset,
          defaultLogoPadName: deliveryWatermarkDefaultLogoPadName,
          defaultDrawBox: false,
          defaultBoxColor: deliveryWatermarkCornerBugBoxColor,
          defaultBoxBorderW: 0,
        );
      case DeliveryWatermarkPreset.lowerRightLogo:
        return DeliveryWatermarkConfig(
          preset: preset,
          defaultText: deliveryWatermarkCornerBugDefaultText,
          defaultAnchor: DeliveryWatermarkAnchor.lowerRight,
          defaultFontSize: deliveryWatermarkCornerBugFontSize,
          defaultFontColor: deliveryWatermarkDefaultFontColor,
          defaultAlpha: deliveryWatermarkCornerBugAlpha,
          defaultFont: deliveryWatermarkDefaultFont,
          marginX: deliveryWatermarkCornerBugMarginX,
          marginY: deliveryWatermarkCornerBugMarginY,
          defaultLogoRightInset: deliveryWatermarkLogoRightInset,
          defaultLogoBottomInset: deliveryWatermarkLogoBottomInset,
          defaultLogoPadName: deliveryWatermarkDefaultLogoPadName,
          defaultDrawBox: false,
          defaultBoxColor: deliveryWatermarkCornerBugBoxColor,
          defaultBoxBorderW: 0,
        );
      case DeliveryWatermarkPreset.reportOnly:
        return DeliveryWatermarkConfig(
          preset: preset,
          defaultText: deliveryWatermarkCornerBugDefaultText,
          defaultAnchor: DeliveryWatermarkAnchor.lowerRight,
          defaultFontSize: deliveryWatermarkCornerBugFontSize,
          defaultFontColor: deliveryWatermarkDefaultFontColor,
          defaultAlpha: deliveryWatermarkCornerBugAlpha,
          defaultFont: deliveryWatermarkDefaultFont,
          marginX: deliveryWatermarkCornerBugMarginX,
          marginY: deliveryWatermarkCornerBugMarginY,
          defaultLogoRightInset: deliveryWatermarkLogoRightInset,
          defaultLogoBottomInset: deliveryWatermarkLogoBottomInset,
          defaultLogoPadName: deliveryWatermarkDefaultLogoPadName,
          defaultDrawBox: true,
          defaultBoxColor: deliveryWatermarkCornerBugBoxColor,
          defaultBoxBorderW: deliveryWatermarkCornerBugBoxBorderW,
        );
    }
  }

  factory DeliveryWatermarkConfig.fromJson(Map<String, Object?> json) {
    return DeliveryWatermarkConfig(
      preset: DeliveryWatermarkPreset.fromJson(json['preset']),
      defaultText: deliveryWatermarkRequireJsonString(json, 'defaultText'),
      defaultAnchor: DeliveryWatermarkAnchor.fromJson(json['defaultAnchor']),
      defaultFontSize: deliveryWatermarkRequireJsonInt(json, 'defaultFontSize'),
      defaultFontColor: deliveryWatermarkRequireJsonString(
        json,
        'defaultFontColor',
      ),
      defaultAlpha: deliveryWatermarkRequireJsonFinite(json, 'defaultAlpha'),
      defaultFont: deliveryWatermarkRequireJsonString(json, 'defaultFont'),
      marginX: deliveryWatermarkRequireJsonInt(json, 'marginX'),
      marginY: deliveryWatermarkRequireJsonInt(json, 'marginY'),
      defaultLogoRightInset: deliveryWatermarkRequireJsonInt(
        json,
        'defaultLogoRightInset',
      ),
      defaultLogoBottomInset: deliveryWatermarkRequireJsonInt(
        json,
        'defaultLogoBottomInset',
      ),
      defaultLogoPadName: deliveryWatermarkRequireJsonString(
        json,
        'defaultLogoPadName',
      ),
      defaultDrawBox: deliveryWatermarkRequireJsonBool(json, 'defaultDrawBox'),
      defaultBoxColor: deliveryWatermarkRequireJsonString(
        json,
        'defaultBoxColor',
      ),
      defaultBoxBorderW: deliveryWatermarkRequireJsonInt(
        json,
        'defaultBoxBorderW',
      ),
    );
  }

  final DeliveryWatermarkPreset preset;
  final String defaultText;
  final DeliveryWatermarkAnchor defaultAnchor;
  final int defaultFontSize;
  final String defaultFontColor;
  final double defaultAlpha;
  final String defaultFont;
  final int marginX;
  final int marginY;
  final int defaultLogoRightInset;
  final int defaultLogoBottomInset;
  final String defaultLogoPadName;
  final bool defaultDrawBox;
  final String defaultBoxColor;
  final int defaultBoxBorderW;

  Map<String, Object?> toJson() => <String, Object?>{
        'defaultAlpha': defaultAlpha,
        'defaultAnchor': defaultAnchor.toJson(),
        'defaultBoxBorderW': defaultBoxBorderW,
        'defaultBoxColor': defaultBoxColor,
        'defaultDrawBox': defaultDrawBox,
        'defaultFont': defaultFont,
        'defaultFontColor': defaultFontColor,
        'defaultFontSize': defaultFontSize,
        'defaultLogoBottomInset': defaultLogoBottomInset,
        'defaultLogoPadName': defaultLogoPadName,
        'defaultLogoRightInset': defaultLogoRightInset,
        'defaultText': defaultText,
        'marginX': marginX,
        'marginY': marginY,
        'preset': preset.toJson(),
      };

  String toCanonicalJsonString() =>
      deliveryWatermarkEncodeCanonicalJson(toJson());

  @override
  bool operator ==(Object other) =>
      other is DeliveryWatermarkConfig &&
      other.preset == preset &&
      other.defaultText == defaultText &&
      other.defaultAnchor == defaultAnchor &&
      other.defaultFontSize == defaultFontSize &&
      other.defaultFontColor == defaultFontColor &&
      other.defaultAlpha == defaultAlpha &&
      other.defaultFont == defaultFont &&
      other.marginX == marginX &&
      other.marginY == marginY &&
      other.defaultLogoRightInset == defaultLogoRightInset &&
      other.defaultLogoBottomInset == defaultLogoBottomInset &&
      other.defaultLogoPadName == defaultLogoPadName &&
      other.defaultDrawBox == defaultDrawBox &&
      other.defaultBoxColor == defaultBoxColor &&
      other.defaultBoxBorderW == defaultBoxBorderW;

  @override
  int get hashCode => Object.hash(
        preset,
        defaultText,
        defaultAnchor,
        defaultFontSize,
        defaultFontColor,
        defaultAlpha,
        defaultFont,
        marginX,
        marginY,
        defaultLogoRightInset,
        defaultLogoBottomInset,
        defaultLogoPadName,
        defaultDrawBox,
        defaultBoxColor,
        defaultBoxBorderW,
      );
}
