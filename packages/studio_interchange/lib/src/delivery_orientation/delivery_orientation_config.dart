/// Built-in delivery orientation-correction presets and resolved
/// planner configuration. Web-safe: no dart:io.
///
/// This module only plans 90°-class (and documented 180°) delivery
/// orientation correction for a caller-declared orientation enum
/// (or a catalogued preset default). It does not invent automatic
/// landscape / portrait detection, read EXIF / gravity metadata, or
/// substitute for `social_fit`, `letterbox_crop`, arbitrary `rotate`,
/// or bumper orientation enums.
///
/// Numeric defaults are not required by
/// `docs/studio/plan/phase-28-freeze-sharpen-orient-av-delay-v1.md`;
/// the four catalogued grades are distinguished by their orientation
/// kind and by whether they emit a `transpose` graph.
library;

import 'delivery_orientation_json.dart';

/// FFmpeg 7.1.5 `transpose` `dir` values (0–3).
///
/// Every value is a 90°-class transpose and swaps width and height.
/// Verified with `ffmpeg -h filter=transpose` and a corner-marked
/// plate: `cclock_flip=0`, `clock=1`, `cclock=2`, `clock_flip=3`.
enum DeliveryOrientationDir {
  /// Rotate counter-clockwise with vertical flip (`dir=0`).
  cclockFlip('cclock_flip', 0),

  /// Rotate 90° clockwise (`dir=1`).
  clock('clock', 1),

  /// Rotate 90° counter-clockwise (`dir=2`).
  cclock('cclock', 2),

  /// Rotate clockwise with vertical flip (`dir=3`).
  clockFlip('clock_flip', 3);

  const DeliveryOrientationDir(this.id, this.ffmpegIndex);

  /// Stable wire / FFmpeg symbolic name, e.g. `clock`.
  final String id;

  /// FFmpeg integer index (0–3).
  final int ffmpegIndex;

  /// All four dirs swap width and height.
  bool get swapsDimensions => true;

  static DeliveryOrientationDir fromId(String id) {
    for (final value in DeliveryOrientationDir.values) {
      if (value.id == id) return value;
    }
    throw ArgumentError.value(
      id,
      'dir',
      'unknown transpose dir (expected clock, cclock, '
          'clock_flip, or cclock_flip)',
    );
  }

  static DeliveryOrientationDir fromJson(Object? json) {
    if (json is! String) {
      throw ArgumentError.value(json, 'dir', 'must be a string');
    }
    return fromId(json);
  }

  String toJson() => id;

  /// `transpose=dir=<id>` token (no graph labels, no passthrough).
  String get transposeFilter => 'transpose=dir=$id';
}

/// Optional `transpose` `passthrough` geometry. Only `portrait` and
/// `landscape` are requestable; `none` is the implicit default and is
/// never emitted on the filter graph.
enum DeliveryOrientationPassthrough {
  portrait('portrait'),
  landscape('landscape');

  const DeliveryOrientationPassthrough(this.id);
  final String id;

  static DeliveryOrientationPassthrough fromId(String id) {
    for (final value in DeliveryOrientationPassthrough.values) {
      if (value.id == id) return value;
    }
    throw ArgumentError.value(
      id,
      'passthrough',
      'unknown passthrough (expected portrait or landscape)',
    );
  }

  static DeliveryOrientationPassthrough fromJson(Object? json) {
    if (json is! String) {
      throw ArgumentError.value(json, 'passthrough', 'must be a string');
    }
    return fromId(json);
  }

  String toJson() => id;
}

/// Caller-declared (or catalogued) orientation specification.
///
/// This is not an auto-detected / EXIF result. Single-dir values map
/// 1:1 onto [DeliveryOrientationDir]. The 180° value is the
/// documented two-step `clock` chain (see
/// [DeliveryOrientationKind.transposeDirs]).
enum DeliveryOrientationKind {
  clock('clock'),
  cclock('cclock'),
  clockFlip('clock_flip'),
  cclockFlip('cclock_flip'),
  rotate180ViaClockFlipPair('rotate_180_via_clock_flip_pair');

  const DeliveryOrientationKind(this.id);
  final String id;

  static DeliveryOrientationKind fromId(String id) {
    for (final value in DeliveryOrientationKind.values) {
      if (value.id == id) return value;
    }
    throw ArgumentError.value(id, 'orientation', 'unknown orientation kind');
  }

  static DeliveryOrientationKind fromJson(Object? json) {
    if (json is! String) {
      throw ArgumentError.value(json, 'orientation', 'must be a string');
    }
    return fromId(json);
  }

  String toJson() => id;

  /// Ordered FFmpeg `dir` values that implement this kind.
  List<DeliveryOrientationDir> get transposeDirs {
    switch (this) {
      case DeliveryOrientationKind.clock:
        return const <DeliveryOrientationDir>[DeliveryOrientationDir.clock];
      case DeliveryOrientationKind.cclock:
        return const <DeliveryOrientationDir>[DeliveryOrientationDir.cclock];
      case DeliveryOrientationKind.clockFlip:
        return const <DeliveryOrientationDir>[DeliveryOrientationDir.clockFlip];
      case DeliveryOrientationKind.cclockFlip:
        return const <DeliveryOrientationDir>[
          DeliveryOrientationDir.cclockFlip,
        ];
      case DeliveryOrientationKind.rotate180ViaClockFlipPair:
        // Two `clock` steps = 180°, source size restored. Not a
        // `clock_flip` pair (that pair is a no-op on FFmpeg 7.1.5).
        return const <DeliveryOrientationDir>[
          DeliveryOrientationDir.clock,
          DeliveryOrientationDir.clock,
        ];
    }
  }

  /// True when a single 90°-class transpose swaps width and height.
  /// The 180° chain swaps twice, so the net size is unchanged.
  bool get swapsDimensions =>
      this != DeliveryOrientationKind.rotate180ViaClockFlipPair;

  /// True for the documented two-step 180° chain.
  bool get is180Chain =>
      this == DeliveryOrientationKind.rotate180ViaClockFlipPair;
}

/// Catalogued delivery orientation-correction grades.
///
/// Identifiers are stable snake_case wire keys matching Increment
/// 28.02 and the Phase 28 plan.
enum DeliveryOrientationPreset {
  /// Single 90° clockwise transpose (`dir=clock`). Swaps width/height.
  rotateClock90('rotate_clock_90', 'Rotate Clockwise 90', '顺时针旋转 90°'),

  /// Single 90° counter-clockwise transpose (`dir=cclock`). Swaps
  /// width/height.
  rotateCclock90(
    'rotate_cclock_90',
    'Rotate Counter-Clockwise 90',
    '逆时针旋转 90°',
  ),

  /// Documented 180° chain: `transpose=dir=clock,transpose=dir=clock`.
  /// A single `transpose` cannot produce 180°; two `clock` steps
  /// swap width/height twice and restore the source size. A pair of
  /// `clock_flip` is a no-op on FFmpeg 7.1.5 and is not used. The
  /// stable id keeps the Phase 28 plan wire name.
  rotate180ViaClockFlipPair(
    'rotate_180_via_clock_flip_pair',
    'Rotate 180 via Clock Pair',
    '两次 clock 链式旋转 180°',
  ),

  /// Echo the clamped orientation summary only; empty filter graph.
  reportOnly('report_only', 'Report Only', '仅回显取向摘要');

  const DeliveryOrientationPreset(this.id, this.nameEn, this.nameZh);

  /// Stable wire name, e.g. `rotate_clock_90`.
  final String id;

  /// Short English display name.
  final String nameEn;

  /// Short Chinese display name.
  final String nameZh;

  /// All four catalogued presets, in declaration order.
  static const List<DeliveryOrientationPreset> catalog =
      <DeliveryOrientationPreset>[
        DeliveryOrientationPreset.rotateClock90,
        DeliveryOrientationPreset.rotateCclock90,
        DeliveryOrientationPreset.rotate180ViaClockFlipPair,
        DeliveryOrientationPreset.reportOnly,
      ];

  /// Look up a catalogued preset by its stable [id].
  static DeliveryOrientationPreset fromId(String id) {
    for (final value in DeliveryOrientationPreset.values) {
      if (value.id == id) return value;
    }
    throw ArgumentError.value(
      id,
      'preset',
      'unknown delivery orientation preset',
    );
  }

  static DeliveryOrientationPreset fromJson(Object? json) {
    if (json is! String) {
      throw ArgumentError.value(json, 'preset', 'must be a string');
    }
    return fromId(json);
  }

  String toJson() => id;

  /// Whether this preset emits a delivery `transpose` graph.
  bool get emitsTransposeGraph => this != DeliveryOrientationPreset.reportOnly;

  /// Whether a catalogued orientation kind applies when the request
  /// omits an explicit [DeliveryOrientationKind].
  bool get suppliesOrientationDefaults =>
      this != DeliveryOrientationPreset.reportOnly;

  /// Catalogued default kind, or `null` for [reportOnly] (the caller
  /// must still declare a legal orientation spec).
  DeliveryOrientationKind? get defaultKind {
    switch (this) {
      case DeliveryOrientationPreset.rotateClock90:
        return DeliveryOrientationKind.clock;
      case DeliveryOrientationPreset.rotateCclock90:
        return DeliveryOrientationKind.cclock;
      case DeliveryOrientationPreset.rotate180ViaClockFlipPair:
        return DeliveryOrientationKind.rotate180ViaClockFlipPair;
      case DeliveryOrientationPreset.reportOnly:
        return null;
    }
  }
}

/// Resolved, validated parameters for one [DeliveryOrientationPreset].
final class DeliveryOrientationConfig {
  factory DeliveryOrientationConfig({
    required DeliveryOrientationPreset preset,
    DeliveryOrientationKind? defaultKind,
  }) {
    if (preset.suppliesOrientationDefaults && defaultKind == null) {
      throw ArgumentError(
        'an emitting orientation preset must include a default kind',
      );
    }
    if (!preset.suppliesOrientationDefaults && defaultKind != null) {
      throw ArgumentError(
        'report_only must not invent a default orientation kind',
      );
    }
    return DeliveryOrientationConfig._(
      preset: preset,
      defaultKind: defaultKind,
    );
  }

  const DeliveryOrientationConfig._({
    required this.preset,
    required this.defaultKind,
  });

  /// Catalogued defaults for [preset].
  factory DeliveryOrientationConfig.fromPreset(
    DeliveryOrientationPreset preset,
  ) {
    return DeliveryOrientationConfig(
      preset: preset,
      defaultKind: preset.defaultKind,
    );
  }

  factory DeliveryOrientationConfig.fromJson(Map<String, Object?> json) {
    final preset = DeliveryOrientationPreset.fromJson(json['preset']);
    final raw = deliveryOrientationOptionalJsonString(json, 'defaultKind');
    return DeliveryOrientationConfig(
      preset: preset,
      defaultKind: raw == null ? null : DeliveryOrientationKind.fromId(raw),
    );
  }

  final DeliveryOrientationPreset preset;

  /// Catalogued default orientation, or `null` for report_only.
  final DeliveryOrientationKind? defaultKind;

  Map<String, Object?> toJson() => <String, Object?>{
    if (defaultKind != null) 'defaultKind': defaultKind!.toJson(),
    'preset': preset.toJson(),
  };

  String toCanonicalJsonString() =>
      deliveryOrientationEncodeCanonicalJson(toJson());

  @override
  bool operator ==(Object other) =>
      other is DeliveryOrientationConfig &&
      other.preset == preset &&
      other.defaultKind == defaultKind;

  @override
  int get hashCode => Object.hash(preset, defaultKind);
}
