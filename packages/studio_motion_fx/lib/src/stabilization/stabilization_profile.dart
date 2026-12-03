/// Immutable built-in and custom video-stabilization profiles.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'stabilization_enums.dart';
import 'stabilization_exceptions.dart';
import 'stabilization_json.dart';

/// Immutable stabilization profile describing smoother strength, crop
/// budget, rolling-shutter compensation and border-fill strategy.
final class StabilizationProfile {
  /// Creates a profile after applying the documented guard-rails.
  ///
  /// [id], [nameEn], and [nameZh] must be non-empty after trimming.
  /// [smoothingRadiusFrames] must lie in
  /// [[minSmoothingRadiusFrames], [maxSmoothingRadiusFrames]].
  /// [maxCropScale] must lie in [[minCropScale], [maxAllowedCropScale]].
  /// [gaussianSigma], when omitted, is derived as
  /// `smoothingRadiusFrames / 2.0`. Weights and
  /// [rollingShutterReadoutRatio] must lie in `[0.0, 1.0]`. `NaN` and
  /// `±Infinity` are rejected; `-0.0` is folded to `0.0`.
  factory StabilizationProfile({
    required String id,
    required StabilizationPresetKind kind,
    required String nameEn,
    required String nameZh,
    required int smoothingRadiusFrames,
    StabilizationFilterKind filterKind = StabilizationFilterKind.gaussian,
    double? gaussianSigma,
    required double maxCropScale,
    bool rollingShutterCompensation = true,
    double? rollingShutterReadoutRatio,
    required StabilizationBorderFillStrategy borderFillStrategy,
    double translationWeight = defaultMotionWeight,
    double rotationWeight = defaultMotionWeight,
    double scaleWeight = defaultMotionWeight,
  }) {
    final trimmedId = id.trim();
    if (trimmedId.isEmpty) {
      throw const StabilizationException(
        StabilizationErrorCode.invalidField,
        'id must be a non-empty string',
      );
    }
    final trimmedNameEn = nameEn.trim();
    if (trimmedNameEn.isEmpty) {
      throw const StabilizationException(
        StabilizationErrorCode.invalidField,
        'nameEn must be a non-empty string',
      );
    }
    final trimmedNameZh = nameZh.trim();
    if (trimmedNameZh.isEmpty) {
      throw const StabilizationException(
        StabilizationErrorCode.invalidField,
        'nameZh must be a non-empty string',
      );
    }
    if (smoothingRadiusFrames < minSmoothingRadiusFrames ||
        smoothingRadiusFrames > maxSmoothingRadiusFrames) {
      throw StabilizationException(
        StabilizationErrorCode.invalidField,
        'smoothingRadiusFrames must be in '
        '[$minSmoothingRadiusFrames, $maxSmoothingRadiusFrames], '
        'got $smoothingRadiusFrames',
      );
    }
    final sigma = requirePositive(
      gaussianSigma ?? (smoothingRadiusFrames / 2.0),
      'gaussianSigma',
    );
    final crop = requireRange(
      maxCropScale,
      'maxCropScale',
      minCropScale,
      maxAllowedCropScale,
    );
    final readout = requireRange(
      rollingShutterReadoutRatio ?? defaultRollingShutterReadoutRatio,
      'rollingShutterReadoutRatio',
      0.0,
      1.0,
    );
    return StabilizationProfile._(
      id: trimmedId,
      kind: kind,
      nameEn: trimmedNameEn,
      nameZh: trimmedNameZh,
      smoothingRadiusFrames: smoothingRadiusFrames,
      filterKind: filterKind,
      gaussianSigma: sigma,
      maxCropScale: crop,
      rollingShutterCompensation: rollingShutterCompensation,
      rollingShutterReadoutRatio: readout,
      borderFillStrategy: borderFillStrategy,
      translationWeight: requireRange(
        translationWeight,
        'translationWeight',
        0.0,
        1.0,
      ),
      rotationWeight: requireRange(rotationWeight, 'rotationWeight', 0.0, 1.0),
      scaleWeight: requireRange(scaleWeight, 'scaleWeight', 0.0, 1.0),
    );
  }

  const StabilizationProfile._({
    required this.id,
    required this.kind,
    required this.nameEn,
    required this.nameZh,
    required this.smoothingRadiusFrames,
    required this.filterKind,
    required this.gaussianSigma,
    required this.maxCropScale,
    required this.rollingShutterCompensation,
    required this.rollingShutterReadoutRatio,
    required this.borderFillStrategy,
    required this.translationWeight,
    required this.rotationWeight,
    required this.scaleWeight,
  });

  /// Minimum accepted smoothing radius, in frames.
  static const minSmoothingRadiusFrames = 1;

  /// Maximum accepted smoothing radius, in frames.
  static const maxSmoothingRadiusFrames = 120;

  /// Minimum accepted crop scale (`1.0` means no extra zoom).
  static const minCropScale = 1.0;

  /// Maximum accepted crop scale.
  static const maxAllowedCropScale = 2.0;

  /// Default per-degree-of-freedom smoother weight (full strength).
  static const defaultMotionWeight = 1.0;

  /// Default CMOS rolling-shutter readout fraction used when the
  /// caller does not provide [rollingShutterReadoutRatio].
  static const defaultRollingShutterReadoutRatio = 0.7;

  /// Additional blend toward the trajectory anchor applied on top of
  /// the windowed smoother for [StabilizationPresetKind.lockedTripod].
  static const tripodLockStrength = 0.35;

  /// Stable non-empty identifier.
  final String id;

  /// Built-in preset kind this profile is associated with.
  final StabilizationPresetKind kind;

  /// English display name.
  final String nameEn;

  /// Chinese display name.
  final String nameZh;

  /// Symmetric smoothing-window radius, in frames, in `[1, 120]`.
  final int smoothingRadiusFrames;

  /// Windowed filter used to produce the target trajectory.
  final StabilizationFilterKind filterKind;

  /// Gaussian kernel sigma, in frames. Always a positive finite
  /// number; defaults to `smoothingRadiusFrames / 2.0`.
  final double gaussianSigma;

  /// Maximum allowed crop/zoom scale in `[1.0, 2.0]`.
  final double maxCropScale;

  /// Whether rolling-shutter skew compensation is enabled.
  final bool rollingShutterCompensation;

  /// Readout duration as a fraction of the frame period, in `[0.0, 1.0]`.
  final double rollingShutterReadoutRatio;

  /// Border-fill / crop strategy applied when compensation would
  /// uncover the frame edge.
  final StabilizationBorderFillStrategy borderFillStrategy;

  /// Blend weight in `[0.0, 1.0]` for translational smoothing.
  final double translationWeight;

  /// Blend weight in `[0.0, 1.0]` for rotational smoothing.
  final double rotationWeight;

  /// Blend weight in `[0.0, 1.0]` for scale-axis smoothing.
  final double scaleWeight;

  /// The four built-in presets, in documented kind order.
  static final List<StabilizationProfile> builtInPresets = List.unmodifiable([
    StabilizationProfile.handheldNatural(),
    StabilizationProfile.gimbalSmooth(),
    StabilizationProfile.lockedTripod(),
    StabilizationProfile.actionFast(),
  ]);

  /// Handheld Natural / 手持自然防抖.
  factory StabilizationProfile.handheldNatural({
    String id = 'handheld_natural',
    String nameEn = 'Handheld Natural',
    String nameZh = '手持自然防抖',
    int smoothingRadiusFrames = 8,
    StabilizationFilterKind filterKind = StabilizationFilterKind.gaussian,
    double? gaussianSigma,
    double maxCropScale = 1.10,
    bool rollingShutterCompensation = true,
    double? rollingShutterReadoutRatio,
    StabilizationBorderFillStrategy borderFillStrategy =
        StabilizationBorderFillStrategy.autoZoom,
    double translationWeight = defaultMotionWeight,
    double rotationWeight = defaultMotionWeight,
    double scaleWeight = defaultMotionWeight,
  }) {
    return StabilizationProfile(
      id: id,
      kind: StabilizationPresetKind.handheldNatural,
      nameEn: nameEn,
      nameZh: nameZh,
      smoothingRadiusFrames: smoothingRadiusFrames,
      filterKind: filterKind,
      gaussianSigma: gaussianSigma,
      maxCropScale: maxCropScale,
      rollingShutterCompensation: rollingShutterCompensation,
      rollingShutterReadoutRatio: rollingShutterReadoutRatio,
      borderFillStrategy: borderFillStrategy,
      translationWeight: translationWeight,
      rotationWeight: rotationWeight,
      scaleWeight: scaleWeight,
    );
  }

  /// Gimbal Smooth / 云台电影级顺滑.
  factory StabilizationProfile.gimbalSmooth({
    String id = 'gimbal_smooth',
    String nameEn = 'Gimbal Smooth',
    String nameZh = '云台电影级顺滑',
    int smoothingRadiusFrames = 16,
    StabilizationFilterKind filterKind = StabilizationFilterKind.gaussian,
    double? gaussianSigma,
    double maxCropScale = 1.18,
    bool rollingShutterCompensation = true,
    double? rollingShutterReadoutRatio,
    StabilizationBorderFillStrategy borderFillStrategy =
        StabilizationBorderFillStrategy.autoZoom,
    double translationWeight = defaultMotionWeight,
    double rotationWeight = defaultMotionWeight,
    double scaleWeight = defaultMotionWeight,
  }) {
    return StabilizationProfile(
      id: id,
      kind: StabilizationPresetKind.gimbalSmooth,
      nameEn: nameEn,
      nameZh: nameZh,
      smoothingRadiusFrames: smoothingRadiusFrames,
      filterKind: filterKind,
      gaussianSigma: gaussianSigma,
      maxCropScale: maxCropScale,
      rollingShutterCompensation: rollingShutterCompensation,
      rollingShutterReadoutRatio: rollingShutterReadoutRatio,
      borderFillStrategy: borderFillStrategy,
      translationWeight: translationWeight,
      rotationWeight: rotationWeight,
      scaleWeight: scaleWeight,
    );
  }

  /// Locked Tripod / 固定三脚架锁定.
  factory StabilizationProfile.lockedTripod({
    String id = 'locked_tripod',
    String nameEn = 'Locked Tripod',
    String nameZh = '固定三脚架锁定',
    int smoothingRadiusFrames = 30,
    StabilizationFilterKind filterKind = StabilizationFilterKind.gaussian,
    double? gaussianSigma,
    double maxCropScale = 1.25,
    bool rollingShutterCompensation = true,
    double? rollingShutterReadoutRatio,
    StabilizationBorderFillStrategy borderFillStrategy =
        StabilizationBorderFillStrategy.clampCrop,
    double translationWeight = defaultMotionWeight,
    double rotationWeight = defaultMotionWeight,
    double scaleWeight = defaultMotionWeight,
  }) {
    return StabilizationProfile(
      id: id,
      kind: StabilizationPresetKind.lockedTripod,
      nameEn: nameEn,
      nameZh: nameZh,
      smoothingRadiusFrames: smoothingRadiusFrames,
      filterKind: filterKind,
      gaussianSigma: gaussianSigma,
      maxCropScale: maxCropScale,
      rollingShutterCompensation: rollingShutterCompensation,
      rollingShutterReadoutRatio: rollingShutterReadoutRatio,
      borderFillStrategy: borderFillStrategy,
      translationWeight: translationWeight,
      rotationWeight: rotationWeight,
      scaleWeight: scaleWeight,
    );
  }

  /// Action Fast / 运动快切防抖.
  factory StabilizationProfile.actionFast({
    String id = 'action_fast',
    String nameEn = 'Action Fast',
    String nameZh = '运动快切防抖',
    int smoothingRadiusFrames = 4,
    StabilizationFilterKind filterKind = StabilizationFilterKind.gaussian,
    double? gaussianSigma,
    double maxCropScale = 1.05,
    bool rollingShutterCompensation = true,
    double? rollingShutterReadoutRatio,
    StabilizationBorderFillStrategy borderFillStrategy =
        StabilizationBorderFillStrategy.reflectEdge,
    double translationWeight = defaultMotionWeight,
    double rotationWeight = defaultMotionWeight,
    double scaleWeight = defaultMotionWeight,
  }) {
    return StabilizationProfile(
      id: id,
      kind: StabilizationPresetKind.actionFast,
      nameEn: nameEn,
      nameZh: nameZh,
      smoothingRadiusFrames: smoothingRadiusFrames,
      filterKind: filterKind,
      gaussianSigma: gaussianSigma,
      maxCropScale: maxCropScale,
      rollingShutterCompensation: rollingShutterCompensation,
      rollingShutterReadoutRatio: rollingShutterReadoutRatio,
      borderFillStrategy: borderFillStrategy,
      translationWeight: translationWeight,
      rotationWeight: rotationWeight,
      scaleWeight: scaleWeight,
    );
  }

  /// Returns the built-in preset for [kind].
  static StabilizationProfile forKind(StabilizationPresetKind kind) {
    switch (kind) {
      case StabilizationPresetKind.handheldNatural:
        return StabilizationProfile.handheldNatural();
      case StabilizationPresetKind.gimbalSmooth:
        return StabilizationProfile.gimbalSmooth();
      case StabilizationPresetKind.lockedTripod:
        return StabilizationProfile.lockedTripod();
      case StabilizationPresetKind.actionFast:
        return StabilizationProfile.actionFast();
    }
  }

  /// Looks up a built-in preset by stable [id].
  static StabilizationProfile byId(String id) {
    for (final preset in builtInPresets) {
      if (preset.id == id) {
        return preset;
      }
    }
    throw StabilizationException(
      StabilizationErrorCode.unknownPreset,
      'Unknown stabilization preset id: $id',
    );
  }

  /// Returns a copy with the provided fields replaced (then re-validated).
  StabilizationProfile copyWith({
    String? id,
    StabilizationPresetKind? kind,
    String? nameEn,
    String? nameZh,
    int? smoothingRadiusFrames,
    StabilizationFilterKind? filterKind,
    double? gaussianSigma,
    double? maxCropScale,
    bool? rollingShutterCompensation,
    double? rollingShutterReadoutRatio,
    StabilizationBorderFillStrategy? borderFillStrategy,
    double? translationWeight,
    double? rotationWeight,
    double? scaleWeight,
  }) {
    return StabilizationProfile(
      id: id ?? this.id,
      kind: kind ?? this.kind,
      nameEn: nameEn ?? this.nameEn,
      nameZh: nameZh ?? this.nameZh,
      smoothingRadiusFrames:
          smoothingRadiusFrames ?? this.smoothingRadiusFrames,
      filterKind: filterKind ?? this.filterKind,
      gaussianSigma: gaussianSigma ?? this.gaussianSigma,
      maxCropScale: maxCropScale ?? this.maxCropScale,
      rollingShutterCompensation:
          rollingShutterCompensation ?? this.rollingShutterCompensation,
      rollingShutterReadoutRatio:
          rollingShutterReadoutRatio ?? this.rollingShutterReadoutRatio,
      borderFillStrategy: borderFillStrategy ?? this.borderFillStrategy,
      translationWeight: translationWeight ?? this.translationWeight,
      rotationWeight: rotationWeight ?? this.rotationWeight,
      scaleWeight: scaleWeight ?? this.scaleWeight,
    );
  }

  /// Canonical JSON object. Keys are re-sorted by [toCanonicalJson].
  Map<String, dynamic> toJson() => {
    'borderFillStrategy': borderFillStrategy.wireKey,
    'filterKind': filterKind.wireKey,
    'gaussianSigma': gaussianSigma,
    'id': id,
    'kind': kind.wireKey,
    'maxCropScale': maxCropScale,
    'nameEn': nameEn,
    'nameZh': nameZh,
    'rollingShutterCompensation': rollingShutterCompensation,
    'rollingShutterReadoutRatio': rollingShutterReadoutRatio,
    'rotationWeight': rotationWeight,
    'scaleWeight': scaleWeight,
    'smoothingRadiusFrames': smoothingRadiusFrames,
    'translationWeight': translationWeight,
    'version': 1,
  };

  /// Canonical pretty-printed JSON encoding of [toJson].
  String toCanonicalJson() => canonicalJson(toJson());

  /// Parses a versioned profile object.
  factory StabilizationProfile.fromJson(Object? json) {
    final map = requireObject(json, 'profile');
    final version = requireInt(requireField(map, 'version'), 'version');
    if (version != 1) {
      throw StabilizationException(
        StabilizationErrorCode.invalidField,
        'Unsupported profile version: $version',
      );
    }
    return StabilizationProfile(
      id: requireString(requireField(map, 'id'), 'id'),
      kind: StabilizationPresetKind.parse(
        requireString(requireField(map, 'kind'), 'kind'),
      ),
      nameEn: requireString(requireField(map, 'nameEn'), 'nameEn'),
      nameZh: requireString(requireField(map, 'nameZh'), 'nameZh'),
      smoothingRadiusFrames: requireInt(
        requireField(map, 'smoothingRadiusFrames'),
        'smoothingRadiusFrames',
      ),
      filterKind: StabilizationFilterKind.parse(
        requireString(requireField(map, 'filterKind'), 'filterKind'),
      ),
      gaussianSigma: requireFinite(
        requireField(map, 'gaussianSigma'),
        'gaussianSigma',
      ),
      maxCropScale: requireFinite(
        requireField(map, 'maxCropScale'),
        'maxCropScale',
      ),
      rollingShutterCompensation: requireBool(
        requireField(map, 'rollingShutterCompensation'),
        'rollingShutterCompensation',
      ),
      rollingShutterReadoutRatio: requireFinite(
        requireField(map, 'rollingShutterReadoutRatio'),
        'rollingShutterReadoutRatio',
      ),
      borderFillStrategy: StabilizationBorderFillStrategy.parse(
        requireString(
          requireField(map, 'borderFillStrategy'),
          'borderFillStrategy',
        ),
      ),
      translationWeight: requireFinite(
        requireField(map, 'translationWeight'),
        'translationWeight',
      ),
      rotationWeight: requireFinite(
        requireField(map, 'rotationWeight'),
        'rotationWeight',
      ),
      scaleWeight: requireFinite(
        requireField(map, 'scaleWeight'),
        'scaleWeight',
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is StabilizationProfile &&
      other.id == id &&
      other.kind == kind &&
      other.nameEn == nameEn &&
      other.nameZh == nameZh &&
      other.smoothingRadiusFrames == smoothingRadiusFrames &&
      other.filterKind == filterKind &&
      other.gaussianSigma == gaussianSigma &&
      other.maxCropScale == maxCropScale &&
      other.rollingShutterCompensation == rollingShutterCompensation &&
      other.rollingShutterReadoutRatio == rollingShutterReadoutRatio &&
      other.borderFillStrategy == borderFillStrategy &&
      other.translationWeight == translationWeight &&
      other.rotationWeight == rotationWeight &&
      other.scaleWeight == scaleWeight;

  @override
  int get hashCode => Object.hash(
    id,
    kind,
    nameEn,
    nameZh,
    smoothingRadiusFrames,
    filterKind,
    gaussianSigma,
    maxCropScale,
    rollingShutterCompensation,
    rollingShutterReadoutRatio,
    borderFillStrategy,
    translationWeight,
    rotationWeight,
    scaleWeight,
  );

  @override
  String toString() =>
      'StabilizationProfile($id, r=$smoothingRadiusFrames, '
      'crop=${maxCropScale}x, fill=${borderFillStrategy.wireKey})';
}
