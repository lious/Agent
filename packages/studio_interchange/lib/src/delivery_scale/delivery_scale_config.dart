/// Built-in delivery even-scale presets and resolved planner
/// configuration. Web-safe: no dart:io.
///
/// This module only plans a delivery `scale` + `setsar=1` filter
/// graph from a caller-declared even target size (or a catalogued
/// apply-preset size). It does not invent a target size or
/// auto-fit a delivery platform.
///
/// Apply-preset defaults use the locked sizes from Phase 33 plan
/// §33.02: `scale_640x360` is 640×360 and `scale_1920x1080` is
/// 1920×1080, both with `flags=lanczos`.
/// [DeliveryScalePreset.reportOnly] does not invent a target.
/// The workbench default suggestion is
/// [DeliveryScalePreset.scale1920x1080].
library;

import 'delivery_scale_json.dart';

/// Catalogued libswscale flags emitted by this increment.
///
/// FFmpeg 7.1.5 also accepts other swscale flags (including
/// `neighbor` and `spline`); those are intentionally rejected.
/// Allowed flags were confirmed to produce three distinct pixel
/// SHAs on the local 2× 320×180 → 640×360 board.
enum DeliveryScaleFlags {
  /// Lanczos resampling. Locked by both apply presets.
  lanczos('lanczos'),

  /// Bilinear resampling.
  bilinear('bilinear'),

  /// Bicubic resampling.
  bicubic('bicubic');

  const DeliveryScaleFlags(this.id);

  /// Stable wire name matching the FFmpeg `flags` option.
  final String id;

  static DeliveryScaleFlags fromId(String id) {
    for (final value in DeliveryScaleFlags.values) {
      if (value.id == id) return value;
    }
    throw ArgumentError.value(id, 'flags', 'unknown delivery scale flags');
  }

  static DeliveryScaleFlags fromJson(Object? json) {
    if (json is! String) {
      throw ArgumentError.value(json, 'flags', 'must be a string');
    }
    return fromId(json);
  }

  String toJson() => id;
}

/// Catalogued delivery even-scale grades.
///
/// Identifiers are stable snake_case wire keys matching Increment
/// 33.02 and the Phase 33 plan.
enum DeliveryScalePreset {
  /// Stretch to 640×360 with `flags=lanczos` when the caller
  /// omits a target size. E2E apply fixture for the 320×180
  /// source board.
  scale640x360(
    'scale_640x360',
    'Scale 640x360',
    '交付缩放 640×360',
    640,
    360,
    DeliveryScaleFlags.lanczos,
  ),

  /// Stretch to 1920×1080 with `flags=lanczos` when the caller
  /// omits a target size. Workbench default suggestion.
  scale1920x1080(
    'scale_1920x1080',
    'Scale 1920x1080',
    '交付缩放 1920×1080',
    1920,
    1080,
    DeliveryScaleFlags.lanczos,
  ),

  /// Echo the legal even target and source-size summary only;
  /// empty filter graph. Does not invent a target size or flags.
  reportOnly('report_only', 'Report Only', '仅回显交付缩放摘要', null, null, null);

  const DeliveryScalePreset(
    this.id,
    this.nameEn,
    this.nameZh,
    this.defaultWidth,
    this.defaultHeight,
    this.flags,
  );

  /// Stable wire name, e.g. `scale_640x360`.
  final String id;

  /// Short English display name.
  final String nameEn;

  /// Short Chinese display name.
  final String nameZh;

  /// Catalogued target width, or `null` for [reportOnly].
  final int? defaultWidth;

  /// Catalogued target height, or `null` for [reportOnly].
  final int? defaultHeight;

  /// Catalogued libswscale flags, or `null` for [reportOnly].
  final DeliveryScaleFlags? flags;

  /// All catalogued presets, in declaration order.
  static const List<DeliveryScalePreset> catalog = <DeliveryScalePreset>[
    DeliveryScalePreset.scale640x360,
    DeliveryScalePreset.scale1920x1080,
    DeliveryScalePreset.reportOnly,
  ];

  /// Workbench default suggestion (Phase 33 plan §33.02).
  static const DeliveryScalePreset workbenchDefault =
      DeliveryScalePreset.scale1920x1080;

  /// Look up a catalogued preset by its stable [id].
  static DeliveryScalePreset fromId(String id) {
    for (final value in DeliveryScalePreset.values) {
      if (value.id == id) return value;
    }
    throw ArgumentError.value(id, 'preset', 'unknown delivery scale preset');
  }

  static DeliveryScalePreset fromJson(Object? json) {
    if (json is! String) {
      throw ArgumentError.value(json, 'preset', 'must be a string');
    }
    return fromId(json);
  }

  String toJson() => id;

  /// Whether this preset emits a `scale` + `setsar=1` filter graph.
  bool get emitsScaleGraph => this != DeliveryScalePreset.reportOnly;

  /// Whether catalogued size defaults apply when the request
  /// omits an explicit target.
  bool get suppliesScaleDefaults => this != DeliveryScalePreset.reportOnly;
}

/// Resolved, validated parameters for one [DeliveryScalePreset].
final class DeliveryScaleConfig {
  factory DeliveryScaleConfig({
    required DeliveryScalePreset preset,
    int? defaultWidth,
    int? defaultHeight,
    DeliveryScaleFlags? flags,
  }) {
    if (preset.suppliesScaleDefaults) {
      if (defaultWidth == null || defaultHeight == null) {
        throw ArgumentError(
          'an emitting scale preset must include a default even target size',
        );
      }
      if (flags == null) {
        throw ArgumentError(
          'an emitting scale preset must include libswscale flags',
        );
      }
      if (!deliveryScaleIsLegalEvenDimension(defaultWidth) ||
          !deliveryScaleIsLegalEvenDimension(defaultHeight)) {
        throw ArgumentError(
          'an emitting scale preset default size must be a legal even target',
        );
      }
    } else if (defaultWidth != null || defaultHeight != null || flags != null) {
      throw ArgumentError(
        'report_only must not invent a default scale target or flags',
      );
    }
    if (defaultWidth != null) {
      deliveryScaleRequireSafeInt(defaultWidth, 'defaultWidth');
    }
    if (defaultHeight != null) {
      deliveryScaleRequireSafeInt(defaultHeight, 'defaultHeight');
    }
    return DeliveryScaleConfig._(
      preset: preset,
      defaultWidth: defaultWidth,
      defaultHeight: defaultHeight,
      flags: flags,
    );
  }

  const DeliveryScaleConfig._({
    required this.preset,
    required this.defaultWidth,
    required this.defaultHeight,
    required this.flags,
  });

  /// Catalogued defaults for [preset].
  factory DeliveryScaleConfig.fromPreset(DeliveryScalePreset preset) {
    return DeliveryScaleConfig(
      preset: preset,
      defaultWidth: preset.defaultWidth,
      defaultHeight: preset.defaultHeight,
      flags: preset.flags,
    );
  }

  factory DeliveryScaleConfig.fromJson(Map<String, Object?> json) {
    final preset = DeliveryScalePreset.fromJson(json['preset']);
    final flagsJson = deliveryScaleOptionalJsonString(json, 'flags');
    return DeliveryScaleConfig(
      preset: preset,
      defaultWidth: deliveryScaleOptionalJsonInt(json, 'defaultWidth'),
      defaultHeight: deliveryScaleOptionalJsonInt(json, 'defaultHeight'),
      flags: flagsJson == null ? null : DeliveryScaleFlags.fromId(flagsJson),
    );
  }

  final DeliveryScalePreset preset;

  /// Catalogued target width, or `null` for report_only.
  final int? defaultWidth;

  /// Catalogued target height, or `null` for report_only.
  final int? defaultHeight;

  /// Catalogued flags, or `null` for report_only.
  final DeliveryScaleFlags? flags;

  Map<String, Object?> toJson() => <String, Object?>{
    if (defaultHeight != null) 'defaultHeight': defaultHeight,
    if (defaultWidth != null) 'defaultWidth': defaultWidth,
    if (flags != null) 'flags': flags!.toJson(),
    'preset': preset.toJson(),
  };

  String toCanonicalJsonString() => deliveryScaleEncodeCanonicalJson(toJson());

  @override
  bool operator ==(Object other) =>
      other is DeliveryScaleConfig &&
      other.preset == preset &&
      other.defaultWidth == defaultWidth &&
      other.defaultHeight == defaultHeight &&
      other.flags == flags;

  @override
  int get hashCode => Object.hash(preset, defaultWidth, defaultHeight, flags);
}
