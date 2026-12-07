/// Built-in delivery black-frame pad presets and resolved planner
/// configuration. Web-safe: no dart:io.
///
/// This module only plans a delivery `tpad` filter graph from a
/// caller-declared positive `stop_duration` (seconds) and pad color
/// (or a catalogued apply-preset duration and color). It does not
/// invent a pad duration, emit `stop_mode=clone`, or modify
/// freeze_hold.
///
/// Apply-preset defaults use the locked durations from Phase 35
/// plan §35.02: `pad_black_1s` is a 1.0 s black tail pad and
/// `pad_black_2s` is a 2.0 s black tail pad.
/// [DeliveryBlackPadPreset.reportOnly] does not invent a pad.
/// The workbench default suggestion is
/// [DeliveryBlackPadPreset.padBlack1s].
library;

import 'delivery_black_pad_json.dart';

/// Catalogued delivery black-frame pad grades.
///
/// Identifiers are stable snake_case wire keys matching Increment
/// 35.02 and the Phase 35 plan.
enum DeliveryBlackPadPreset {
  /// Pad a 1.0 s black tail when the caller omits an explicit
  /// `stop_duration`. Workbench default suggestion.
  padBlack1s(
    'pad_black_1s',
    'Pad Black 1s',
    '交付黑帧垫长 1 秒',
    1.0,
    deliveryBlackPadDefaultColor,
  ),

  /// Pad a 2.0 s black tail when the caller omits an explicit
  /// `stop_duration`.
  padBlack2s(
    'pad_black_2s',
    'Pad Black 2s',
    '交付黑帧垫长 2 秒',
    2.0,
    deliveryBlackPadDefaultColor,
  ),

  /// Echo the already-declared stop_duration / color and source
  /// duration only; empty filter graph. Does not invent a pad.
  reportOnly(
    'report_only',
    'Report Only',
    '仅回显交付黑帧垫长摘要',
    null,
    null,
  );

  const DeliveryBlackPadPreset(
    this.id,
    this.nameEn,
    this.nameZh,
    this.defaultStopDuration,
    this.defaultColor,
  );

  /// Stable wire name, e.g. `pad_black_1s`.
  final String id;

  /// Short English display name.
  final String nameEn;

  /// Short Chinese display name.
  final String nameZh;

  /// Catalogued `stop_duration` in seconds, or `null` for
  /// [reportOnly].
  final double? defaultStopDuration;

  /// Catalogued pad color, or `null` for [reportOnly].
  final String? defaultColor;

  /// All catalogued presets, in declaration order.
  static const List<DeliveryBlackPadPreset> catalog =
      <DeliveryBlackPadPreset>[
    DeliveryBlackPadPreset.padBlack1s,
    DeliveryBlackPadPreset.padBlack2s,
    DeliveryBlackPadPreset.reportOnly,
  ];

  /// Workbench default suggestion (Phase 35 plan §35.02).
  static const DeliveryBlackPadPreset workbenchDefault =
      DeliveryBlackPadPreset.padBlack1s;

  /// Look up a catalogued preset by its stable [id].
  static DeliveryBlackPadPreset fromId(String id) {
    for (final value in DeliveryBlackPadPreset.values) {
      if (value.id == id) return value;
    }
    throw ArgumentError.value(
      id,
      'preset',
      'unknown delivery black pad preset',
    );
  }

  static DeliveryBlackPadPreset fromJson(Object? json) {
    if (json is! String) {
      throw ArgumentError.value(json, 'preset', 'must be a string');
    }
    return fromId(json);
  }

  String toJson() => id;

  /// Whether this preset emits a `tpad` filter graph.
  bool get emitsBlackPadGraph => this != DeliveryBlackPadPreset.reportOnly;

  /// Whether catalogued duration / color defaults apply when the
  /// request omits an explicit pad.
  bool get suppliesBlackPadDefaults =>
      this != DeliveryBlackPadPreset.reportOnly;
}

/// Resolved, validated parameters for one [DeliveryBlackPadPreset].
final class DeliveryBlackPadConfig {
  factory DeliveryBlackPadConfig({
    required DeliveryBlackPadPreset preset,
    double? defaultStopDuration,
    String? defaultColor,
  }) {
    if (preset.suppliesBlackPadDefaults) {
      if (defaultStopDuration == null ||
          !deliveryBlackPadIsLegalStopDuration(defaultStopDuration)) {
        throw ArgumentError(
          'an emitting black pad preset must include a legal '
          'default stop_duration > 0',
        );
      }
      if (defaultColor == null || defaultColor.isEmpty) {
        throw ArgumentError(
          'an emitting black pad preset must include a non-empty '
          'default color',
        );
      }
    } else if (defaultStopDuration != null || defaultColor != null) {
      throw ArgumentError(
        'report_only must not invent a default stop_duration or color',
      );
    }
    return DeliveryBlackPadConfig._(
      preset: preset,
      defaultStopDuration: defaultStopDuration,
      defaultColor: defaultColor,
    );
  }

  const DeliveryBlackPadConfig._({
    required this.preset,
    required this.defaultStopDuration,
    required this.defaultColor,
  });

  /// Catalogued defaults for [preset].
  factory DeliveryBlackPadConfig.fromPreset(DeliveryBlackPadPreset preset) {
    return DeliveryBlackPadConfig(
      preset: preset,
      defaultStopDuration: preset.defaultStopDuration,
      defaultColor: preset.defaultColor,
    );
  }

  factory DeliveryBlackPadConfig.fromJson(Map<String, Object?> json) {
    final preset = DeliveryBlackPadPreset.fromJson(json['preset']);
    return DeliveryBlackPadConfig(
      preset: preset,
      defaultStopDuration: deliveryBlackPadOptionalJsonStopDuration(
        json,
        'defaultStopDuration',
      ),
      defaultColor: deliveryBlackPadOptionalJsonString(json, 'defaultColor'),
    );
  }

  final DeliveryBlackPadPreset preset;

  /// Catalogued `stop_duration`, or `null` for report_only.
  final double? defaultStopDuration;

  /// Catalogued color, or `null` for report_only.
  final String? defaultColor;

  Map<String, Object?> toJson() => <String, Object?>{
    if (defaultColor != null) 'defaultColor': defaultColor,
    if (defaultStopDuration != null)
      'defaultStopDuration': defaultStopDuration,
    'preset': preset.toJson(),
  };

  String toCanonicalJsonString() =>
      deliveryBlackPadEncodeCanonicalJson(toJson());

  @override
  bool operator ==(Object other) =>
      other is DeliveryBlackPadConfig &&
      other.preset == preset &&
      other.defaultStopDuration == defaultStopDuration &&
      other.defaultColor == defaultColor;

  @override
  int get hashCode =>
      Object.hash(preset, defaultStopDuration, defaultColor);
}
