/// Built-in delivery mirror-flip presets and resolved planner
/// configuration. Web-safe: no dart:io.
///
/// This module only plans a delivery mirror flip for a caller-declared
/// flip enum (or a catalogued preset default). It does not invent
/// selfie-mirror detection, read EXIF / orientation mirror flags, or
/// substitute for `delivery_orientation` `transpose`, arbitrary
/// `rotate`, `social_fit`, or `letterbox_crop`.
///
/// Numeric defaults are not required by
/// `docs/studio/plan/phase-29-deskew-flip-deband-rumble-v1.md`; the
/// four catalogued grades are distinguished by their flip kind and
/// by whether they emit an `hflip` / `vflip` graph.
library;

import 'delivery_flip_json.dart';

/// Caller-declared (or catalogued) delivery flip specification.
///
/// This is not an auto-detected or EXIF-mirror result. Horizontal
/// and vertical map 1:1 onto a single FFmpeg filter. [both] is the
/// documented two-step chain `hflip,vflip` (order locked). Width
/// and height are never swapped.
enum DeliveryFlipKind {
  horizontal('horizontal'),
  vertical('vertical'),
  both('both');

  const DeliveryFlipKind(this.id);
  final String id;

  static DeliveryFlipKind fromId(String id) {
    for (final value in DeliveryFlipKind.values) {
      if (value.id == id) return value;
    }
    throw ArgumentError.value(id, 'flip', 'unknown delivery flip kind');
  }

  static DeliveryFlipKind fromJson(Object? json) {
    if (json is! String) {
      throw ArgumentError.value(json, 'flip', 'must be a string');
    }
    return fromId(json);
  }

  String toJson() => id;

  /// Whether this kind emits `hflip`.
  bool get appliesHflip =>
      this == DeliveryFlipKind.horizontal || this == DeliveryFlipKind.both;

  /// Whether this kind emits `vflip`.
  bool get appliesVflip =>
      this == DeliveryFlipKind.vertical || this == DeliveryFlipKind.both;

  /// Ordered FFmpeg flip filter names that implement this kind.
  /// The both-axes chain is locked as `hflip` then `vflip`.
  List<String> get flipFilters {
    switch (this) {
      case DeliveryFlipKind.horizontal:
        return const <String>['hflip'];
      case DeliveryFlipKind.vertical:
        return const <String>['vflip'];
      case DeliveryFlipKind.both:
        return const <String>['hflip', 'vflip'];
    }
  }

  /// Locked filter-token string (`hflip`, `vflip`, or `hflip,vflip`).
  String get flipFilter => flipFilters.join(',');

  /// Flip never swaps width and height.
  bool get swapsDimensions => false;
}

/// Catalogued delivery mirror-flip grades.
///
/// Identifiers are stable snake_case wire keys matching Increment
/// 29.02 and the Phase 29 plan.
enum DeliveryFlipPreset {
  /// Horizontal mirror only (`hflip`). Width/height unchanged.
  mirrorHorizontal('mirror_horizontal', 'Mirror Horizontal', '水平镜像'),

  /// Vertical mirror only (`vflip`). Width/height unchanged.
  mirrorVertical('mirror_vertical', 'Mirror Vertical', '垂直镜像'),

  /// Locked both-axes chain: `hflip,vflip`. Width/height unchanged.
  /// This is a mirror on both axes, not a `transpose` 180° rotation;
  /// the graph must stay `hflip,vflip` (then `format=yuv420p`).
  mirrorBoth('mirror_both', 'Mirror Both', '水平+垂直镜像'),

  /// Echo the clamped flip summary only; empty filter graph.
  reportOnly('report_only', 'Report Only', '仅回显翻转摘要');

  const DeliveryFlipPreset(this.id, this.nameEn, this.nameZh);

  /// Stable wire name, e.g. `mirror_horizontal`.
  final String id;

  /// Short English display name.
  final String nameEn;

  /// Short Chinese display name.
  final String nameZh;

  /// All four catalogued presets, in declaration order.
  static const List<DeliveryFlipPreset> catalog = <DeliveryFlipPreset>[
    DeliveryFlipPreset.mirrorHorizontal,
    DeliveryFlipPreset.mirrorVertical,
    DeliveryFlipPreset.mirrorBoth,
    DeliveryFlipPreset.reportOnly,
  ];

  /// Look up a catalogued preset by its stable [id].
  static DeliveryFlipPreset fromId(String id) {
    for (final value in DeliveryFlipPreset.values) {
      if (value.id == id) return value;
    }
    throw ArgumentError.value(id, 'preset', 'unknown delivery flip preset');
  }

  static DeliveryFlipPreset fromJson(Object? json) {
    if (json is! String) {
      throw ArgumentError.value(json, 'preset', 'must be a string');
    }
    return fromId(json);
  }

  String toJson() => id;

  /// Whether this preset emits a delivery `hflip` / `vflip` graph.
  bool get emitsFlipGraph => this != DeliveryFlipPreset.reportOnly;

  /// Whether a catalogued flip kind applies when the request omits
  /// an explicit [DeliveryFlipKind].
  bool get suppliesFlipDefaults => this != DeliveryFlipPreset.reportOnly;

  /// Catalogued default kind, or `null` for [reportOnly] (the caller
  /// must still declare a legal flip spec).
  DeliveryFlipKind? get defaultKind {
    switch (this) {
      case DeliveryFlipPreset.mirrorHorizontal:
        return DeliveryFlipKind.horizontal;
      case DeliveryFlipPreset.mirrorVertical:
        return DeliveryFlipKind.vertical;
      case DeliveryFlipPreset.mirrorBoth:
        return DeliveryFlipKind.both;
      case DeliveryFlipPreset.reportOnly:
        return null;
    }
  }
}

/// Resolved, validated parameters for one [DeliveryFlipPreset].
final class DeliveryFlipConfig {
  factory DeliveryFlipConfig({
    required DeliveryFlipPreset preset,
    DeliveryFlipKind? defaultKind,
  }) {
    if (preset.suppliesFlipDefaults && defaultKind == null) {
      throw ArgumentError(
        'an emitting flip preset must include a default kind',
      );
    }
    if (!preset.suppliesFlipDefaults && defaultKind != null) {
      throw ArgumentError('report_only must not invent a default flip kind');
    }
    return DeliveryFlipConfig._(preset: preset, defaultKind: defaultKind);
  }

  const DeliveryFlipConfig._({required this.preset, required this.defaultKind});

  /// Catalogued defaults for [preset].
  factory DeliveryFlipConfig.fromPreset(DeliveryFlipPreset preset) {
    return DeliveryFlipConfig(preset: preset, defaultKind: preset.defaultKind);
  }

  factory DeliveryFlipConfig.fromJson(Map<String, Object?> json) {
    final preset = DeliveryFlipPreset.fromJson(json['preset']);
    final raw = deliveryFlipOptionalJsonString(json, 'defaultKind');
    return DeliveryFlipConfig(
      preset: preset,
      defaultKind: raw == null ? null : DeliveryFlipKind.fromId(raw),
    );
  }

  final DeliveryFlipPreset preset;

  /// Catalogued default flip, or `null` for report_only.
  final DeliveryFlipKind? defaultKind;

  Map<String, Object?> toJson() => <String, Object?>{
    if (defaultKind != null) 'defaultKind': defaultKind!.toJson(),
    'preset': preset.toJson(),
  };

  String toCanonicalJsonString() => deliveryFlipEncodeCanonicalJson(toJson());

  @override
  bool operator ==(Object other) =>
      other is DeliveryFlipConfig &&
      other.preset == preset &&
      other.defaultKind == defaultKind;

  @override
  int get hashCode => Object.hash(preset, defaultKind);
}
