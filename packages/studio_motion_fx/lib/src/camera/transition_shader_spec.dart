/// Built-in transition shader presets and compiled uniform maps.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'dart:math' as math;

import 'camera_exceptions.dart';
import 'camera_json.dart';
import 'motion_blur_shutter_spec.dart';

/// Identifiers for the six built-in transition shader presets.
enum TransitionShaderPresetKind {
  /// Horizontal (or angled) whip-pan with a mid-transition blur peak.
  whipPanBlur,

  /// Radial zoom punch with a mid-transition burst and blur peak.
  zoomBurstPunch,

  /// Filmic burn / light-leak flash that peaks through the cut.
  filmBurnLeak,

  /// Deterministic RGB-channel split glitch.
  glitchRgbSplit,

  /// Soft-edged directional wipe.
  directionalWipeSoft,

  /// Filmic cross-dissolve with an S-curve mix and near-zero blur.
  crossDissolveFilmic,
}

/// Stable wire id for [kind], for example `whip_pan_blur`.
String transitionShaderPresetId(TransitionShaderPresetKind kind) {
  switch (kind) {
    case TransitionShaderPresetKind.whipPanBlur:
      return 'whip_pan_blur';
    case TransitionShaderPresetKind.zoomBurstPunch:
      return 'zoom_burst_punch';
    case TransitionShaderPresetKind.filmBurnLeak:
      return 'film_burn_leak';
    case TransitionShaderPresetKind.glitchRgbSplit:
      return 'glitch_rgb_split';
    case TransitionShaderPresetKind.directionalWipeSoft:
      return 'directional_wipe_soft';
    case TransitionShaderPresetKind.crossDissolveFilmic:
      return 'cross_dissolve_filmic';
  }
}

/// Parses a stable transition shader id.
TransitionShaderPresetKind parseTransitionShaderPresetId(String id) {
  switch (id) {
    case 'whip_pan_blur':
      return TransitionShaderPresetKind.whipPanBlur;
    case 'zoom_burst_punch':
      return TransitionShaderPresetKind.zoomBurstPunch;
    case 'film_burn_leak':
      return TransitionShaderPresetKind.filmBurnLeak;
    case 'glitch_rgb_split':
      return TransitionShaderPresetKind.glitchRgbSplit;
    case 'directional_wipe_soft':
      return TransitionShaderPresetKind.directionalWipeSoft;
    case 'cross_dissolve_filmic':
      return TransitionShaderPresetKind.crossDissolveFilmic;
    default:
      throw CameraFxException(
        CameraFxErrorCode.unknownPreset,
        'Unknown transition shader preset id: $id',
      );
  }
}

/// Immutable transition-shader specification: identity, bilingual
/// names, default parameters, and a deterministic compiler that
/// produces [CompiledTransitionUniforms] for a normalized progress.
final class TransitionShaderSpec {
  /// Creates a specification. [kind] selects the shader program;
  /// numeric parameters may override the built-in defaults and are
  /// strictly validated.
  factory TransitionShaderSpec({
    required TransitionShaderPresetKind kind,
    required String nameEn,
    required String nameZh,
    required String descriptionEn,
    required String descriptionZh,
    double blurScale = 1.0,
    double zoomPunch = 0.4,
    double rgbOffset = 0.06,
    double burnIntensity = 1.0,
    double wipeAngleDeg = 0.0,
    double feather = 0.15,
    double mixContrast = 1.0,
    double motionBlurScale = 1.0,
  }) {
    if (nameEn.trim().isEmpty) {
      throw const CameraFxException(
        CameraFxErrorCode.invalidField,
        'nameEn must be a non-empty string',
      );
    }
    if (nameZh.trim().isEmpty) {
      throw const CameraFxException(
        CameraFxErrorCode.invalidField,
        'nameZh must be a non-empty string',
      );
    }
    if (descriptionEn.trim().isEmpty) {
      throw const CameraFxException(
        CameraFxErrorCode.invalidField,
        'descriptionEn must be a non-empty string',
      );
    }
    if (descriptionZh.trim().isEmpty) {
      throw const CameraFxException(
        CameraFxErrorCode.invalidField,
        'descriptionZh must be a non-empty string',
      );
    }
    return TransitionShaderSpec._(
      kind: kind,
      nameEn: nameEn,
      nameZh: nameZh,
      descriptionEn: descriptionEn,
      descriptionZh: descriptionZh,
      blurScale: requireRange(blurScale, 'blurScale', 0.0, 8.0),
      zoomPunch: requireRange(zoomPunch, 'zoomPunch', 0.0, 4.0),
      rgbOffset: requireRange(rgbOffset, 'rgbOffset', 0.0, 1.0),
      burnIntensity: requireRange(burnIntensity, 'burnIntensity', 0.0, 4.0),
      wipeAngleDeg: requireRange(wipeAngleDeg, 'wipeAngleDeg', -360.0, 360.0),
      feather: requireRange(feather, 'feather', 0.0, 1.0),
      mixContrast: requireRange(mixContrast, 'mixContrast', 0.25, 4.0),
      motionBlurScale: requireRange(
        motionBlurScale,
        'motionBlurScale',
        0.0,
        8.0,
      ),
    );
  }

  const TransitionShaderSpec._({
    required this.kind,
    required this.nameEn,
    required this.nameZh,
    required this.descriptionEn,
    required this.descriptionZh,
    required this.blurScale,
    required this.zoomPunch,
    required this.rgbOffset,
    required this.burnIntensity,
    required this.wipeAngleDeg,
    required this.feather,
    required this.mixContrast,
    required this.motionBlurScale,
  });

  /// Built-in kind. The stable [id] is derived from this value.
  final TransitionShaderPresetKind kind;

  /// English display name.
  final String nameEn;

  /// Chinese display name.
  final String nameZh;

  /// English description of the look and default behaviour.
  final String descriptionEn;

  /// Chinese description of the look and default behaviour.
  final String descriptionZh;

  /// Scale applied to `u_blur_strength`. Always in `[0.0, 8.0]`.
  final double blurScale;

  /// Mid-transition zoom overshoot for punch / burst presets.
  /// Always in `[0.0, 4.0]`.
  final double zoomPunch;

  /// Peak RGB-channel split amount. Always in `[0.0, 1.0]`.
  final double rgbOffset;

  /// Peak burn / leak intensity. Always in `[0.0, 4.0]`.
  final double burnIntensity;

  /// Wipe / pan direction, in degrees. Always in `[-360.0, 360.0]`.
  /// `0` is horizontal toward `+X`.
  final double wipeAngleDeg;

  /// Soft-edge width for wipes, in `[0.0, 1.0]`.
  final double feather;

  /// Contrast of the filmic mix S-curve. Always in `[0.25, 4.0]`.
  /// `1.0` is a standard smoothstep.
  final double mixContrast;

  /// Extra scale applied to [CompiledTransitionUniforms.motionBlurWeight].
  /// Always in `[0.0, 8.0]`.
  final double motionBlurScale;

  /// Stable wire id, for example `whip_pan_blur`.
  String get id => transitionShaderPresetId(kind);

  /// Stable shader program key, for example
  /// `studio_motion_fx.transition.whip_pan_blur`.
  String get shaderKey => 'studio_motion_fx.transition.$id';

  /// The six built-in presets, in the documented order.
  static final List<TransitionShaderSpec> builtInPresets = List.unmodifiable([
    whipPanBlur,
    zoomBurstPunch,
    filmBurnLeak,
    glitchRgbSplit,
    directionalWipeSoft,
    crossDissolveFilmic,
  ]);

  /// Looks up a built-in preset by stable [id].
  static TransitionShaderSpec byId(String id) {
    for (final preset in builtInPresets) {
      if (preset.id == id) {
        return preset;
      }
    }
    throw CameraFxException(
      CameraFxErrorCode.unknownPreset,
      'Unknown transition shader preset id: $id',
    );
  }

  /// Returns the built-in preset for [kind].
  static TransitionShaderSpec forKind(TransitionShaderPresetKind kind) {
    switch (kind) {
      case TransitionShaderPresetKind.whipPanBlur:
        return whipPanBlur;
      case TransitionShaderPresetKind.zoomBurstPunch:
        return zoomBurstPunch;
      case TransitionShaderPresetKind.filmBurnLeak:
        return filmBurnLeak;
      case TransitionShaderPresetKind.glitchRgbSplit:
        return glitchRgbSplit;
      case TransitionShaderPresetKind.directionalWipeSoft:
        return directionalWipeSoft;
      case TransitionShaderPresetKind.crossDissolveFilmic:
        return crossDissolveFilmic;
    }
  }

  /// Whip Pan Blur / 甩镜模糊.
  static final whipPanBlur = TransitionShaderSpec(
    kind: TransitionShaderPresetKind.whipPanBlur,
    nameEn: 'Whip Pan Blur',
    nameZh: '甩镜模糊',
    descriptionEn:
        'A directional whip-pan whose blur and motion-blur weight '
        'peak at mid-transition and ease to zero at both ends.',
    descriptionZh: '方向性甩镜转场，模糊与运动模糊权重在中段达到峰值，两端收束为零。',
    blurScale: 1.0,
    wipeAngleDeg: 0.0,
    motionBlurScale: 1.0,
  );

  /// Zoom Burst Punch / 变焦冲击.
  static final zoomBurstPunch = TransitionShaderSpec(
    kind: TransitionShaderPresetKind.zoomBurstPunch,
    nameEn: 'Zoom Burst Punch',
    nameZh: '变焦冲击',
    descriptionEn:
        'A radial zoom punch with a mid-transition scale burst and '
        'a strong motion-blur peak.',
    descriptionZh: '径向变焦冲击，中段产生缩放爆发并伴随显著运动模糊峰值。',
    blurScale: 0.85,
    zoomPunch: 0.45,
    motionBlurScale: 0.95,
  );

  /// Film Burn Leak / 胶片漏光灼烧.
  static final filmBurnLeak = TransitionShaderSpec(
    kind: TransitionShaderPresetKind.filmBurnLeak,
    nameEn: 'Film Burn Leak',
    nameZh: '胶片漏光灼烧',
    descriptionEn:
        'A filmic light-leak / burn flash that rises and falls with '
        'the cut, with moderate motion blur.',
    descriptionZh: '胶片漏光与灼烧闪光，随切点起伏，并带中等运动模糊。',
    burnIntensity: 1.0,
    motionBlurScale: 0.35,
  );

  /// Glitch RGB Split / 故障 RGB 分离.
  static final glitchRgbSplit = TransitionShaderSpec(
    kind: TransitionShaderPresetKind.glitchRgbSplit,
    nameEn: 'Glitch RGB Split',
    nameZh: '故障 RGB 分离',
    descriptionEn:
        'A deterministic RGB-channel split glitch whose offset and '
        'motion-blur weight peak at mid-transition.',
    descriptionZh: '确定性 RGB 通道分离故障效果，偏移与运动模糊在中段达到峰值。',
    rgbOffset: 0.07,
    blurScale: 0.3,
    motionBlurScale: 0.4,
  );

  /// Directional Wipe Soft / 柔和方向擦除.
  static final directionalWipeSoft = TransitionShaderSpec(
    kind: TransitionShaderPresetKind.directionalWipeSoft,
    nameEn: 'Directional Wipe Soft',
    nameZh: '柔和方向擦除',
    descriptionEn:
        'A soft-edged directional wipe with a configurable angle and '
        'feather, and a low motion-blur contribution.',
    descriptionZh: '带可配置角度与羽化的柔和方向擦除，运动模糊贡献较低。',
    wipeAngleDeg: 0.0,
    feather: 0.18,
    motionBlurScale: 0.2,
  );

  /// Cross Dissolve Filmic / 电影感叠化.
  static final crossDissolveFilmic = TransitionShaderSpec(
    kind: TransitionShaderPresetKind.crossDissolveFilmic,
    nameEn: 'Cross Dissolve Filmic',
    nameZh: '电影感叠化',
    descriptionEn:
        'A filmic cross-dissolve driven by a smoothstep mix curve. '
        'Motion blur stays at or near zero throughout.',
    descriptionZh: '由 smoothstep 混合曲线驱动的电影感叠化，全程运动模糊接近于零。',
    mixContrast: 1.0,
    motionBlurScale: 0.0,
  );

  /// Returns a copy with the provided fields replaced (then re-validated).
  TransitionShaderSpec copyWith({
    String? nameEn,
    String? nameZh,
    String? descriptionEn,
    String? descriptionZh,
    double? blurScale,
    double? zoomPunch,
    double? rgbOffset,
    double? burnIntensity,
    double? wipeAngleDeg,
    double? feather,
    double? mixContrast,
    double? motionBlurScale,
  }) {
    return TransitionShaderSpec(
      kind: kind,
      nameEn: nameEn ?? this.nameEn,
      nameZh: nameZh ?? this.nameZh,
      descriptionEn: descriptionEn ?? this.descriptionEn,
      descriptionZh: descriptionZh ?? this.descriptionZh,
      blurScale: blurScale ?? this.blurScale,
      zoomPunch: zoomPunch ?? this.zoomPunch,
      rgbOffset: rgbOffset ?? this.rgbOffset,
      burnIntensity: burnIntensity ?? this.burnIntensity,
      wipeAngleDeg: wipeAngleDeg ?? this.wipeAngleDeg,
      feather: feather ?? this.feather,
      mixContrast: mixContrast ?? this.mixContrast,
      motionBlurScale: motionBlurScale ?? this.motionBlurScale,
    );
  }

  /// Compiles a deterministic uniform map for a normalized [progress].
  ///
  /// [progress] is clamped into `[0.0, 1.0]` after a finite-number
  /// check (out-of-range values are not rejected). The optional
  /// [shutter] modulates [CompiledTransitionUniforms.motionBlurWeight]
  /// through its duty cycle (a closed shutter yields weight `0.0`;
  /// the default cinematic 180° shutter leaves the preset's designed
  /// peak unchanged). [intensityScale] is an extra non-negative
  /// multiplier, default `1.0`.
  ///
  /// [CompiledTransitionUniforms.motionBlurWeight] is identically
  /// `0.0` at `progress == 0` and `progress == 1`, and reaches its
  /// preset-specific peak at `progress == 0.5`.
  /// [crossDissolveFilmic] keeps the weight at zero;
  /// [whipPanBlur] and [zoomBurstPunch] have a significant mid-point
  /// peak.
  CompiledTransitionUniforms compile({
    required num progress,
    MotionBlurShutterSpec? shutter,
    double intensityScale = 1.0,
  }) {
    final p = clampRange(progress.toDouble(), 'progress', 0.0, 1.0);
    final scale = requireRange(intensityScale, 'intensityScale', 0.0, 8.0);
    final effectiveShutter = shutter ?? MotionBlurShutterSpec.cinematic;
    final envelope = _bump(p);
    final shutterMod = effectiveShutter.shutterDutyCycle / 0.5;
    final motionBlurWeight = clampRange(
      envelope * _peakMotionBlur(kind) * motionBlurScale * shutterMod * scale,
      'motionBlurWeight',
      0.0,
      1.0,
    );

    final uniforms = <String, double>{
      'u_progress': p,
      'u_mix': _mixFor(kind, p),
      'u_blur_strength': _blurFor(kind, envelope),
      'u_motion_blur_weight': motionBlurWeight,
      'u_zoom_scale': _zoomFor(kind, envelope),
      'u_rgb_offset': _rgbFor(kind, envelope),
      'u_burn_intensity': _burnFor(kind, envelope),
      'u_wipe_angle_deg': wipeAngleDeg,
      'u_feather': feather,
    };

    return CompiledTransitionUniforms(
      presetId: id,
      shaderKey: shaderKey,
      progress: p,
      uniforms: uniforms,
      motionBlurWeight: motionBlurWeight,
    );
  }

  double _mixFor(TransitionShaderPresetKind kind, double p) {
    switch (kind) {
      case TransitionShaderPresetKind.crossDissolveFilmic:
        return _filmicMix(p, mixContrast);
      case TransitionShaderPresetKind.directionalWipeSoft:
        return p;
      case TransitionShaderPresetKind.whipPanBlur:
      case TransitionShaderPresetKind.zoomBurstPunch:
      case TransitionShaderPresetKind.filmBurnLeak:
      case TransitionShaderPresetKind.glitchRgbSplit:
        return p;
    }
  }

  double _blurFor(TransitionShaderPresetKind kind, double envelope) {
    switch (kind) {
      case TransitionShaderPresetKind.whipPanBlur:
        return canonicalDouble(blurScale * envelope, 'u_blur_strength');
      case TransitionShaderPresetKind.zoomBurstPunch:
        return canonicalDouble(blurScale * envelope, 'u_blur_strength');
      case TransitionShaderPresetKind.glitchRgbSplit:
        return canonicalDouble(blurScale * envelope, 'u_blur_strength');
      case TransitionShaderPresetKind.filmBurnLeak:
        return canonicalDouble(0.25 * blurScale * envelope, 'u_blur_strength');
      case TransitionShaderPresetKind.directionalWipeSoft:
        return canonicalDouble(0.1 * blurScale * envelope, 'u_blur_strength');
      case TransitionShaderPresetKind.crossDissolveFilmic:
        return 0.0;
    }
  }

  double _zoomFor(TransitionShaderPresetKind kind, double envelope) {
    switch (kind) {
      case TransitionShaderPresetKind.zoomBurstPunch:
        return canonicalDouble(1.0 + zoomPunch * envelope, 'u_zoom_scale');
      case TransitionShaderPresetKind.whipPanBlur:
        return 1.0;
      case TransitionShaderPresetKind.filmBurnLeak:
        return canonicalDouble(1.0 + 0.08 * envelope, 'u_zoom_scale');
      case TransitionShaderPresetKind.glitchRgbSplit:
        return 1.0;
      case TransitionShaderPresetKind.directionalWipeSoft:
        return 1.0;
      case TransitionShaderPresetKind.crossDissolveFilmic:
        return 1.0;
    }
  }

  double _rgbFor(TransitionShaderPresetKind kind, double envelope) {
    if (kind == TransitionShaderPresetKind.glitchRgbSplit) {
      return canonicalDouble(rgbOffset * envelope, 'u_rgb_offset');
    }
    if (kind == TransitionShaderPresetKind.whipPanBlur) {
      return canonicalDouble(0.01 * rgbOffset * envelope, 'u_rgb_offset');
    }
    return 0.0;
  }

  double _burnFor(TransitionShaderPresetKind kind, double envelope) {
    if (kind == TransitionShaderPresetKind.filmBurnLeak) {
      return canonicalDouble(burnIntensity * envelope, 'u_burn_intensity');
    }
    return 0.0;
  }

  /// Peak motion-blur weight at mid-transition with a 180° shutter
  /// and unit [motionBlurScale].
  static double _peakMotionBlur(TransitionShaderPresetKind kind) {
    switch (kind) {
      case TransitionShaderPresetKind.whipPanBlur:
        return 0.8;
      case TransitionShaderPresetKind.zoomBurstPunch:
        return 0.75;
      case TransitionShaderPresetKind.filmBurnLeak:
        return 0.35;
      case TransitionShaderPresetKind.glitchRgbSplit:
        return 0.4;
      case TransitionShaderPresetKind.directionalWipeSoft:
        return 0.2;
      case TransitionShaderPresetKind.crossDissolveFilmic:
        return 0.0;
    }
  }

  /// Canonical JSON object. Keys are re-sorted by [toCanonicalJson].
  Map<String, dynamic> toJson() => {
    'blurScale': blurScale,
    'burnIntensity': burnIntensity,
    'descriptionEn': descriptionEn,
    'descriptionZh': descriptionZh,
    'feather': feather,
    'id': id,
    'kind': kind.name,
    'mixContrast': mixContrast,
    'motionBlurScale': motionBlurScale,
    'nameEn': nameEn,
    'nameZh': nameZh,
    'rgbOffset': rgbOffset,
    'shaderKey': shaderKey,
    'version': 1,
    'wipeAngleDeg': wipeAngleDeg,
    'zoomPunch': zoomPunch,
  };

  /// Canonical pretty-printed JSON encoding of [toJson].
  String toCanonicalJson() => canonicalJson(toJson());

  /// Parses a versioned specification. [id] / [kind] must name one of
  /// the six built-in presets; numeric fields may override defaults.
  factory TransitionShaderSpec.fromJson(Object? json) {
    final map = requireObject(json, 'transitionShader');
    final version = requireInt(requireField(map, 'version'), 'version');
    if (version != 1) {
      throw CameraFxException(
        CameraFxErrorCode.invalidField,
        'Unsupported transition shader version: $version',
      );
    }
    final id = requireString(requireField(map, 'id'), 'id');
    final kind = parseTransitionShaderPresetId(id);
    final kindName = requireString(requireField(map, 'kind'), 'kind');
    if (kindName != kind.name) {
      throw CameraFxException(
        CameraFxErrorCode.invalidField,
        'kind "$kindName" does not match id "$id"',
      );
    }
    return TransitionShaderSpec(
      kind: kind,
      nameEn: requireString(requireField(map, 'nameEn'), 'nameEn'),
      nameZh: requireString(requireField(map, 'nameZh'), 'nameZh'),
      descriptionEn: requireString(
        requireField(map, 'descriptionEn'),
        'descriptionEn',
      ),
      descriptionZh: requireString(
        requireField(map, 'descriptionZh'),
        'descriptionZh',
      ),
      blurScale: requireFinite(requireField(map, 'blurScale'), 'blurScale'),
      zoomPunch: requireFinite(requireField(map, 'zoomPunch'), 'zoomPunch'),
      rgbOffset: requireFinite(requireField(map, 'rgbOffset'), 'rgbOffset'),
      burnIntensity: requireFinite(
        requireField(map, 'burnIntensity'),
        'burnIntensity',
      ),
      wipeAngleDeg: requireFinite(
        requireField(map, 'wipeAngleDeg'),
        'wipeAngleDeg',
      ),
      feather: requireFinite(requireField(map, 'feather'), 'feather'),
      mixContrast: requireFinite(
        requireField(map, 'mixContrast'),
        'mixContrast',
      ),
      motionBlurScale: requireFinite(
        requireField(map, 'motionBlurScale'),
        'motionBlurScale',
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is TransitionShaderSpec &&
      other.kind == kind &&
      other.nameEn == nameEn &&
      other.nameZh == nameZh &&
      other.descriptionEn == descriptionEn &&
      other.descriptionZh == descriptionZh &&
      other.blurScale == blurScale &&
      other.zoomPunch == zoomPunch &&
      other.rgbOffset == rgbOffset &&
      other.burnIntensity == burnIntensity &&
      other.wipeAngleDeg == wipeAngleDeg &&
      other.feather == feather &&
      other.mixContrast == mixContrast &&
      other.motionBlurScale == motionBlurScale;

  @override
  int get hashCode => Object.hash(
    kind,
    nameEn,
    nameZh,
    descriptionEn,
    descriptionZh,
    blurScale,
    zoomPunch,
    rgbOffset,
    Object.hash(
      burnIntensity,
      wipeAngleDeg,
      feather,
      mixContrast,
      motionBlurScale,
    ),
  );

  @override
  String toString() => 'TransitionShaderSpec($id, $nameEn / $nameZh)';
}

/// Deterministic compiled uniform map for one transition instant.
final class CompiledTransitionUniforms {
  /// Creates a compiled uniform snapshot. Uniform values must be
  /// finite; `-0.0` is folded to `0.0`. [motionBlurWeight] is in
  /// `[0.0, 1.0]`. [progress] is in `[0.0, 1.0]`.
  factory CompiledTransitionUniforms({
    required String presetId,
    required String shaderKey,
    required double progress,
    required Map<String, double> uniforms,
    required double motionBlurWeight,
  }) {
    if (presetId.trim().isEmpty) {
      throw const CameraFxException(
        CameraFxErrorCode.invalidField,
        'presetId must be a non-empty string',
      );
    }
    if (shaderKey.trim().isEmpty) {
      throw const CameraFxException(
        CameraFxErrorCode.invalidField,
        'shaderKey must be a non-empty string',
      );
    }
    final canonicalUniforms = <String, double>{};
    final keys = uniforms.keys.toList()..sort();
    for (final key in keys) {
      canonicalUniforms[key] = canonicalDouble(uniforms[key]!, key);
    }
    return CompiledTransitionUniforms._(
      presetId: presetId,
      shaderKey: shaderKey,
      progress: requireRange(progress, 'progress', 0.0, 1.0),
      uniforms: unmodifiableDoubleMap(canonicalUniforms),
      motionBlurWeight: requireRange(
        motionBlurWeight,
        'motionBlurWeight',
        0.0,
        1.0,
      ),
    );
  }

  const CompiledTransitionUniforms._({
    required this.presetId,
    required this.shaderKey,
    required this.progress,
    required this.uniforms,
    required this.motionBlurWeight,
  });

  /// Stable preset id, for example `whip_pan_blur`.
  final String presetId;

  /// Stable shader program key.
  final String shaderKey;

  /// Normalized, clamped progress in `[0.0, 1.0]`.
  final double progress;

  /// Ordered, lexicographically sorted map of finite uniform values.
  final Map<String, double> uniforms;

  /// Top-level motion-blur weight in `[0.0, 1.0]`. Mirrors
  /// `uniforms['u_motion_blur_weight']` when that key is present.
  final double motionBlurWeight;

  /// Canonical JSON object. Keys are re-sorted by [toCanonicalJson].
  Map<String, dynamic> toJson() => {
    'motionBlurWeight': motionBlurWeight,
    'presetId': presetId,
    'progress': progress,
    'shaderKey': shaderKey,
    'uniforms': {for (final e in uniforms.entries) e.key: e.value},
    'version': 1,
  };

  /// Canonical pretty-printed JSON encoding of [toJson].
  String toCanonicalJson() => canonicalJson(toJson());

  /// Parses a versioned compiled-uniform snapshot.
  factory CompiledTransitionUniforms.fromJson(Object? json) {
    final map = requireObject(json, 'compiledUniforms');
    final version = requireInt(requireField(map, 'version'), 'version');
    if (version != 1) {
      throw CameraFxException(
        CameraFxErrorCode.invalidField,
        'Unsupported compiled uniforms version: $version',
      );
    }
    final rawUniforms = requireObject(
      requireField(map, 'uniforms'),
      'uniforms',
    );
    final uniforms = <String, double>{};
    for (final entry in rawUniforms.entries) {
      uniforms[entry.key] = requireFinite(entry.value, entry.key);
    }
    return CompiledTransitionUniforms(
      presetId: requireString(requireField(map, 'presetId'), 'presetId'),
      shaderKey: requireString(requireField(map, 'shaderKey'), 'shaderKey'),
      progress: requireFinite(requireField(map, 'progress'), 'progress'),
      uniforms: uniforms,
      motionBlurWeight: requireFinite(
        requireField(map, 'motionBlurWeight'),
        'motionBlurWeight',
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is CompiledTransitionUniforms &&
      other.presetId == presetId &&
      other.shaderKey == shaderKey &&
      other.progress == progress &&
      mapEquals(other.uniforms, uniforms) &&
      other.motionBlurWeight == motionBlurWeight;

  @override
  int get hashCode => Object.hash(
    presetId,
    shaderKey,
    progress,
    Object.hashAll(
      uniforms.entries.map((entry) => Object.hash(entry.key, entry.value)),
    ),
    motionBlurWeight,
  );

  @override
  String toString() =>
      'CompiledTransitionUniforms($presetId, p=$progress, '
      'blur=$motionBlurWeight)';
}

/// Smooth mid-transition bump: \( 4p(1-p) \). Equals `0` at `p = 0`
/// and `p = 1`, and `1` at `p = 0.5`.
double _bump(double p) => canonicalDouble(4.0 * p * (1.0 - p), 'envelope');

/// Filmic mix curve: a contrast-adjusted smoothstep.
///
/// At [contrast] `1.0` this is the standard Hermite smoothstep
/// \( 3p^{2} - 2p^{3} \). Higher contrast steepens the mid-point
/// while keeping the endpoints fixed at `0` and `1`.
double _filmicMix(double p, double contrast) {
  final u = p <= 0.0 ? 0.0 : (p >= 1.0 ? 1.0 : p);
  // Bias the parameter toward the endpoints or the mid-point with a
  // power curve around 0.5, then apply smoothstep.
  final shaped = _contrastUnit(u, contrast);
  return canonicalDouble((3.0 - 2.0 * shaped) * shaped * shaped, 'u_mix');
}

double _contrastUnit(double u, double contrast) {
  if (contrast == 1.0) {
    return u;
  }
  // Piecewise power around 0.5 keeps 0 and 1 fixed and is analytic.
  if (u <= 0.0) {
    return 0.0;
  }
  if (u >= 1.0) {
    return 1.0;
  }
  if (u < 0.5) {
    return canonicalDouble(0.5 * _pow2(2.0 * u, contrast), 'mixContrast');
  }
  return canonicalDouble(
    1.0 - 0.5 * _pow2(2.0 * (1.0 - u), contrast),
    'mixContrast',
  );
}

/// Deterministic \( x^{p} \) for \( x \in [0, 1] \) and a modest
/// finite exponent.
double _pow2(double x, double p) {
  if (x <= 0.0) {
    return 0.0;
  }
  if (x == 1.0 || p == 1.0) {
    return x;
  }
  return canonicalDouble(math.pow(x, p).toDouble(), 'pow');
}
