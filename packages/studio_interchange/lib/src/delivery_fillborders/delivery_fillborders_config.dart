/// Built-in delivery fillborders presets and resolved planner
/// configuration. Web-safe: no dart:io.
///
/// This module only plans a delivery `fillborders` filter graph
/// from caller-declared border widths (or a catalogued fixture
/// width). It does not analyze frames or invent dirty-edge /
/// overscan detection.
///
/// Apply-preset defaults use the documented 32.02 fixture width
/// `left=right=top=bottom=8` (Phase 32 plan §2, 320×180 board).
/// [DeliveryFillbordersPreset.reportOnly] does not invent a
/// fixture width.
library;

import 'delivery_fillborders_json.dart';

/// Catalogued `fillborders` modes emitted by this increment.
///
/// FFmpeg 7.1.5 also supports `reflect`, `wrap`, `fade`, and
/// `margins`; those modes are intentionally not included here.
enum DeliveryFillbordersMode {
  /// Repeat the nearest interior pixel outward.
  smear('smear'),

  /// Mirror interior pixels across the fill edge.
  mirror('mirror'),

  /// Fill the border with a solid color (this increment always
  /// writes `color=black`).
  fixed('fixed');

  const DeliveryFillbordersMode(this.id);

  /// Stable wire name matching the FFmpeg `mode` option.
  final String id;

  static DeliveryFillbordersMode fromId(String id) {
    for (final value in DeliveryFillbordersMode.values) {
      if (value.id == id) return value;
    }
    throw ArgumentError.value(id, 'mode', 'unknown delivery fillborders mode');
  }

  static DeliveryFillbordersMode fromJson(Object? json) {
    if (json is! String) {
      throw ArgumentError.value(json, 'mode', 'must be a string');
    }
    return fromId(json);
  }

  String toJson() => id;

  /// Whether this mode must write an explicit `color=` option.
  bool get writesColor => this == DeliveryFillbordersMode.fixed;
}

/// Catalogued delivery fillborders grades.
///
/// Identifiers are stable snake_case wire keys matching Increment
/// 32.02 and the Phase 32 plan.
enum DeliveryFillbordersPreset {
  /// Fill with `mode=smear` and the fixture 8 px width when the
  /// caller omits all four sides.
  fillSmear(
    'fill_smear',
    'Fill Smear',
    '交付边缘填补（smear）',
    DeliveryFillbordersMode.smear,
    null,
    deliveryFillbordersFixtureWidth,
    deliveryFillbordersFixtureWidth,
    deliveryFillbordersFixtureWidth,
    deliveryFillbordersFixtureWidth,
  ),

  /// Fill with `mode=mirror` and the fixture 8 px width when the
  /// caller omits all four sides.
  fillMirror(
    'fill_mirror',
    'Fill Mirror',
    '交付边缘填补（mirror）',
    DeliveryFillbordersMode.mirror,
    null,
    deliveryFillbordersFixtureWidth,
    deliveryFillbordersFixtureWidth,
    deliveryFillbordersFixtureWidth,
    deliveryFillbordersFixtureWidth,
  ),

  /// Fill with `mode=fixed:color=black` and the fixture 8 px
  /// width when the caller omits all four sides.
  fillFixedBlack(
    'fill_fixed_black',
    'Fill Fixed Black',
    '交付边缘填补（fixed 黑色）',
    DeliveryFillbordersMode.fixed,
    deliveryFillbordersFixedColor,
    deliveryFillbordersFixtureWidth,
    deliveryFillbordersFixtureWidth,
    deliveryFillbordersFixtureWidth,
    deliveryFillbordersFixtureWidth,
  ),

  /// Echo the legal four sides and source-size summary only;
  /// empty filter graph. Does not invent a fixture width or mode.
  reportOnly(
    'report_only',
    'Report Only',
    '仅回显边缘填补摘要',
    null,
    null,
    null,
    null,
    null,
    null,
  );

  const DeliveryFillbordersPreset(
    this.id,
    this.nameEn,
    this.nameZh,
    this.mode,
    this.color,
    this.defaultLeft,
    this.defaultRight,
    this.defaultTop,
    this.defaultBottom,
  );

  /// Stable wire name, e.g. `fill_smear`.
  final String id;

  /// Short English display name.
  final String nameEn;

  /// Short Chinese display name.
  final String nameZh;

  /// Catalogued fill mode, or `null` for [reportOnly].
  final DeliveryFillbordersMode? mode;

  /// Catalogued `color` option, or `null` when the mode does not
  /// write `color`.
  final String? color;

  /// Catalogued fixture `left`, or `null` for [reportOnly].
  final int? defaultLeft;

  /// Catalogued fixture `right`, or `null` for [reportOnly].
  final int? defaultRight;

  /// Catalogued fixture `top`, or `null` for [reportOnly].
  final int? defaultTop;

  /// Catalogued fixture `bottom`, or `null` for [reportOnly].
  final int? defaultBottom;

  /// All four catalogued presets, in declaration order.
  static const List<DeliveryFillbordersPreset> catalog =
      <DeliveryFillbordersPreset>[
        DeliveryFillbordersPreset.fillSmear,
        DeliveryFillbordersPreset.fillMirror,
        DeliveryFillbordersPreset.fillFixedBlack,
        DeliveryFillbordersPreset.reportOnly,
      ];

  /// Look up a catalogued preset by its stable [id].
  static DeliveryFillbordersPreset fromId(String id) {
    for (final value in DeliveryFillbordersPreset.values) {
      if (value.id == id) return value;
    }
    throw ArgumentError.value(
      id,
      'preset',
      'unknown delivery fillborders preset',
    );
  }

  static DeliveryFillbordersPreset fromJson(Object? json) {
    if (json is! String) {
      throw ArgumentError.value(json, 'preset', 'must be a string');
    }
    return fromId(json);
  }

  String toJson() => id;

  /// Whether this preset emits a `fillborders` filter graph.
  bool get emitsFillbordersGraph =>
      this != DeliveryFillbordersPreset.reportOnly;

  /// Whether catalogued fixture defaults apply when the request
  /// omits an explicit border.
  bool get suppliesFillbordersDefaults =>
      this != DeliveryFillbordersPreset.reportOnly;
}

/// Resolved, validated parameters for one [DeliveryFillbordersPreset].
final class DeliveryFillbordersConfig {
  factory DeliveryFillbordersConfig({
    required DeliveryFillbordersPreset preset,
    DeliveryFillbordersMode? mode,
    String? color,
    int? defaultLeft,
    int? defaultRight,
    int? defaultTop,
    int? defaultBottom,
  }) {
    if (preset.suppliesFillbordersDefaults) {
      if (mode == null) {
        throw ArgumentError(
          'an emitting fillborders preset must include a mode',
        );
      }
      if (defaultLeft == null ||
          defaultRight == null ||
          defaultTop == null ||
          defaultBottom == null) {
        throw ArgumentError(
          'an emitting fillborders preset must include a default '
          'fixture border width',
        );
      }
      if (mode.writesColor) {
        if (color == null || color.isEmpty) {
          throw ArgumentError(
            'a fixed fillborders preset must include an explicit color',
          );
        }
      } else if (color != null) {
        throw ArgumentError(
          'smear and mirror presets must not invent a fill color',
        );
      }
    } else if (mode != null ||
        color != null ||
        defaultLeft != null ||
        defaultRight != null ||
        defaultTop != null ||
        defaultBottom != null) {
      throw ArgumentError(
        'report_only must not invent a default fillborders width, '
        'mode, or color',
      );
    }
    if (defaultLeft != null) {
      deliveryFillbordersRequireSafeInt(defaultLeft, 'defaultLeft');
    }
    if (defaultRight != null) {
      deliveryFillbordersRequireSafeInt(defaultRight, 'defaultRight');
    }
    if (defaultTop != null) {
      deliveryFillbordersRequireSafeInt(defaultTop, 'defaultTop');
    }
    if (defaultBottom != null) {
      deliveryFillbordersRequireSafeInt(defaultBottom, 'defaultBottom');
    }
    if (color != null) {
      deliveryFillbordersRequireNonEmptyString(color, 'color');
    }
    return DeliveryFillbordersConfig._(
      preset: preset,
      mode: mode,
      color: color,
      defaultLeft: defaultLeft,
      defaultRight: defaultRight,
      defaultTop: defaultTop,
      defaultBottom: defaultBottom,
    );
  }

  const DeliveryFillbordersConfig._({
    required this.preset,
    required this.mode,
    required this.color,
    required this.defaultLeft,
    required this.defaultRight,
    required this.defaultTop,
    required this.defaultBottom,
  });

  /// Catalogued defaults for [preset].
  factory DeliveryFillbordersConfig.fromPreset(
    DeliveryFillbordersPreset preset,
  ) {
    return DeliveryFillbordersConfig(
      preset: preset,
      mode: preset.mode,
      color: preset.color,
      defaultLeft: preset.defaultLeft,
      defaultRight: preset.defaultRight,
      defaultTop: preset.defaultTop,
      defaultBottom: preset.defaultBottom,
    );
  }

  factory DeliveryFillbordersConfig.fromJson(Map<String, Object?> json) {
    final preset = DeliveryFillbordersPreset.fromJson(json['preset']);
    final modeJson = deliveryFillbordersOptionalJsonString(json, 'mode');
    return DeliveryFillbordersConfig(
      preset: preset,
      mode: modeJson == null ? null : DeliveryFillbordersMode.fromId(modeJson),
      color: deliveryFillbordersOptionalJsonString(json, 'color'),
      defaultLeft: deliveryFillbordersOptionalJsonInt(json, 'defaultLeft'),
      defaultRight: deliveryFillbordersOptionalJsonInt(json, 'defaultRight'),
      defaultTop: deliveryFillbordersOptionalJsonInt(json, 'defaultTop'),
      defaultBottom: deliveryFillbordersOptionalJsonInt(json, 'defaultBottom'),
    );
  }

  final DeliveryFillbordersPreset preset;

  /// Catalogued fill mode, or `null` for report_only.
  final DeliveryFillbordersMode? mode;

  /// Catalogued `color`, or `null` when the mode does not write it.
  final String? color;

  /// Catalogued fixture `left`, or `null` for report_only.
  final int? defaultLeft;

  /// Catalogued fixture `right`, or `null` for report_only.
  final int? defaultRight;

  /// Catalogued fixture `top`, or `null` for report_only.
  final int? defaultTop;

  /// Catalogued fixture `bottom`, or `null` for report_only.
  final int? defaultBottom;

  Map<String, Object?> toJson() => <String, Object?>{
    if (color != null) 'color': color,
    if (defaultBottom != null) 'defaultBottom': defaultBottom,
    if (defaultLeft != null) 'defaultLeft': defaultLeft,
    if (defaultRight != null) 'defaultRight': defaultRight,
    if (defaultTop != null) 'defaultTop': defaultTop,
    if (mode != null) 'mode': mode!.toJson(),
    'preset': preset.toJson(),
  };

  String toCanonicalJsonString() =>
      deliveryFillbordersEncodeCanonicalJson(toJson());

  @override
  bool operator ==(Object other) =>
      other is DeliveryFillbordersConfig &&
      other.preset == preset &&
      other.mode == mode &&
      other.color == color &&
      other.defaultLeft == defaultLeft &&
      other.defaultRight == defaultRight &&
      other.defaultTop == defaultTop &&
      other.defaultBottom == defaultBottom;

  @override
  int get hashCode => Object.hash(
    preset,
    mode,
    color,
    defaultLeft,
    defaultRight,
    defaultTop,
    defaultBottom,
  );
}
