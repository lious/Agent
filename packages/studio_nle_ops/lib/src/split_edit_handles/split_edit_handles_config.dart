/// Built-in J/L-cut handle presets and validated planner configuration.
/// Web-safe: no dart:io.
///
/// This module only plans dialogue-driven (or preset) J-cut / L-cut
/// audio handles. It can emit payloads for the existing
/// `SplitEditJLCutOp`, but it does not re-declare that op, does not
/// subclass `NleOp`, and does not replace the manual apply path in
/// `editorial_apply.dart`.
///
/// Frame counts for `interview_natural` follow
/// `docs/studio/plan/phase-24-editorial-polish-and-legal-delivery-v1.md`
/// (about 8–12 frames of audio lead). The other three grades are not
/// given numeric defaults in the plan; the values below are chosen so
/// the presets are clearly distinguishable (longer overlap, tighter
/// handles, asymmetric punch) while staying inside conservative
/// editorial ranges.
library;

import 'split_edit_handles_json.dart';

/// Catalogued handle grades for [SplitEditHandleConfig].
///
/// Identifiers are stable snake_case wire keys matching the Increment
/// 24.01 brief and the Phase 24 plan.
enum SplitEditHandlePreset {
  /// Natural interview: about 10 frames of audio lead (J-cut), no lag.
  interviewNatural('interview_natural', 'Interview Natural', '访谈自然句柄'),

  /// Documentary: longer J + L overlap around the picture cut.
  documentaryOverlap(
    'documentary_overlap',
    'Documentary Overlap',
    '纪录重叠句柄',
  ),

  /// Tight podcast handles: short overlap on both sides of the cut.
  podcastTightHandles(
    'podcast_tight_handles',
    'Podcast Tight Handles',
    '播客短句柄',
  ),

  /// Trailer punch: short and asymmetric (more lead than lag).
  trailerPunch('trailer_punch', 'Trailer Punch', '预告冲击句柄');

  const SplitEditHandlePreset(this.id, this.nameEn, this.nameZh);

  /// Stable wire name, e.g. `interview_natural`.
  final String id;

  /// Short English display name.
  final String nameEn;

  /// Short Chinese display name.
  final String nameZh;

  static const List<SplitEditHandlePreset> catalog = <SplitEditHandlePreset>[
    SplitEditHandlePreset.interviewNatural,
    SplitEditHandlePreset.documentaryOverlap,
    SplitEditHandlePreset.podcastTightHandles,
    SplitEditHandlePreset.trailerPunch,
  ];

  static SplitEditHandlePreset fromId(String id) {
    for (final value in SplitEditHandlePreset.values) {
      if (value.id == id) return value;
    }
    throw ArgumentError.value(
      id,
      'preset',
      'unknown split-edit handle preset',
    );
  }

  static SplitEditHandlePreset fromJson(Object? json) {
    if (json is! String) {
      throw ArgumentError.value(json, 'preset', 'must be a string');
    }
    return fromId(json);
  }
}

/// Immutable, validated parameters that drive [SplitEditHandlePlanner].
final class SplitEditHandleConfig {
  SplitEditHandleConfig({
    required String id,
    required this.preset,
    required String nameEn,
    required String nameZh,
    required int jCutAudioLeadFrames,
    required int lCutAudioLagFrames,
    required int maxAudioLeadFrames,
    required int maxAudioLagFrames,
    required int minPictureHandleFrames,
    double fps = defaultFps,
  }) : id = requireNonEmptyString(id, 'id'),
       nameEn = requireNonEmptyString(nameEn, 'nameEn'),
       nameZh = requireNonEmptyString(nameZh, 'nameZh'),
       jCutAudioLeadFrames = _nonNegative(
         jCutAudioLeadFrames,
         'jCutAudioLeadFrames',
       ),
       lCutAudioLagFrames = _nonNegative(
         lCutAudioLagFrames,
         'lCutAudioLagFrames',
       ),
       maxAudioLeadFrames = _nonNegative(
         maxAudioLeadFrames,
         'maxAudioLeadFrames',
       ),
       maxAudioLagFrames = _nonNegative(
         maxAudioLagFrames,
         'maxAudioLagFrames',
       ),
       minPictureHandleFrames = _nonNegative(
         minPictureHandleFrames,
         'minPictureHandleFrames',
       ),
       fps = canonicalizeFps(fps) {
    if (this.jCutAudioLeadFrames > this.maxAudioLeadFrames) {
      throw ArgumentError.value(
        this.jCutAudioLeadFrames,
        'jCutAudioLeadFrames',
        'must be <= maxAudioLeadFrames (${this.maxAudioLeadFrames})',
      );
    }
    if (this.lCutAudioLagFrames > this.maxAudioLagFrames) {
      throw ArgumentError.value(
        this.lCutAudioLagFrames,
        'lCutAudioLagFrames',
        'must be <= maxAudioLagFrames (${this.maxAudioLagFrames})',
      );
    }
  }

  factory SplitEditHandleConfig.interviewNatural() =>
      SplitEditHandleConfig.forPreset(SplitEditHandlePreset.interviewNatural);

  factory SplitEditHandleConfig.documentaryOverlap() =>
      SplitEditHandleConfig.forPreset(SplitEditHandlePreset.documentaryOverlap);

  factory SplitEditHandleConfig.podcastTightHandles() =>
      SplitEditHandleConfig.forPreset(SplitEditHandlePreset.podcastTightHandles);

  factory SplitEditHandleConfig.trailerPunch() =>
      SplitEditHandleConfig.forPreset(SplitEditHandlePreset.trailerPunch);

  /// Build the catalogued preset identified by [preset].
  factory SplitEditHandleConfig.forPreset(SplitEditHandlePreset preset) {
    switch (preset) {
      case SplitEditHandlePreset.interviewNatural:
        return SplitEditHandleConfig(
          id: preset.id,
          preset: preset,
          nameEn: preset.nameEn,
          nameZh: preset.nameZh,
          jCutAudioLeadFrames: 10,
          lCutAudioLagFrames: 0,
          maxAudioLeadFrames: 16,
          maxAudioLagFrames: 16,
          minPictureHandleFrames: 12,
          fps: defaultFps,
        );
      case SplitEditHandlePreset.documentaryOverlap:
        return SplitEditHandleConfig(
          id: preset.id,
          preset: preset,
          nameEn: preset.nameEn,
          nameZh: preset.nameZh,
          jCutAudioLeadFrames: 16,
          lCutAudioLagFrames: 16,
          maxAudioLeadFrames: 24,
          maxAudioLagFrames: 24,
          minPictureHandleFrames: 16,
          fps: defaultFps,
        );
      case SplitEditHandlePreset.podcastTightHandles:
        return SplitEditHandleConfig(
          id: preset.id,
          preset: preset,
          nameEn: preset.nameEn,
          nameZh: preset.nameZh,
          jCutAudioLeadFrames: 4,
          lCutAudioLagFrames: 4,
          maxAudioLeadFrames: 8,
          maxAudioLagFrames: 8,
          minPictureHandleFrames: 8,
          fps: defaultFps,
        );
      case SplitEditHandlePreset.trailerPunch:
        return SplitEditHandleConfig(
          id: preset.id,
          preset: preset,
          nameEn: preset.nameEn,
          nameZh: preset.nameZh,
          jCutAudioLeadFrames: 6,
          lCutAudioLagFrames: 2,
          maxAudioLeadFrames: 10,
          maxAudioLagFrames: 8,
          minPictureHandleFrames: 6,
          fps: defaultFps,
        );
    }
  }

  /// Build the catalogued preset identified by its stable wire [id].
  factory SplitEditHandleConfig.byId(String id) =>
      SplitEditHandleConfig.forPreset(SplitEditHandlePreset.fromId(id));

  /// The four catalogued presets, in enum declaration order.
  static List<SplitEditHandleConfig> get builtInPresets => [
    SplitEditHandleConfig.interviewNatural(),
    SplitEditHandleConfig.documentaryOverlap(),
    SplitEditHandleConfig.podcastTightHandles(),
    SplitEditHandleConfig.trailerPunch(),
  ];

  static const defaultFps = 30.0;

  /// Supported frame rates: 24/25/30/60 and NTSC 23.976/29.97/59.94.
  static const List<double> supportedFps = <double>[
    23.976,
    24.0,
    25.0,
    29.97,
    30.0,
    59.94,
    60.0,
  ];

  /// Absolute tolerance used to match NTSC fractional rates such as
  /// `24000 / 1001` with the catalog value `23.976`.
  static const fpsMatchTolerance = 0.001;

  static const jsonKeys = <String>[
    'fps',
    'id',
    'jCutAudioLeadFrames',
    'lCutAudioLagFrames',
    'maxAudioLagFrames',
    'maxAudioLeadFrames',
    'minPictureHandleFrames',
    'nameEn',
    'nameZh',
    'preset',
  ];

  /// Stable identifier; equals [SplitEditHandlePreset.id] for catalog
  /// presets.
  final String id;

  /// Catalog preset this config was built from, or `null` for a custom
  /// parameter set produced via [copyWith].
  final SplitEditHandlePreset? preset;

  final String nameEn;
  final String nameZh;

  /// Default J-cut audio lead, in frames, used when no nearby
  /// dialogue start is supplied.
  final int jCutAudioLeadFrames;

  /// Default L-cut audio lag, in frames, used when no lingering
  /// outgoing dialogue is supplied.
  final int lCutAudioLagFrames;

  /// Hard cap on audio lead. Desired handles above this are clamped
  /// and recorded as a warning; they are never emitted as a negative
  /// duration.
  final int maxAudioLeadFrames;

  /// Hard cap on audio lag.
  final int maxAudioLagFrames;

  /// Minimum picture duration, in frames, that must remain on both
  /// sides of a cut. Closer cuts have their handles suppressed.
  final int minPictureHandleFrames;

  /// Frame rate used to convert frame counts onto the millisecond grid.
  final double fps;

  int get jCutAudioLeadMs => msForFrames(jCutAudioLeadFrames);

  int get lCutAudioLagMs => msForFrames(lCutAudioLagFrames);

  int get maxAudioLeadMs => msForFrames(maxAudioLeadFrames);

  int get maxAudioLagMs => msForFrames(maxAudioLagFrames);

  int get minPictureHandleMs => msForFrames(minPictureHandleFrames);

  int msForFrames(int frames) => timestampMsAtFrame(frames, fps);

  int alignTimestampMs(int timestampMs) =>
      alignTimestampMsToFps(timestampMs, fps);

  SplitEditHandleConfig copyWith({
    String? id,
    SplitEditHandlePreset? preset,
    bool clearPreset = false,
    String? nameEn,
    String? nameZh,
    int? jCutAudioLeadFrames,
    int? lCutAudioLagFrames,
    int? maxAudioLeadFrames,
    int? maxAudioLagFrames,
    int? minPictureHandleFrames,
    double? fps,
  }) {
    return SplitEditHandleConfig(
      id: id ?? this.id,
      preset: clearPreset ? null : (preset ?? this.preset),
      nameEn: nameEn ?? this.nameEn,
      nameZh: nameZh ?? this.nameZh,
      jCutAudioLeadFrames: jCutAudioLeadFrames ?? this.jCutAudioLeadFrames,
      lCutAudioLagFrames: lCutAudioLagFrames ?? this.lCutAudioLagFrames,
      maxAudioLeadFrames: maxAudioLeadFrames ?? this.maxAudioLeadFrames,
      maxAudioLagFrames: maxAudioLagFrames ?? this.maxAudioLagFrames,
      minPictureHandleFrames:
          minPictureHandleFrames ?? this.minPictureHandleFrames,
      fps: fps ?? this.fps,
    );
  }

  Map<String, Object?> toJson() => {
    'fps': fps,
    'id': id,
    'jCutAudioLeadFrames': jCutAudioLeadFrames,
    'lCutAudioLagFrames': lCutAudioLagFrames,
    'maxAudioLagFrames': maxAudioLagFrames,
    'maxAudioLeadFrames': maxAudioLeadFrames,
    'minPictureHandleFrames': minPictureHandleFrames,
    'nameEn': nameEn,
    'nameZh': nameZh,
    'preset': preset?.id,
  };

  String toCanonicalJson() => encodeCanonicalJson(toJson());

  factory SplitEditHandleConfig.fromJson(Map<String, Object?> json) {
    final rawPreset = json['preset'];
    return SplitEditHandleConfig(
      id: requireJsonString(json, 'id'),
      preset: rawPreset == null ? null : SplitEditHandlePreset.fromJson(rawPreset),
      nameEn: requireJsonString(json, 'nameEn'),
      nameZh: requireJsonString(json, 'nameZh'),
      jCutAudioLeadFrames: requireJsonInt(json, 'jCutAudioLeadFrames'),
      lCutAudioLagFrames: requireJsonInt(json, 'lCutAudioLagFrames'),
      maxAudioLeadFrames: requireJsonInt(json, 'maxAudioLeadFrames'),
      maxAudioLagFrames: requireJsonInt(json, 'maxAudioLagFrames'),
      minPictureHandleFrames: requireJsonInt(json, 'minPictureHandleFrames'),
      fps: requireJsonFinite(json, 'fps'),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is SplitEditHandleConfig &&
      other.id == id &&
      other.preset == preset &&
      other.nameEn == nameEn &&
      other.nameZh == nameZh &&
      other.jCutAudioLeadFrames == jCutAudioLeadFrames &&
      other.lCutAudioLagFrames == lCutAudioLagFrames &&
      other.maxAudioLeadFrames == maxAudioLeadFrames &&
      other.maxAudioLagFrames == maxAudioLagFrames &&
      other.minPictureHandleFrames == minPictureHandleFrames &&
      other.fps == fps;

  @override
  int get hashCode => Object.hash(
    id,
    preset,
    nameEn,
    nameZh,
    jCutAudioLeadFrames,
    lCutAudioLagFrames,
    maxAudioLeadFrames,
    maxAudioLagFrames,
    minPictureHandleFrames,
    fps,
  );

  @override
  String toString() =>
      'SplitEditHandleConfig($id j=$jCutAudioLeadFrames l=$lCutAudioLagFrames '
      'max=$maxAudioLeadFrames/$maxAudioLagFrames '
      'minPicture=$minPictureHandleFrames fps=$fps)';

  static int _nonNegative(int value, String name) {
    requireNonNegativeInt(value, name);
    requireSafeInt(value, name);
    return value;
  }
}

/// Canonicalize [fps] onto the supported catalog, accepting NTSC
/// fractional equivalents such as `24000 / 1001`.
double canonicalizeFps(double fps) {
  requirePositive(fps, 'fps');
  for (final legal in SplitEditHandleConfig.supportedFps) {
    if ((fps - legal).abs() <= SplitEditHandleConfig.fpsMatchTolerance) {
      return canonicalDouble(legal, 'fps');
    }
  }
  throw ArgumentError.value(
    fps,
    'fps',
    'must be one of 23.976, 24, 25, 29.97, 30, 59.94, 60',
  );
}

/// Snap [timestampMs] to the nearest [fps] frame boundary:
/// `round(t * fps) / fps` with `t` in seconds, returned in integer
/// milliseconds. Results are clamped to be non-negative.
int alignTimestampMsToFps(int timestampMs, double fps) {
  requireNonNegativeInt(timestampMs, 'timestampMs');
  final rate = canonicalizeFps(fps);
  final tSec = timestampMs / 1000.0;
  final alignedSec = (tSec * rate).round() / rate;
  final alignedMs = (alignedSec * 1000.0).round();
  return alignedMs < 0 ? 0 : alignedMs;
}

/// Convert a millisecond timestamp to the nearest frame index.
int frameIndexAtMs(int timestampMs, double fps) {
  requireNonNegativeInt(timestampMs, 'timestampMs');
  final rate = canonicalizeFps(fps);
  final index = (timestampMs / 1000.0 * rate).round();
  return index < 0 ? 0 : index;
}

/// Convert a frame index to a millisecond timestamp on the [fps] grid.
int timestampMsAtFrame(int frameIndex, double fps) {
  requireNonNegativeInt(frameIndex, 'frameIndex');
  requireSafeInt(frameIndex, 'frameIndex');
  final rate = canonicalizeFps(fps);
  final tSec = frameIndex / rate;
  final timestampMs = (tSec * 1000.0).round();
  return timestampMs < 0 ? 0 : timestampMs;
}

/// First frame boundary at or after [timestampMs], and at or after
/// [minMs].
int alignTimestampMsAtOrAfter(int timestampMs, int minMs, double fps) {
  requireNonNegativeInt(timestampMs, 'timestampMs');
  requireNonNegativeInt(minMs, 'minMs');
  final floor = timestampMs < minMs ? minMs : timestampMs;
  var aligned = alignTimestampMsToFps(floor, fps);
  if (aligned < floor) {
    aligned = timestampMsAtFrame(frameIndexAtMs(aligned, fps) + 1, fps);
  }
  return aligned;
}

/// Last frame boundary at or before [timestampMs], and at or before
/// [maxMs].
int alignTimestampMsAtOrBefore(int timestampMs, int maxMs, double fps) {
  requireNonNegativeInt(timestampMs, 'timestampMs');
  requireNonNegativeInt(maxMs, 'maxMs');
  final cap = timestampMs > maxMs ? maxMs : timestampMs;
  var aligned = alignTimestampMsToFps(cap, fps);
  if (aligned > cap) {
    final index = frameIndexAtMs(aligned, fps);
    if (index <= 0) return 0;
    aligned = timestampMsAtFrame(index - 1, fps);
    if (aligned > cap) {
      aligned = cap;
    }
  }
  return aligned;
}
