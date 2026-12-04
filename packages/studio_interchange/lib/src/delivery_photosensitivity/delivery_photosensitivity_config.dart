/// Built-in delivery photosensitivity presets and resolved planner
/// configuration. Web-safe: no dart:io.
///
/// This module only plans a delivery photosensitivity filter graph
/// from caller-declared `frames` / `threshold` / `skip` values (or a
/// catalogued preset default). It does not analyze frames, invent
/// flash detection, or emit a "judged safe" conclusion.
///
/// Numeric defaults for [DeliveryPhotosensitivityPreset.photosensStandard]
/// match FFmpeg 7.1.5 / Phase 30 plan §2 (`frames=30`, `threshold=1.0`,
/// `skip=1`). [DeliveryPhotosensitivityPreset.photosensStrict] uses a
/// lower documented threshold of `0.5` (≥ 0.1). The plan omitted an
/// exact mild number; [DeliveryPhotosensitivityPreset.photosensMild]
/// uses a higher (milder) threshold of `2.0` with the same window
/// and skip, still inside the verified range.
library;

import 'delivery_photosensitivity_json.dart';

/// Catalogued delivery photosensitivity grades.
///
/// Identifiers are stable snake_case wire keys matching Increment
/// 30.02 and the Phase 30 plan.
enum DeliveryPhotosensitivityPreset {
  /// Standard grade: frames=30, threshold=1.0, skip=1.
  photosensStandard(
    'photosens_standard',
    'Photosensitivity Standard',
    '观感闪光抑制（标准）',
    deliveryPhotosensitivityDefaultFrames,
    deliveryPhotosensitivityDefaultThreshold,
    deliveryPhotosensitivityDefaultSkip,
  ),

  /// Stricter than standard: frames=30, threshold=0.5, skip=1.
  /// Threshold 0.5 is documented, ≥ 0.1, and matches the Phase 30
  /// plan §2 measurement (`threshold=0.5` reduced 12 Hz flash-board
  /// luma steps further than `threshold=1.0`).
  photosensStrict(
    'photosens_strict',
    'Photosensitivity Strict',
    '观感闪光抑制（严格）',
    deliveryPhotosensitivityDefaultFrames,
    0.5,
    deliveryPhotosensitivityDefaultSkip,
  ),

  /// Milder than standard: frames=30, threshold=2.0, skip=1.
  /// The plan omitted the exact mild number; a higher threshold is
  /// less strict and remains inside 0.1..(2^53 - 1).
  photosensMild(
    'photosens_mild',
    'Photosensitivity Mild',
    '观感闪光抑制（轻微）',
    deliveryPhotosensitivityDefaultFrames,
    2.0,
    deliveryPhotosensitivityDefaultSkip,
  ),

  /// Echo the clamped parameter and source-size summary only;
  /// empty filter graph. Does not invent default frames /
  /// threshold / skip.
  reportOnly('report_only', 'Report Only', '仅回显观感抑制摘要', null, null, null);

  const DeliveryPhotosensitivityPreset(
    this.id,
    this.nameEn,
    this.nameZh,
    this.defaultFrames,
    this.defaultThreshold,
    this.defaultSkip,
  );

  /// Stable wire name, e.g. `photosens_standard`.
  final String id;

  /// Short English display name.
  final String nameEn;

  /// Short Chinese display name.
  final String nameZh;

  /// Catalogued default `frames`, or `null` for [reportOnly].
  final int? defaultFrames;

  /// Catalogued default `threshold`, or `null` for [reportOnly].
  final double? defaultThreshold;

  /// Catalogued default `skip`, or `null` for [reportOnly].
  final int? defaultSkip;

  /// All four catalogued presets, in declaration order.
  static const List<DeliveryPhotosensitivityPreset> catalog =
      <DeliveryPhotosensitivityPreset>[
        DeliveryPhotosensitivityPreset.photosensStandard,
        DeliveryPhotosensitivityPreset.photosensStrict,
        DeliveryPhotosensitivityPreset.photosensMild,
        DeliveryPhotosensitivityPreset.reportOnly,
      ];

  /// Look up a catalogued preset by its stable [id].
  static DeliveryPhotosensitivityPreset fromId(String id) {
    for (final value in DeliveryPhotosensitivityPreset.values) {
      if (value.id == id) return value;
    }
    throw ArgumentError.value(
      id,
      'preset',
      'unknown delivery photosensitivity preset',
    );
  }

  static DeliveryPhotosensitivityPreset fromJson(Object? json) {
    if (json is! String) {
      throw ArgumentError.value(json, 'preset', 'must be a string');
    }
    return fromId(json);
  }

  String toJson() => id;

  /// Whether this preset emits a `photosensitivity` filter graph.
  bool get emitsPhotosensitivityGraph =>
      this != DeliveryPhotosensitivityPreset.reportOnly;

  /// Whether catalogued defaults apply when the request omits
  /// explicit `frames` / `threshold` / `skip`.
  bool get suppliesPhotosensitivityDefaults =>
      this != DeliveryPhotosensitivityPreset.reportOnly;
}

/// Resolved, validated parameters for one [DeliveryPhotosensitivityPreset].
final class DeliveryPhotosensitivityConfig {
  factory DeliveryPhotosensitivityConfig({
    required DeliveryPhotosensitivityPreset preset,
    int? defaultFrames,
    double? defaultThreshold,
    int? defaultSkip,
  }) {
    if (preset.suppliesPhotosensitivityDefaults) {
      if (defaultFrames == null ||
          defaultThreshold == null ||
          defaultSkip == null) {
        throw ArgumentError(
          'an emitting photosensitivity preset must include default '
          'frames, threshold, and skip',
        );
      }
    } else if (defaultFrames != null ||
        defaultThreshold != null ||
        defaultSkip != null) {
      throw ArgumentError(
        'report_only must not invent default photosensitivity parameters',
      );
    }
    final frames = defaultFrames;
    final threshold = defaultThreshold == null
        ? null
        : deliveryPhotosensitivityCanonicalDouble(
            defaultThreshold,
            'defaultThreshold',
          );
    final skip = defaultSkip;
    if (frames != null) {
      deliveryPhotosensitivityRequireSafeInt(frames, 'defaultFrames');
    }
    if (skip != null) {
      deliveryPhotosensitivityRequireSafeInt(skip, 'defaultSkip');
    }
    return DeliveryPhotosensitivityConfig._(
      preset: preset,
      defaultFrames: frames,
      defaultThreshold: threshold,
      defaultSkip: skip,
    );
  }

  const DeliveryPhotosensitivityConfig._({
    required this.preset,
    required this.defaultFrames,
    required this.defaultThreshold,
    required this.defaultSkip,
  });

  /// Catalogued defaults for [preset].
  factory DeliveryPhotosensitivityConfig.fromPreset(
    DeliveryPhotosensitivityPreset preset,
  ) {
    return DeliveryPhotosensitivityConfig(
      preset: preset,
      defaultFrames: preset.defaultFrames,
      defaultThreshold: preset.defaultThreshold,
      defaultSkip: preset.defaultSkip,
    );
  }

  factory DeliveryPhotosensitivityConfig.fromJson(Map<String, Object?> json) {
    final preset = DeliveryPhotosensitivityPreset.fromJson(json['preset']);
    return DeliveryPhotosensitivityConfig(
      preset: preset,
      defaultFrames: deliveryPhotosensitivityOptionalJsonInt(
        json,
        'defaultFrames',
      ),
      defaultThreshold: deliveryPhotosensitivityOptionalJsonFinite(
        json,
        'defaultThreshold',
      ),
      defaultSkip: deliveryPhotosensitivityOptionalJsonInt(json, 'defaultSkip'),
    );
  }

  final DeliveryPhotosensitivityPreset preset;

  /// Catalogued default `frames`, or `null` for report_only.
  final int? defaultFrames;

  /// Catalogued default `threshold`, or `null` for report_only.
  final double? defaultThreshold;

  /// Catalogued default `skip`, or `null` for report_only.
  final int? defaultSkip;

  Map<String, Object?> toJson() => <String, Object?>{
    if (defaultFrames != null) 'defaultFrames': defaultFrames,
    if (defaultSkip != null) 'defaultSkip': defaultSkip,
    if (defaultThreshold != null) 'defaultThreshold': defaultThreshold,
    'preset': preset.toJson(),
  };

  String toCanonicalJsonString() =>
      deliveryPhotosensitivityEncodeCanonicalJson(toJson());

  @override
  bool operator ==(Object other) =>
      other is DeliveryPhotosensitivityConfig &&
      other.preset == preset &&
      other.defaultFrames == defaultFrames &&
      other.defaultThreshold == defaultThreshold &&
      other.defaultSkip == defaultSkip;

  @override
  int get hashCode =>
      Object.hash(preset, defaultFrames, defaultThreshold, defaultSkip);
}
