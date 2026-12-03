/// Built-in kinetic title templates and their phase / stagger parameters.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'title_exceptions.dart';
import 'title_json.dart';
import 'title_phase.dart';
import 'title_safe_area.dart';

/// Identifiers for the six built-in kinetic title templates.
enum KineticTitleTemplateKind {
  /// Broadcast-style lower-third bar: bottom safe-area slide-in,
  /// slight blur dissolve, rest hold, clean slide-out.
  lowerThirdBroadcast,

  /// Kinetic pop-in: scale overshoot, slight Z displacement, and
  /// per-unit stagger.
  kineticPopIn,

  /// 3D flip reveal: 90° perspective flip about X/Y, depth change,
  /// and a flip exit.
  flipReveal3d,

  /// Minimal typewriter: per-glyph stepped reveal, no blur, clean fade
  /// out.
  typewriterMinimal,

  /// Neon glitch slam: large-scale impact, deterministic horizontal
  /// jitter and slight rotation, then a fast flash-out.
  neonGlitchSlam,

  /// Cinematic fade with tracking: opacity fade-in, letter-spacing
  /// (translateX) expansion, and a soft blur dissolve.
  cinematicFadeTrack,
}

/// Immutable kinetic title template: identity, bilingual names, phase
/// durations, stagger parameters, and a default canvas anchor.
final class KineticTitleTemplate {
  /// Creates a template, validating durations and stagger parameters.
  factory KineticTitleTemplate({
    required KineticTitleTemplateKind kind,
    required String displayNameEn,
    required String displayNameZh,
    required TitlePhaseDurations durations,
    required TitleStaggerUnit staggerUnit,
    required int staggerStepUs,
    required int unitActiveDurationUs,
    required double anchorX,
    required double anchorY,
    TitleAspectRatioPreset preferredAspectRatio =
        TitleAspectRatioPreset.landscape16x9,
  }) {
    if (displayNameEn.trim().isEmpty) {
      throw const KineticTitleException(
        KineticTitleErrorCode.invalidField,
        'displayNameEn must be a non-empty string',
      );
    }
    if (displayNameZh.trim().isEmpty) {
      throw const KineticTitleException(
        KineticTitleErrorCode.invalidField,
        'displayNameZh must be a non-empty string',
      );
    }
    if (staggerStepUs < 0) {
      throw const KineticTitleException(
        KineticTitleErrorCode.invalidStagger,
        'staggerStepUs must be >= 0',
      );
    }
    if (unitActiveDurationUs <= 0) {
      throw const KineticTitleException(
        KineticTitleErrorCode.invalidStagger,
        'unitActiveDurationUs must be > 0',
      );
    }
    return KineticTitleTemplate._(
      kind: kind,
      displayNameEn: displayNameEn,
      displayNameZh: displayNameZh,
      durations: durations,
      staggerUnit: staggerUnit,
      staggerStepUs: staggerStepUs,
      unitActiveDurationUs: unitActiveDurationUs,
      anchorX: canonicalDouble(anchorX, 'anchorX'),
      anchorY: canonicalDouble(anchorY, 'anchorY'),
      preferredAspectRatio: preferredAspectRatio,
    );
  }

  const KineticTitleTemplate._({
    required this.kind,
    required this.displayNameEn,
    required this.displayNameZh,
    required this.durations,
    required this.staggerUnit,
    required this.staggerStepUs,
    required this.unitActiveDurationUs,
    required this.anchorX,
    required this.anchorY,
    required this.preferredAspectRatio,
  });

  /// Built-in kind. The stable wire [id] is derived from this value.
  final KineticTitleTemplateKind kind;

  /// English display name.
  final String displayNameEn;

  /// Chinese display name.
  final String displayNameZh;

  /// Enter / hold / exit durations.
  final TitlePhaseDurations durations;

  /// Default stagger granularity. May be overridden at evaluation time.
  final TitleStaggerUnit staggerUnit;

  /// Requested per-unit stagger step, in microseconds. Always `>= 0`.
  ///
  /// At evaluation time the effective step is shrunk when necessary so
  /// that the last unit's enter (and exit) window still converges
  /// inside the corresponding phase duration.
  final int staggerStepUs;

  /// Requested per-unit enter / exit active duration, in microseconds.
  /// Always `> 0`. At evaluation time the effective active duration is
  /// capped by the available phase window so it cannot overflow or
  /// divide by zero.
  final int unitActiveDurationUs;

  /// Default logical-canvas anchor X (unit coordinates, typically
  /// around `0.5`). Not pre-clamped to a safe area; the evaluator
  /// applies safe-area clamping for a chosen aspect ratio.
  final double anchorX;

  /// Default logical-canvas anchor Y.
  final double anchorY;

  /// Preferred aspect ratio for this template (used when the caller
  /// does not override one).
  final TitleAspectRatioPreset preferredAspectRatio;

  /// Stable wire id, for example `lower_third_broadcast`.
  String get id => kineticTitleTemplateId(kind);

  /// Total duration in microseconds.
  int get totalDurationUs => durations.totalDurationUs;

  /// The six built-in presets, in the documented order.
  static final List<KineticTitleTemplate> builtInPresets = List.unmodifiable([
    lowerThirdBroadcast,
    kineticPopIn,
    flipReveal3d,
    typewriterMinimal,
    neonGlitchSlam,
    cinematicFadeTrack,
  ]);

  /// Looks up a built-in preset by stable [id].
  static KineticTitleTemplate byId(String id) {
    for (final preset in builtInPresets) {
      if (preset.id == id) {
        return preset;
      }
    }
    throw KineticTitleException(
      KineticTitleErrorCode.unknownTemplate,
      'Unknown kinetic title template id: $id',
    );
  }

  /// Returns the built-in preset for [kind].
  static KineticTitleTemplate builtIn(KineticTitleTemplateKind kind) {
    switch (kind) {
      case KineticTitleTemplateKind.lowerThirdBroadcast:
        return lowerThirdBroadcast;
      case KineticTitleTemplateKind.kineticPopIn:
        return kineticPopIn;
      case KineticTitleTemplateKind.flipReveal3d:
        return flipReveal3d;
      case KineticTitleTemplateKind.typewriterMinimal:
        return typewriterMinimal;
      case KineticTitleTemplateKind.neonGlitchSlam:
        return neonGlitchSlam;
      case KineticTitleTemplateKind.cinematicFadeTrack:
        return cinematicFadeTrack;
    }
  }

  /// Broadcast-style lower-third bar.
  static final lowerThirdBroadcast = KineticTitleTemplate(
    kind: KineticTitleTemplateKind.lowerThirdBroadcast,
    displayNameEn: 'Lower-Third Broadcast',
    displayNameZh: '广播级下三分之一条',
    durations: TitlePhaseDurations(
      enterDurationUs: 400000,
      holdDurationUs: 2000000,
      exitDurationUs: 400000,
    ),
    staggerUnit: TitleStaggerUnit.word,
    staggerStepUs: 40000,
    unitActiveDurationUs: 280000,
    anchorX: 0.5,
    anchorY: 0.82,
    preferredAspectRatio: TitleAspectRatioPreset.landscape16x9,
  );

  /// Kinetic pop-in with scale overshoot.
  static final kineticPopIn = KineticTitleTemplate(
    kind: KineticTitleTemplateKind.kineticPopIn,
    displayNameEn: 'Kinetic Pop-In',
    displayNameZh: '动态弹入',
    durations: TitlePhaseDurations(
      enterDurationUs: 500000,
      holdDurationUs: 1600000,
      exitDurationUs: 300000,
    ),
    staggerUnit: TitleStaggerUnit.word,
    staggerStepUs: 50000,
    unitActiveDurationUs: 350000,
    anchorX: 0.5,
    anchorY: 0.5,
  );

  /// 3D flip reveal.
  static final flipReveal3d = KineticTitleTemplate(
    kind: KineticTitleTemplateKind.flipReveal3d,
    displayNameEn: '3D Flip Reveal',
    displayNameZh: '3D 翻转显现',
    durations: TitlePhaseDurations(
      enterDurationUs: 600000,
      holdDurationUs: 1800000,
      exitDurationUs: 500000,
    ),
    staggerUnit: TitleStaggerUnit.glyph,
    staggerStepUs: 30000,
    unitActiveDurationUs: 400000,
    anchorX: 0.5,
    anchorY: 0.5,
  );

  /// Minimal typewriter.
  static final typewriterMinimal = KineticTitleTemplate(
    kind: KineticTitleTemplateKind.typewriterMinimal,
    displayNameEn: 'Typewriter Minimal',
    displayNameZh: '极简打字机',
    durations: TitlePhaseDurations(
      enterDurationUs: 900000,
      holdDurationUs: 1500000,
      exitDurationUs: 400000,
    ),
    staggerUnit: TitleStaggerUnit.glyph,
    staggerStepUs: 60000,
    unitActiveDurationUs: 60000,
    anchorX: 0.5,
    anchorY: 0.5,
  );

  /// Neon glitch slam.
  static final neonGlitchSlam = KineticTitleTemplate(
    kind: KineticTitleTemplateKind.neonGlitchSlam,
    displayNameEn: 'Neon Glitch Slam',
    displayNameZh: '霓虹故障重击',
    durations: TitlePhaseDurations(
      enterDurationUs: 350000,
      holdDurationUs: 1200000,
      exitDurationUs: 180000,
    ),
    staggerUnit: TitleStaggerUnit.word,
    staggerStepUs: 30000,
    unitActiveDurationUs: 250000,
    anchorX: 0.5,
    anchorY: 0.5,
  );

  /// Cinematic fade with tracking expansion.
  static final cinematicFadeTrack = KineticTitleTemplate(
    kind: KineticTitleTemplateKind.cinematicFadeTrack,
    displayNameEn: 'Cinematic Fade Track',
    displayNameZh: '电影感淡入字距展开',
    durations: TitlePhaseDurations(
      enterDurationUs: 800000,
      holdDurationUs: 2000000,
      exitDurationUs: 600000,
    ),
    staggerUnit: TitleStaggerUnit.word,
    staggerStepUs: 80000,
    unitActiveDurationUs: 500000,
    anchorX: 0.5,
    anchorY: 0.5,
  );

  /// Returns a copy with the provided fields replaced (then re-validated).
  KineticTitleTemplate copyWith({
    KineticTitleTemplateKind? kind,
    String? displayNameEn,
    String? displayNameZh,
    TitlePhaseDurations? durations,
    TitleStaggerUnit? staggerUnit,
    int? staggerStepUs,
    int? unitActiveDurationUs,
    double? anchorX,
    double? anchorY,
    TitleAspectRatioPreset? preferredAspectRatio,
  }) {
    return KineticTitleTemplate(
      kind: kind ?? this.kind,
      displayNameEn: displayNameEn ?? this.displayNameEn,
      displayNameZh: displayNameZh ?? this.displayNameZh,
      durations: durations ?? this.durations,
      staggerUnit: staggerUnit ?? this.staggerUnit,
      staggerStepUs: staggerStepUs ?? this.staggerStepUs,
      unitActiveDurationUs: unitActiveDurationUs ?? this.unitActiveDurationUs,
      anchorX: anchorX ?? this.anchorX,
      anchorY: anchorY ?? this.anchorY,
      preferredAspectRatio: preferredAspectRatio ?? this.preferredAspectRatio,
    );
  }

  /// Canonical JSON object.
  Map<String, dynamic> toJson() => {
    'anchorX': anchorX,
    'anchorY': anchorY,
    'displayNameEn': displayNameEn,
    'displayNameZh': displayNameZh,
    'durations': durations.toJson(),
    'id': id,
    'kind': id,
    'preferredAspectRatio': titleAspectRatioId(preferredAspectRatio),
    'staggerStepUs': staggerStepUs,
    'staggerUnit': staggerUnit.name,
    'unitActiveDurationUs': unitActiveDurationUs,
    'version': 1,
  };

  /// Canonical pretty-printed JSON encoding of [toJson].
  String toCanonicalJson() => canonicalJson(toJson());

  /// Parses a template object.
  factory KineticTitleTemplate.fromJson(Object? json) {
    final map = requireObject(json, 'template');
    final version = requireInt(requireField(map, 'version'), 'version');
    if (version != 1) {
      throw KineticTitleException(
        KineticTitleErrorCode.invalidField,
        'Unsupported template version: $version',
      );
    }
    final id = requireString(requireField(map, 'id'), 'id');
    final kind = kineticTitleTemplateKindFromId(id);
    final kindField = map['kind'];
    if (kindField != null) {
      final kindId = requireString(kindField, 'kind');
      if (kineticTitleTemplateKindFromId(kindId) != kind) {
        throw KineticTitleException(
          KineticTitleErrorCode.invalidField,
          'Template id "$id" does not match kind "$kindId"',
        );
      }
    }
    return KineticTitleTemplate(
      kind: kind,
      displayNameEn: requireString(
        requireField(map, 'displayNameEn'),
        'displayNameEn',
      ),
      displayNameZh: requireString(
        requireField(map, 'displayNameZh'),
        'displayNameZh',
      ),
      durations: TitlePhaseDurations.fromJson(requireField(map, 'durations')),
      staggerUnit: titleStaggerUnitFromId(
        requireString(requireField(map, 'staggerUnit'), 'staggerUnit'),
      ),
      staggerStepUs: requireInt(
        requireField(map, 'staggerStepUs'),
        'staggerStepUs',
      ),
      unitActiveDurationUs: requireInt(
        requireField(map, 'unitActiveDurationUs'),
        'unitActiveDurationUs',
      ),
      anchorX: requireFinite(requireField(map, 'anchorX'), 'anchorX'),
      anchorY: requireFinite(requireField(map, 'anchorY'), 'anchorY'),
      preferredAspectRatio: titleAspectRatioFromId(
        requireString(
          requireField(map, 'preferredAspectRatio'),
          'preferredAspectRatio',
        ),
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is KineticTitleTemplate &&
      other.kind == kind &&
      other.displayNameEn == displayNameEn &&
      other.displayNameZh == displayNameZh &&
      other.durations == durations &&
      other.staggerUnit == staggerUnit &&
      other.staggerStepUs == staggerStepUs &&
      other.unitActiveDurationUs == unitActiveDurationUs &&
      other.anchorX == anchorX &&
      other.anchorY == anchorY &&
      other.preferredAspectRatio == preferredAspectRatio;

  @override
  int get hashCode => Object.hash(
    kind,
    displayNameEn,
    displayNameZh,
    durations,
    staggerUnit,
    staggerStepUs,
    unitActiveDurationUs,
    anchorX,
    anchorY,
    preferredAspectRatio,
  );

  @override
  String toString() =>
      'KineticTitleTemplate($id, ${durations.totalDurationUs}us)';
}

/// Stable wire id for [kind].
String kineticTitleTemplateId(KineticTitleTemplateKind kind) => switch (kind) {
  KineticTitleTemplateKind.lowerThirdBroadcast => 'lower_third_broadcast',
  KineticTitleTemplateKind.kineticPopIn => 'kinetic_pop_in',
  KineticTitleTemplateKind.flipReveal3d => '3d_flip_reveal',
  KineticTitleTemplateKind.typewriterMinimal => 'typewriter_minimal',
  KineticTitleTemplateKind.neonGlitchSlam => 'neon_glitch_slam',
  KineticTitleTemplateKind.cinematicFadeTrack => 'cinematic_fade_track',
};

/// Parses a [KineticTitleTemplateKind] from its stable wire id.
KineticTitleTemplateKind kineticTitleTemplateKindFromId(String id) {
  switch (id) {
    case 'lower_third_broadcast':
    case 'lowerThirdBroadcast':
      return KineticTitleTemplateKind.lowerThirdBroadcast;
    case 'kinetic_pop_in':
    case 'kineticPopIn':
      return KineticTitleTemplateKind.kineticPopIn;
    case '3d_flip_reveal':
    case 'flipReveal3d':
      return KineticTitleTemplateKind.flipReveal3d;
    case 'typewriter_minimal':
    case 'typewriterMinimal':
      return KineticTitleTemplateKind.typewriterMinimal;
    case 'neon_glitch_slam':
    case 'neonGlitchSlam':
      return KineticTitleTemplateKind.neonGlitchSlam;
    case 'cinematic_fade_track':
    case 'cinematicFadeTrack':
      return KineticTitleTemplateKind.cinematicFadeTrack;
    default:
      throw KineticTitleException(
        KineticTitleErrorCode.unknownTemplate,
        'Unknown kinetic title template id: $id',
      );
  }
}
