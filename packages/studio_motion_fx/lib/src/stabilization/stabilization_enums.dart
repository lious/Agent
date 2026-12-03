/// Built-in stabilization preset, border-fill, and filter enumerations.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'stabilization_exceptions.dart';

/// Built-in video-stabilization strength presets.
///
/// Stable wire ids are snake_case (`handheld_natural`, …).
enum StabilizationPresetKind {
  /// Handheld Natural / 手持自然防抖.
  handheldNatural,

  /// Gimbal Smooth / 云台电影级顺滑.
  gimbalSmooth,

  /// Locked Tripod / 固定三脚架锁定.
  lockedTripod,

  /// Action Fast / 运动快切防抖.
  actionFast;

  /// Stable wire id, for example `handheld_natural`.
  String get wireKey => stabilizationPresetKindId(this);

  /// Parses a stable wire id. Unknown or empty values are rejected.
  static StabilizationPresetKind parse(String raw, {String name = 'kind'}) {
    return stabilizationPresetKindFromId(raw, name: name);
  }
}

/// Stable wire id for [kind].
String stabilizationPresetKindId(StabilizationPresetKind kind) =>
    switch (kind) {
      StabilizationPresetKind.handheldNatural => 'handheld_natural',
      StabilizationPresetKind.gimbalSmooth => 'gimbal_smooth',
      StabilizationPresetKind.lockedTripod => 'locked_tripod',
      StabilizationPresetKind.actionFast => 'action_fast',
    };

/// Parses a [StabilizationPresetKind] from its stable wire id.
StabilizationPresetKind stabilizationPresetKindFromId(
  String id, {
  String name = 'kind',
}) {
  switch (id) {
    case 'handheld_natural':
    case 'handheldNatural':
      return StabilizationPresetKind.handheldNatural;
    case 'gimbal_smooth':
    case 'gimbalSmooth':
      return StabilizationPresetKind.gimbalSmooth;
    case 'locked_tripod':
    case 'lockedTripod':
      return StabilizationPresetKind.lockedTripod;
    case 'action_fast':
    case 'actionFast':
      return StabilizationPresetKind.actionFast;
    default:
      throw StabilizationException(
        StabilizationErrorCode.unknownKind,
        'Unknown $name: $id',
      );
  }
}

/// Strategy used to fill or hide frame borders after compensation.
enum StabilizationBorderFillStrategy {
  /// Automatically zoom/crop to hide black borders (`auto_zoom`).
  autoZoom,

  /// Mirror-reflect edge pixels to fill small uncovered borders
  /// (`reflect_edge`).
  reflectEdge,

  /// Strictly clamp compensation so the crop budget is never exceeded
  /// (`clamp_crop`).
  clampCrop;

  /// Stable wire id, for example `auto_zoom`.
  String get wireKey => stabilizationBorderFillStrategyId(this);

  /// Parses a stable wire id. Unknown or empty values are rejected.
  static StabilizationBorderFillStrategy parse(
    String raw, {
    String name = 'borderFillStrategy',
  }) {
    return stabilizationBorderFillStrategyFromId(raw, name: name);
  }
}

/// Stable wire id for [strategy].
String stabilizationBorderFillStrategyId(
  StabilizationBorderFillStrategy strategy,
) => switch (strategy) {
  StabilizationBorderFillStrategy.autoZoom => 'auto_zoom',
  StabilizationBorderFillStrategy.reflectEdge => 'reflect_edge',
  StabilizationBorderFillStrategy.clampCrop => 'clamp_crop',
};

/// Parses a [StabilizationBorderFillStrategy] from its stable wire id.
StabilizationBorderFillStrategy stabilizationBorderFillStrategyFromId(
  String id, {
  String name = 'borderFillStrategy',
}) {
  switch (id) {
    case 'auto_zoom':
    case 'autoZoom':
      return StabilizationBorderFillStrategy.autoZoom;
    case 'reflect_edge':
    case 'reflectEdge':
      return StabilizationBorderFillStrategy.reflectEdge;
    case 'clamp_crop':
    case 'clampCrop':
      return StabilizationBorderFillStrategy.clampCrop;
    default:
      throw StabilizationException(
        StabilizationErrorCode.unknownKind,
        'Unknown $name: $id',
      );
  }
}

/// Deterministic trajectory smoothing filter.
enum StabilizationFilterKind {
  /// Gaussian-weighted sliding window (default).
  gaussian,

  /// Uniform moving-average sliding window.
  movingAverage;

  /// Stable wire id (`gaussian` or `movingAverage`).
  String get wireKey => stabilizationFilterKindId(this);

  /// Parses a stable wire id. Unknown or empty values are rejected.
  static StabilizationFilterKind parse(
    String raw, {
    String name = 'filterKind',
  }) {
    return stabilizationFilterKindFromId(raw, name: name);
  }
}

/// Stable wire id for [kind].
String stabilizationFilterKindId(StabilizationFilterKind kind) =>
    switch (kind) {
      StabilizationFilterKind.gaussian => 'gaussian',
      StabilizationFilterKind.movingAverage => 'movingAverage',
    };

/// Parses a [StabilizationFilterKind] from its stable wire id.
StabilizationFilterKind stabilizationFilterKindFromId(
  String id, {
  String name = 'filterKind',
}) {
  switch (id) {
    case 'gaussian':
      return StabilizationFilterKind.gaussian;
    case 'movingAverage':
    case 'moving_average':
      return StabilizationFilterKind.movingAverage;
    default:
      throw StabilizationException(
        StabilizationErrorCode.unknownKind,
        'Unknown $name: $id',
      );
  }
}
