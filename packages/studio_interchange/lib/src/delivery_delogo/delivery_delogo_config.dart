/// Built-in delivery delogo presets and resolved planner
/// configuration. Web-safe: no dart:io.
///
/// This module only plans a delivery `delogo` filter graph from a
/// caller-declared rectangle (or a catalogued fixture rectangle).
/// It does not analyze frames, invent logo detection, or read a
/// cover bitmap.
///
/// Apply-preset defaults use the documented 31.02 fixture
/// rectangle `x=20,y=20,w=40,h=24` (Phase 31 plan §2, 320×180
/// board). [DeliveryDelogoPreset.delogoExact] emits that source
/// rectangle as-is. [DeliveryDelogoPreset.delogoPadded2] and
/// [DeliveryDelogoPreset.delogoPadded4] expand a legal source
/// rectangle by 2 or 4 px on all four sides and then clamp the
/// expanded rectangle to the frame. [DeliveryDelogoPreset.reportOnly]
/// does not invent a fixture rectangle.
library;

import 'delivery_delogo_json.dart';

/// Catalogued delivery delogo grades.
///
/// Identifiers are stable snake_case wire keys matching Increment
/// 31.02 and the Phase 31 plan.
enum DeliveryDelogoPreset {
  /// Emit the caller (or fixture) rectangle as-is after legality
  /// checks. No padding.
  delogoExact(
    'delogo_exact',
    'Delogo Exact',
    '交付去标（原样矩形）',
    0,
    deliveryDelogoFixtureX,
    deliveryDelogoFixtureY,
    deliveryDelogoFixtureW,
    deliveryDelogoFixtureH,
  ),

  /// Expand a legal source rectangle by 2 px on all four sides,
  /// then clamp the expanded rectangle to the frame. Expansion
  /// overflow is clamped, not rejected.
  delogoPadded2(
    'delogo_padded_2',
    'Delogo Padded 2px',
    '交付去标（四周扩展 2 px 后夹紧）',
    deliveryDelogoPadPx2,
    deliveryDelogoFixtureX,
    deliveryDelogoFixtureY,
    deliveryDelogoFixtureW,
    deliveryDelogoFixtureH,
  ),

  /// Expand a legal source rectangle by 4 px on all four sides,
  /// then clamp the expanded rectangle to the frame. Expansion
  /// overflow is clamped, not rejected.
  delogoPadded4(
    'delogo_padded_4',
    'Delogo Padded 4px',
    '交付去标（四周扩展 4 px 后夹紧）',
    deliveryDelogoPadPx4,
    deliveryDelogoFixtureX,
    deliveryDelogoFixtureY,
    deliveryDelogoFixtureW,
    deliveryDelogoFixtureH,
  ),

  /// Echo the legal rectangle and source-size summary only;
  /// empty filter graph. Does not invent a fixture rectangle.
  reportOnly(
    'report_only',
    'Report Only',
    '仅回显去标摘要',
    0,
    null,
    null,
    null,
    null,
  );

  const DeliveryDelogoPreset(
    this.id,
    this.nameEn,
    this.nameZh,
    this.padPx,
    this.defaultX,
    this.defaultY,
    this.defaultW,
    this.defaultH,
  );

  /// Stable wire name, e.g. `delogo_exact`.
  final String id;

  /// Short English display name.
  final String nameEn;

  /// Short Chinese display name.
  final String nameZh;

  /// Pixels to add on every side of a legal source rectangle
  /// before clamping to the frame. Always `0` for [delogoExact]
  /// and [reportOnly].
  final int padPx;

  /// Catalogued fixture `x`, or `null` for [reportOnly].
  final int? defaultX;

  /// Catalogued fixture `y`, or `null` for [reportOnly].
  final int? defaultY;

  /// Catalogued fixture `w`, or `null` for [reportOnly].
  final int? defaultW;

  /// Catalogued fixture `h`, or `null` for [reportOnly].
  final int? defaultH;

  /// All four catalogued presets, in declaration order.
  static const List<DeliveryDelogoPreset> catalog = <DeliveryDelogoPreset>[
    DeliveryDelogoPreset.delogoExact,
    DeliveryDelogoPreset.delogoPadded2,
    DeliveryDelogoPreset.delogoPadded4,
    DeliveryDelogoPreset.reportOnly,
  ];

  /// Look up a catalogued preset by its stable [id].
  static DeliveryDelogoPreset fromId(String id) {
    for (final value in DeliveryDelogoPreset.values) {
      if (value.id == id) return value;
    }
    throw ArgumentError.value(id, 'preset', 'unknown delivery delogo preset');
  }

  static DeliveryDelogoPreset fromJson(Object? json) {
    if (json is! String) {
      throw ArgumentError.value(json, 'preset', 'must be a string');
    }
    return fromId(json);
  }

  String toJson() => id;

  /// Whether this preset emits a `delogo` filter graph.
  bool get emitsDelogoGraph => this != DeliveryDelogoPreset.reportOnly;

  /// Whether catalogued fixture defaults apply when the request
  /// omits an explicit rectangle.
  bool get suppliesDelogoDefaults => this != DeliveryDelogoPreset.reportOnly;
}

/// Resolved, validated parameters for one [DeliveryDelogoPreset].
final class DeliveryDelogoConfig {
  factory DeliveryDelogoConfig({
    required DeliveryDelogoPreset preset,
    int? defaultX,
    int? defaultY,
    int? defaultW,
    int? defaultH,
    int padPx = 0,
  }) {
    deliveryDelogoRequireSafeNonNegativeInt(padPx, 'padPx');
    if (preset.suppliesDelogoDefaults) {
      if (defaultX == null ||
          defaultY == null ||
          defaultW == null ||
          defaultH == null) {
        throw ArgumentError(
          'an emitting delogo preset must include a default fixture '
          'rectangle',
        );
      }
    } else if (defaultX != null ||
        defaultY != null ||
        defaultW != null ||
        defaultH != null) {
      throw ArgumentError(
        'report_only must not invent a default delogo rectangle',
      );
    } else if (padPx != 0) {
      throw ArgumentError('report_only must not invent delogo padding');
    }
    if (defaultX != null) {
      deliveryDelogoRequireSafeInt(defaultX, 'defaultX');
    }
    if (defaultY != null) {
      deliveryDelogoRequireSafeInt(defaultY, 'defaultY');
    }
    if (defaultW != null) {
      deliveryDelogoRequireSafeInt(defaultW, 'defaultW');
    }
    if (defaultH != null) {
      deliveryDelogoRequireSafeInt(defaultH, 'defaultH');
    }
    return DeliveryDelogoConfig._(
      preset: preset,
      defaultX: defaultX,
      defaultY: defaultY,
      defaultW: defaultW,
      defaultH: defaultH,
      padPx: padPx,
    );
  }

  const DeliveryDelogoConfig._({
    required this.preset,
    required this.defaultX,
    required this.defaultY,
    required this.defaultW,
    required this.defaultH,
    required this.padPx,
  });

  /// Catalogued defaults for [preset].
  factory DeliveryDelogoConfig.fromPreset(DeliveryDelogoPreset preset) {
    return DeliveryDelogoConfig(
      preset: preset,
      defaultX: preset.defaultX,
      defaultY: preset.defaultY,
      defaultW: preset.defaultW,
      defaultH: preset.defaultH,
      padPx: preset.padPx,
    );
  }

  factory DeliveryDelogoConfig.fromJson(Map<String, Object?> json) {
    final preset = DeliveryDelogoPreset.fromJson(json['preset']);
    return DeliveryDelogoConfig(
      preset: preset,
      defaultX: deliveryDelogoOptionalJsonInt(json, 'defaultX'),
      defaultY: deliveryDelogoOptionalJsonInt(json, 'defaultY'),
      defaultW: deliveryDelogoOptionalJsonInt(json, 'defaultW'),
      defaultH: deliveryDelogoOptionalJsonInt(json, 'defaultH'),
      padPx: deliveryDelogoOptionalJsonInt(json, 'padPx') ?? 0,
    );
  }

  final DeliveryDelogoPreset preset;

  /// Catalogued fixture `x`, or `null` for report_only.
  final int? defaultX;

  /// Catalogued fixture `y`, or `null` for report_only.
  final int? defaultY;

  /// Catalogued fixture `w`, or `null` for report_only.
  final int? defaultW;

  /// Catalogued fixture `h`, or `null` for report_only.
  final int? defaultH;

  /// Pixels of padding applied on all four sides before clamp.
  final int padPx;

  Map<String, Object?> toJson() => <String, Object?>{
    if (defaultH != null) 'defaultH': defaultH,
    if (defaultW != null) 'defaultW': defaultW,
    if (defaultX != null) 'defaultX': defaultX,
    if (defaultY != null) 'defaultY': defaultY,
    'padPx': padPx,
    'preset': preset.toJson(),
  };

  String toCanonicalJsonString() => deliveryDelogoEncodeCanonicalJson(toJson());

  @override
  bool operator ==(Object other) =>
      other is DeliveryDelogoConfig &&
      other.preset == preset &&
      other.defaultX == defaultX &&
      other.defaultY == defaultY &&
      other.defaultW == defaultW &&
      other.defaultH == defaultH &&
      other.padPx == padPx;

  @override
  int get hashCode =>
      Object.hash(preset, defaultX, defaultY, defaultW, defaultH, padPx);
}
