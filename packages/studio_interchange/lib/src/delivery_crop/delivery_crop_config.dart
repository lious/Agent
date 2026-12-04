/// Built-in delivery even-crop presets and resolved planner
/// configuration. Web-safe: no dart:io.
///
/// This module only plans a delivery `crop` filter graph from a
/// caller-declared even target size and optional origin (or a
/// catalogued apply-preset size and origin). It does not invent a
/// target size or auto-fit a delivery platform.
///
/// Apply-preset defaults use the locked sizes from Phase 34 plan
/// §34.02: `crop_160x90` is a 160×90 window whose origin is
/// computed as integer-literal center when omitted, and
/// `crop_160x90_topleft` is a 160×90 window at `x=0,y=0`.
/// [DeliveryCropPreset.reportOnly] does not invent a target.
/// The workbench default suggestion is
/// [DeliveryCropPreset.crop160x90].
library;

import 'delivery_crop_json.dart';

/// Catalogued delivery even-crop grades.
///
/// Identifiers are stable snake_case wire keys matching Increment
/// 34.02 and the Phase 34 plan.
enum DeliveryCropPreset {
  /// Crop a centered 160×90 window when the caller omits a target
  /// size. On a 320×180 source the center is `x=80,y=45`.
  /// Workbench default suggestion.
  crop160x90(
    'crop_160x90',
    'Crop 160x90',
    '交付裁切 160×90 居中',
    160,
    90,
    null,
    null,
  ),

  /// Crop a 160×90 window at the top-left origin `x=0,y=0` when
  /// the caller omits a target size or origin.
  crop160x90Topleft(
    'crop_160x90_topleft',
    'Crop 160x90 Top-left',
    '交付裁切 160×90 左上',
    160,
    90,
    0,
    0,
  ),

  /// Echo the legal even target, origin, and source-size summary
  /// only; empty filter graph. Does not invent a target size or
  /// origin.
  reportOnly('report_only', 'Report Only', '仅回显交付裁切摘要', null, null, null, null);

  const DeliveryCropPreset(
    this.id,
    this.nameEn,
    this.nameZh,
    this.defaultWidth,
    this.defaultHeight,
    this.defaultX,
    this.defaultY,
  );

  /// Stable wire name, e.g. `crop_160x90`.
  final String id;

  /// Short English display name.
  final String nameEn;

  /// Short Chinese display name.
  final String nameZh;

  /// Catalogued target width, or `null` for [reportOnly].
  final int? defaultWidth;

  /// Catalogued target height, or `null` for [reportOnly].
  final int? defaultHeight;

  /// Catalogued origin x, or `null` when the planner should
  /// compute the integer-literal center (or for [reportOnly]).
  final int? defaultX;

  /// Catalogued origin y, or `null` when the planner should
  /// compute the integer-literal center (or for [reportOnly]).
  final int? defaultY;

  /// All catalogued presets, in declaration order.
  static const List<DeliveryCropPreset> catalog = <DeliveryCropPreset>[
    DeliveryCropPreset.crop160x90,
    DeliveryCropPreset.crop160x90Topleft,
    DeliveryCropPreset.reportOnly,
  ];

  /// Workbench default suggestion (Phase 34 plan §34.02).
  static const DeliveryCropPreset workbenchDefault =
      DeliveryCropPreset.crop160x90;

  /// Look up a catalogued preset by its stable [id].
  static DeliveryCropPreset fromId(String id) {
    for (final value in DeliveryCropPreset.values) {
      if (value.id == id) return value;
    }
    throw ArgumentError.value(id, 'preset', 'unknown delivery crop preset');
  }

  static DeliveryCropPreset fromJson(Object? json) {
    if (json is! String) {
      throw ArgumentError.value(json, 'preset', 'must be a string');
    }
    return fromId(json);
  }

  String toJson() => id;

  /// Whether this preset emits a `crop` filter graph.
  bool get emitsCropGraph => this != DeliveryCropPreset.reportOnly;

  /// Whether catalogued size defaults apply when the request
  /// omits an explicit target.
  bool get suppliesCropDefaults => this != DeliveryCropPreset.reportOnly;

  /// Whether catalogued origin defaults apply when the request
  /// omits an explicit origin.
  bool get suppliesOriginDefaults => defaultX != null && defaultY != null;
}

/// Resolved, validated parameters for one [DeliveryCropPreset].
final class DeliveryCropConfig {
  factory DeliveryCropConfig({
    required DeliveryCropPreset preset,
    int? defaultWidth,
    int? defaultHeight,
    int? defaultX,
    int? defaultY,
  }) {
    if (preset.suppliesCropDefaults) {
      if (defaultWidth == null || defaultHeight == null) {
        throw ArgumentError(
          'an emitting crop preset must include a default even target size',
        );
      }
      if (!deliveryCropIsLegalEvenDimension(defaultWidth) ||
          !deliveryCropIsLegalEvenDimension(defaultHeight)) {
        throw ArgumentError(
          'an emitting crop preset default size must be a legal even target',
        );
      }
    } else if (defaultWidth != null ||
        defaultHeight != null ||
        defaultX != null ||
        defaultY != null) {
      throw ArgumentError(
        'report_only must not invent a default crop target or origin',
      );
    }
    if ((defaultX == null) != (defaultY == null)) {
      throw ArgumentError(
        'a crop preset origin must include both defaultX and defaultY, or neither',
      );
    }
    if (defaultWidth != null) {
      deliveryCropRequireSafeInt(defaultWidth, 'defaultWidth');
    }
    if (defaultHeight != null) {
      deliveryCropRequireSafeInt(defaultHeight, 'defaultHeight');
    }
    if (defaultX != null) {
      deliveryCropRequireSafeNonNegativeInt(defaultX, 'defaultX');
    }
    if (defaultY != null) {
      deliveryCropRequireSafeNonNegativeInt(defaultY, 'defaultY');
    }
    return DeliveryCropConfig._(
      preset: preset,
      defaultWidth: defaultWidth,
      defaultHeight: defaultHeight,
      defaultX: defaultX,
      defaultY: defaultY,
    );
  }

  const DeliveryCropConfig._({
    required this.preset,
    required this.defaultWidth,
    required this.defaultHeight,
    required this.defaultX,
    required this.defaultY,
  });

  /// Catalogued defaults for [preset].
  factory DeliveryCropConfig.fromPreset(DeliveryCropPreset preset) {
    return DeliveryCropConfig(
      preset: preset,
      defaultWidth: preset.defaultWidth,
      defaultHeight: preset.defaultHeight,
      defaultX: preset.defaultX,
      defaultY: preset.defaultY,
    );
  }

  factory DeliveryCropConfig.fromJson(Map<String, Object?> json) {
    final preset = DeliveryCropPreset.fromJson(json['preset']);
    return DeliveryCropConfig(
      preset: preset,
      defaultWidth: deliveryCropOptionalJsonInt(json, 'defaultWidth'),
      defaultHeight: deliveryCropOptionalJsonInt(json, 'defaultHeight'),
      defaultX: deliveryCropOptionalJsonInt(json, 'defaultX'),
      defaultY: deliveryCropOptionalJsonInt(json, 'defaultY'),
    );
  }

  final DeliveryCropPreset preset;

  /// Catalogued target width, or `null` for report_only.
  final int? defaultWidth;

  /// Catalogued target height, or `null` for report_only.
  final int? defaultHeight;

  /// Catalogued origin x, or `null` when center is computed.
  final int? defaultX;

  /// Catalogued origin y, or `null` when center is computed.
  final int? defaultY;

  Map<String, Object?> toJson() => <String, Object?>{
    if (defaultHeight != null) 'defaultHeight': defaultHeight,
    if (defaultWidth != null) 'defaultWidth': defaultWidth,
    if (defaultX != null) 'defaultX': defaultX,
    if (defaultY != null) 'defaultY': defaultY,
    'preset': preset.toJson(),
  };

  String toCanonicalJsonString() => deliveryCropEncodeCanonicalJson(toJson());

  @override
  bool operator ==(Object other) =>
      other is DeliveryCropConfig &&
      other.preset == preset &&
      other.defaultWidth == defaultWidth &&
      other.defaultHeight == defaultHeight &&
      other.defaultX == defaultX &&
      other.defaultY == defaultY;

  @override
  int get hashCode =>
      Object.hash(preset, defaultWidth, defaultHeight, defaultX, defaultY);
}
