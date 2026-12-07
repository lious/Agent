/// Built-in delivery finisher bake presets and resolved planner
/// configuration. Web-safe: no dart:io.
///
/// This module only catalogs ordered chains of already-landed
/// delivery planners (crop / scale / fillborders / black pad). It
/// does not invent a second set of crop/tpad semantics, emit
/// `stop_mode=clone`, or modify freeze_hold.
///
/// The workbench default suggestion is
/// [DeliveryFinisherBakePreset.cropThenBlack1s]
/// (`delivery_bake_crop_then_black_1s`).
library;

import 'delivery_finisher_bake_json.dart';

/// Kind of one delivery segment id inside a bake chain.
enum DeliveryFinisherBakeSegmentKind {
  /// Geometry transform (scale / crop / fillborders). Must precede
  /// black pad in domain order.
  geometry,

  /// Delivery black-frame pad (`tpad` stop_mode=add). Must come last
  /// among applied geometry+pad segments.
  blackPad,

  /// report_only / empty — always skipped, never occupies a pad.
  skip,
}

/// Catalogued delivery finisher bake grades.
///
/// Identifiers are stable snake_case wire keys matching Increment
/// 36.02 and the Phase 36 plan.
enum DeliveryFinisherBakePreset {
  /// Locked default chain: centered crop 160×90 then 1.0 s black
  /// pad. Workbench default suggestion.
  cropThenBlack1s(
    'delivery_bake_crop_then_black_1s',
    'Bake Crop Then Black 1s',
    '交付几何精修烘焙：裁切后垫黑 1 秒',
    <String>['crop_160x90', 'pad_black_1s'],
  ),

  /// Centered crop 160×90 then 2.0 s black pad.
  cropThenBlack2s(
    'delivery_bake_crop_then_black_2s',
    'Bake Crop Then Black 2s',
    '交付几何精修烘焙：裁切后垫黑 2 秒',
    <String>['crop_160x90', 'pad_black_2s'],
  ),

  /// Echo the declared segment list / source geometry only; empty
  /// filter graph. Does not invent a bake.
  reportOnly(
    'report_only',
    'Report Only',
    '仅回显交付精修烘焙摘要',
    <String>[],
  );

  const DeliveryFinisherBakePreset(
    this.id,
    this.nameEn,
    this.nameZh,
    this.defaultSegmentIds,
  );

  /// Stable wire name, e.g. `delivery_bake_crop_then_black_1s`.
  final String id;

  /// Short English display name.
  final String nameEn;

  /// Short Chinese display name.
  final String nameZh;

  /// Catalogued ordered delivery segment ids, or empty for
  /// [reportOnly].
  final List<String> defaultSegmentIds;

  /// All catalogued presets, in declaration order.
  static const List<DeliveryFinisherBakePreset> catalog =
      <DeliveryFinisherBakePreset>[
    DeliveryFinisherBakePreset.cropThenBlack1s,
    DeliveryFinisherBakePreset.cropThenBlack2s,
    DeliveryFinisherBakePreset.reportOnly,
  ];

  /// Workbench default suggestion (Phase 36 plan §36.02).
  static const DeliveryFinisherBakePreset workbenchDefault =
      DeliveryFinisherBakePreset.cropThenBlack1s;

  /// Look up a catalogued preset by its stable [id].
  static DeliveryFinisherBakePreset fromId(String id) {
    for (final value in DeliveryFinisherBakePreset.values) {
      if (value.id == id) return value;
    }
    throw ArgumentError.value(
      id,
      'preset',
      'unknown delivery finisher bake preset',
    );
  }

  static DeliveryFinisherBakePreset fromJson(Object? json) {
    if (json is! String) {
      throw ArgumentError.value(json, 'preset', 'must be a string');
    }
    return fromId(json);
  }

  String toJson() => id;

  /// Whether this preset emits a bake filter graph when its
  /// default segments all apply.
  bool get emitsBakeGraph => this != DeliveryFinisherBakePreset.reportOnly;

  /// Whether catalogued segment defaults apply when the request
  /// omits an explicit segment list.
  bool get suppliesBakeDefaults =>
      this != DeliveryFinisherBakePreset.reportOnly;
}

/// Resolve the domain kind of one already-landed delivery segment
/// id. Unknown ids return `null` so the planner can issue
/// [DeliveryFinisherBakeIssueCode.invalidBakeSpec].
DeliveryFinisherBakeSegmentKind? deliveryFinisherBakeSegmentKind(
  String segmentId,
) {
  switch (segmentId) {
    case 'report_only':
      return DeliveryFinisherBakeSegmentKind.skip;
    case 'crop_160x90':
    case 'crop_160x90_topleft':
    case 'scale_640x360':
    case 'scale_1920x1080':
    case 'fill_smear':
    case 'fill_mirror':
    case 'fill_fixed_black':
      return DeliveryFinisherBakeSegmentKind.geometry;
    case 'pad_black_1s':
    case 'pad_black_2s':
      return DeliveryFinisherBakeSegmentKind.blackPad;
    default:
      return null;
  }
}

/// True when [segmentIds] places a black-pad segment before a
/// geometry segment among non-skip kinds. Domain order must be
/// geometry first, then black pad — never the reverse.
bool deliveryFinisherBakeHasInvalidGeometryPadOrder(
  Iterable<String> segmentIds,
) {
  var sawBlackPad = false;
  for (final id in segmentIds) {
    final kind = deliveryFinisherBakeSegmentKind(id);
    if (kind == null || kind == DeliveryFinisherBakeSegmentKind.skip) {
      continue;
    }
    if (kind == DeliveryFinisherBakeSegmentKind.blackPad) {
      sawBlackPad = true;
      continue;
    }
    if (sawBlackPad && kind == DeliveryFinisherBakeSegmentKind.geometry) {
      return true;
    }
  }
  return false;
}

/// Resolved, validated parameters for one [DeliveryFinisherBakePreset].
final class DeliveryFinisherBakeConfig {
  factory DeliveryFinisherBakeConfig({
    required DeliveryFinisherBakePreset preset,
    List<String>? defaultSegmentIds,
  }) {
    final segments = defaultSegmentIds ?? preset.defaultSegmentIds;
    if (preset.suppliesBakeDefaults) {
      if (segments.isEmpty) {
        throw ArgumentError(
          'an emitting bake preset must include a non-empty '
          'default segment list',
        );
      }
      for (final id in segments) {
        deliveryFinisherBakeRequireNonEmptyString(id, 'defaultSegmentIds[]');
        if (deliveryFinisherBakeSegmentKind(id) == null) {
          throw ArgumentError(
            'unknown delivery segment id "$id" in bake defaults',
          );
        }
      }
      if (deliveryFinisherBakeHasInvalidGeometryPadOrder(segments)) {
        throw ArgumentError(
          'bake defaults must keep geometry before black pad',
        );
      }
    } else if (segments.isNotEmpty) {
      throw ArgumentError(
        'report_only must not invent a default bake segment list',
      );
    }
    return DeliveryFinisherBakeConfig._(
      preset: preset,
      defaultSegmentIds: deliveryFinisherBakeUnmodifiableList(segments),
    );
  }

  const DeliveryFinisherBakeConfig._({
    required this.preset,
    required this.defaultSegmentIds,
  });

  /// Catalogued defaults for [preset].
  factory DeliveryFinisherBakeConfig.fromPreset(
    DeliveryFinisherBakePreset preset,
  ) {
    return DeliveryFinisherBakeConfig(
      preset: preset,
      defaultSegmentIds: preset.defaultSegmentIds,
    );
  }

  factory DeliveryFinisherBakeConfig.fromJson(Map<String, Object?> json) {
    final preset = DeliveryFinisherBakePreset.fromJson(json['preset']);
    return DeliveryFinisherBakeConfig(
      preset: preset,
      defaultSegmentIds: deliveryFinisherBakeOptionalJsonStringList(
        json,
        'defaultSegmentIds',
      ),
    );
  }

  final DeliveryFinisherBakePreset preset;

  /// Catalogued ordered segment ids, or empty for report_only.
  final List<String> defaultSegmentIds;

  Map<String, Object?> toJson() => <String, Object?>{
    'defaultSegmentIds': defaultSegmentIds,
    'preset': preset.toJson(),
  };

  String toCanonicalJsonString() =>
      deliveryFinisherBakeEncodeCanonicalJson(toJson());

  @override
  bool operator ==(Object other) =>
      other is DeliveryFinisherBakeConfig &&
      other.preset == preset &&
      deliveryFinisherBakeListEquals(
        other.defaultSegmentIds,
        defaultSegmentIds,
      );

  @override
  int get hashCode => Object.hash(preset, Object.hashAll(defaultSegmentIds));
}
