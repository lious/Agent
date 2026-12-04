/// Built-in privacy-cover presets and resolved planner configuration.
/// Web-safe: no dart:io.
///
/// This module only plans privacy covering (blur / mosaic / solid bar)
/// for caller-provided rectangles and time windows. It does not detect
/// faces, license plates, or any other objects, and never invents
/// regions.
///
/// Numeric defaults are not given in
/// `docs/studio/plan/phase-25-social-fit-and-footage-repair-v1.md`;
/// the values below are chosen so the four catalogued grades stay
/// clearly distinguishable while staying inside conservative FFmpeg
/// 7.1.5 `boxblur` / `geq` ranges (verified against
/// `ffmpeg -h filter=boxblur` / `geq` / `crop` / `overlay`).
library;

import 'privacy_blur_json.dart';

/// Soft `boxblur` luma/chroma radius. Light cover, still clearly
/// different from the source on a high-frequency pattern.
const int privacyBlurSoftRadius = 8;

/// Soft `boxblur` power (how many times the box is applied).
const int privacyBlurSoftPower = 1;

/// Heavy `boxblur` luma/chroma radius. Strong cover.
const int privacyBlurHeavyRadius = 24;

/// Heavy `boxblur` power.
const int privacyBlurHeavyPower = 3;

/// `pixel_mosaic` block size, in pixels, for the `geq` mosaic.
const int privacyBlurMosaicBlockSize = 16;

/// Default solid-bar red channel (`#101010`).
const int privacyBlurSolidBarRed = 16;

/// Default solid-bar green channel (`#101010`).
const int privacyBlurSolidBarGreen = 16;

/// Default solid-bar blue channel (`#101010`).
const int privacyBlurSolidBarBlue = 16;

/// Catalogued privacy-cover grades for [PrivacyBlurConfig].
///
/// Identifiers are stable snake_case wire keys matching the Increment
/// 25.02 brief and the Phase 25 plan.
enum PrivacyBlurPreset {
  /// Light box blur over the caller-provided rectangle.
  boxblurSoft('boxblur_soft', 'Box Blur Soft', '轻度方框模糊'),

  /// Heavy box blur over the caller-provided rectangle.
  boxblurHeavy('boxblur_heavy', 'Box Blur Heavy', '强度方框模糊'),

  /// Blocky `geq` mosaic / pixelation over the rectangle.
  pixelMosaic('pixel_mosaic', 'Pixel Mosaic', '像素马赛克'),

  /// Opaque solid bar. Use when the region must be fully unreadable.
  solidBar('solid_bar', 'Solid Bar', '实心遮挡条');

  const PrivacyBlurPreset(this.id, this.nameEn, this.nameZh);

  /// Stable wire name, e.g. `boxblur_soft`.
  final String id;

  /// Short English display name.
  final String nameEn;

  /// Short Chinese display name.
  final String nameZh;

  /// All four catalogued presets, in declaration order.
  static const List<PrivacyBlurPreset> catalog = <PrivacyBlurPreset>[
    PrivacyBlurPreset.boxblurSoft,
    PrivacyBlurPreset.boxblurHeavy,
    PrivacyBlurPreset.pixelMosaic,
    PrivacyBlurPreset.solidBar,
  ];

  /// Look up a catalogued preset by its stable [id].
  static PrivacyBlurPreset fromId(String id) {
    for (final value in PrivacyBlurPreset.values) {
      if (value.id == id) return value;
    }
    throw ArgumentError.value(id, 'preset', 'unknown privacy blur preset');
  }

  static PrivacyBlurPreset fromJson(Object? json) {
    if (json is! String) {
      throw ArgumentError.value(json, 'preset', 'must be a string');
    }
    return fromId(json);
  }

  String toJson() => id;
}

/// Kind of covering filter a [PrivacyBlurPreset] compiles to.
enum PrivacyBlurEffectKind {
  /// `crop` + `boxblur` + `overlay`.
  boxblur('boxblur'),

  /// `crop` + `geq` mosaic + `overlay`.
  mosaic('mosaic'),

  /// `crop` + solid `geq` + `overlay`.
  solidBar('solid_bar');

  const PrivacyBlurEffectKind(this.id);
  final String id;

  static PrivacyBlurEffectKind fromId(String id) {
    for (final value in PrivacyBlurEffectKind.values) {
      if (value.id == id) return value;
    }
    throw ArgumentError.value(id, 'effectKind', 'unknown privacy blur effect');
  }

  String toJson() => id;
}

/// Resolved, validated parameters for one [PrivacyBlurPreset].
///
/// The planner never invents additional regions; it only applies these
/// parameters to caller-provided rectangles.
final class PrivacyBlurConfig {
  /// Build a validated config. Prefer [PrivacyBlurConfig.fromPreset].
  factory PrivacyBlurConfig({
    required PrivacyBlurPreset preset,
    required PrivacyBlurEffectKind effectKind,
    required int boxblurRadius,
    required int boxblurPower,
    required int mosaicBlockSize,
    required int barRed,
    required int barGreen,
    required int barBlue,
  }) {
    requireSafeNonNegativeInt(boxblurRadius, 'boxblurRadius');
    requireSafeNonNegativeInt(boxblurPower, 'boxblurPower');
    requireSafePositiveInt(mosaicBlockSize, 'mosaicBlockSize');
    requireByte(barRed, 'barRed');
    requireByte(barGreen, 'barGreen');
    requireByte(barBlue, 'barBlue');
    return PrivacyBlurConfig._(
      preset: preset,
      effectKind: effectKind,
      boxblurRadius: boxblurRadius,
      boxblurPower: boxblurPower,
      mosaicBlockSize: mosaicBlockSize,
      barRed: barRed,
      barGreen: barGreen,
      barBlue: barBlue,
    );
  }

  const PrivacyBlurConfig._({
    required this.preset,
    required this.effectKind,
    required this.boxblurRadius,
    required this.boxblurPower,
    required this.mosaicBlockSize,
    required this.barRed,
    required this.barGreen,
    required this.barBlue,
  });

  /// Catalogued defaults (and optional solid-bar color override).
  factory PrivacyBlurConfig.fromPreset(
    PrivacyBlurPreset preset, {
    int? barRed,
    int? barGreen,
    int? barBlue,
  }) {
    final red = barRed ?? privacyBlurSolidBarRed;
    final green = barGreen ?? privacyBlurSolidBarGreen;
    final blue = barBlue ?? privacyBlurSolidBarBlue;
    switch (preset) {
      case PrivacyBlurPreset.boxblurSoft:
        return PrivacyBlurConfig(
          preset: preset,
          effectKind: PrivacyBlurEffectKind.boxblur,
          boxblurRadius: privacyBlurSoftRadius,
          boxblurPower: privacyBlurSoftPower,
          mosaicBlockSize: privacyBlurMosaicBlockSize,
          barRed: red,
          barGreen: green,
          barBlue: blue,
        );
      case PrivacyBlurPreset.boxblurHeavy:
        return PrivacyBlurConfig(
          preset: preset,
          effectKind: PrivacyBlurEffectKind.boxblur,
          boxblurRadius: privacyBlurHeavyRadius,
          boxblurPower: privacyBlurHeavyPower,
          mosaicBlockSize: privacyBlurMosaicBlockSize,
          barRed: red,
          barGreen: green,
          barBlue: blue,
        );
      case PrivacyBlurPreset.pixelMosaic:
        return PrivacyBlurConfig(
          preset: preset,
          effectKind: PrivacyBlurEffectKind.mosaic,
          boxblurRadius: privacyBlurSoftRadius,
          boxblurPower: privacyBlurSoftPower,
          mosaicBlockSize: privacyBlurMosaicBlockSize,
          barRed: red,
          barGreen: green,
          barBlue: blue,
        );
      case PrivacyBlurPreset.solidBar:
        return PrivacyBlurConfig(
          preset: preset,
          effectKind: PrivacyBlurEffectKind.solidBar,
          boxblurRadius: privacyBlurSoftRadius,
          boxblurPower: privacyBlurSoftPower,
          mosaicBlockSize: privacyBlurMosaicBlockSize,
          barRed: red,
          barGreen: green,
          barBlue: blue,
        );
    }
  }

  factory PrivacyBlurConfig.fromJson(Map<String, Object?> json) {
    return PrivacyBlurConfig(
      preset: PrivacyBlurPreset.fromJson(json['preset']),
      effectKind: PrivacyBlurEffectKind.fromId(
        requireJsonString(json, 'effectKind'),
      ),
      boxblurRadius: requireJsonInt(json, 'boxblurRadius'),
      boxblurPower: requireJsonInt(json, 'boxblurPower'),
      mosaicBlockSize: requireJsonInt(json, 'mosaicBlockSize'),
      barRed: requireJsonInt(json, 'barRed'),
      barGreen: requireJsonInt(json, 'barGreen'),
      barBlue: requireJsonInt(json, 'barBlue'),
    );
  }

  /// Catalogued preset this config was resolved from.
  final PrivacyBlurPreset preset;

  /// Which covering filter the planner will compile.
  final PrivacyBlurEffectKind effectKind;

  /// `boxblur` luma/chroma radius (clamped per region at plan time).
  final int boxblurRadius;

  /// `boxblur` luma/chroma power.
  final int boxblurPower;

  /// Mosaic block size in pixels (clamped per region at plan time).
  final int mosaicBlockSize;

  /// Solid-bar red channel in 0..255.
  final int barRed;

  /// Solid-bar green channel in 0..255.
  final int barGreen;

  /// Solid-bar blue channel in 0..255.
  final int barBlue;

  /// `#RRGGBB` token for logs and FFmpeg color strings.
  String get barHex {
    String hex(int value) => value.toRadixString(16).padLeft(2, '0');
    return '#${hex(barRed)}${hex(barGreen)}${hex(barBlue)}';
  }

  Map<String, Object?> toJson() => <String, Object?>{
    'barBlue': barBlue,
    'barGreen': barGreen,
    'barHex': barHex,
    'barRed': barRed,
    'boxblurPower': boxblurPower,
    'boxblurRadius': boxblurRadius,
    'effectKind': effectKind.toJson(),
    'mosaicBlockSize': mosaicBlockSize,
    'preset': preset.toJson(),
  };

  String toCanonicalJsonString() => encodeCanonicalJson(toJson());

  @override
  bool operator ==(Object other) =>
      other is PrivacyBlurConfig &&
      other.preset == preset &&
      other.effectKind == effectKind &&
      other.boxblurRadius == boxblurRadius &&
      other.boxblurPower == boxblurPower &&
      other.mosaicBlockSize == mosaicBlockSize &&
      other.barRed == barRed &&
      other.barGreen == barGreen &&
      other.barBlue == barBlue;

  @override
  int get hashCode => Object.hash(
    preset,
    effectKind,
    boxblurRadius,
    boxblurPower,
    mosaicBlockSize,
    barRed,
    barGreen,
    barBlue,
  );
}
