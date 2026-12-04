/// Built-in filler-word / disfluency cut presets and validated planner
/// configuration. Web-safe: no dart:io.
///
/// Numeric defaults are not specified in
/// `docs/studio/plan/phase-22-creator-finishing-suite-v1.md`; the values
/// below are chosen so the three grades are clearly distinguishable
/// (podcast tight / interview safe / presentation clear) while staying
/// inside conservative editorial ranges.
library;

import 'filler_cut_json.dart';

/// Catalogued pacing grades for [FillerCutConfig].
///
/// Identifiers are stable snake_case wire keys matching the Increment
/// 22.02 brief and the Phase 22 plan.
enum FillerCutPreset {
  /// Aggressive podcast edit: small pads, short minimum keep, weak
  /// sentence-start protection.
  podcastTight('podcast_tight', 'Podcast Tight', '播客紧凑切除'),

  /// Conservative interview edit: medium pads and sentence-start
  /// protection.
  interviewSafe('interview_safe', 'Interview Safe', '访谈稳妥切除'),

  /// Fairly aggressive presentation edit that still keeps sentence-start
  /// emphasis.
  presentationClear(
    'presentation_clear',
    'Presentation Clear',
    '演讲清晰切除',
  );

  const FillerCutPreset(this.id, this.nameEn, this.nameZh);

  /// Stable wire name, e.g. `podcast_tight`.
  final String id;

  /// Short English display name.
  final String nameEn;

  /// Short Chinese display name.
  final String nameZh;

  static const List<FillerCutPreset> catalog = <FillerCutPreset>[
    FillerCutPreset.podcastTight,
    FillerCutPreset.interviewSafe,
    FillerCutPreset.presentationClear,
  ];

  static FillerCutPreset fromId(String id) {
    for (final value in FillerCutPreset.values) {
      if (value.id == id) return value;
    }
    throw ArgumentError.value(id, 'preset', 'unknown filler-cut preset');
  }

  static FillerCutPreset fromJson(Object? json) {
    if (json is! String) {
      throw ArgumentError.value(json, 'preset', 'must be a string');
    }
    return fromId(json);
  }
}

/// Immutable, validated parameters that drive [FillerCutPlanner].
final class FillerCutConfig {
  FillerCutConfig({
    required String id,
    required this.preset,
    required String nameEn,
    required String nameZh,
    required int padBeforeMs,
    required int padAfterMs,
    required int minKeepDurationMs,
    required this.sentenceStartProtect,
    required int minFillerDurationMs,
    double fps = defaultFps,
  }) : id = requireNonEmptyString(id, 'id'),
       nameEn = requireNonEmptyString(nameEn, 'nameEn'),
       nameZh = requireNonEmptyString(nameZh, 'nameZh'),
       padBeforeMs = _nonNegative(padBeforeMs, 'padBeforeMs'),
       padAfterMs = _nonNegative(padAfterMs, 'padAfterMs'),
       minKeepDurationMs = _nonNegative(minKeepDurationMs, 'minKeepDurationMs'),
       minFillerDurationMs = _nonNegative(
         minFillerDurationMs,
         'minFillerDurationMs',
       ),
       fps = canonicalizeFps(fps);

  /// Aggressive podcast edit.
  factory FillerCutConfig.podcastTight() =>
      FillerCutConfig.forPreset(FillerCutPreset.podcastTight);

  /// Conservative interview edit.
  factory FillerCutConfig.interviewSafe() =>
      FillerCutConfig.forPreset(FillerCutPreset.interviewSafe);

  /// Presentation edit that keeps sentence-start emphasis.
  factory FillerCutConfig.presentationClear() =>
      FillerCutConfig.forPreset(FillerCutPreset.presentationClear);

  /// Build the catalogued preset identified by [preset].
  factory FillerCutConfig.forPreset(FillerCutPreset preset) {
    switch (preset) {
      case FillerCutPreset.podcastTight:
        return FillerCutConfig(
          id: preset.id,
          preset: preset,
          nameEn: preset.nameEn,
          nameZh: preset.nameZh,
          padBeforeMs: 40,
          padAfterMs: 40,
          minKeepDurationMs: 80,
          sentenceStartProtect: false,
          minFillerDurationMs: 0,
          fps: defaultFps,
        );
      case FillerCutPreset.interviewSafe:
        return FillerCutConfig(
          id: preset.id,
          preset: preset,
          nameEn: preset.nameEn,
          nameZh: preset.nameZh,
          padBeforeMs: 80,
          padAfterMs: 100,
          minKeepDurationMs: 200,
          sentenceStartProtect: true,
          minFillerDurationMs: 80,
          fps: defaultFps,
        );
      case FillerCutPreset.presentationClear:
        return FillerCutConfig(
          id: preset.id,
          preset: preset,
          nameEn: preset.nameEn,
          nameZh: preset.nameZh,
          padBeforeMs: 50,
          padAfterMs: 60,
          minKeepDurationMs: 120,
          sentenceStartProtect: true,
          minFillerDurationMs: 40,
          fps: defaultFps,
        );
    }
  }

  /// Build the catalogued preset identified by its stable wire [id].
  factory FillerCutConfig.byId(String id) =>
      FillerCutConfig.forPreset(FillerCutPreset.fromId(id));

  /// The three catalogued presets, in enum declaration order.
  static List<FillerCutConfig> get builtInPresets => [
    FillerCutConfig.podcastTight(),
    FillerCutConfig.interviewSafe(),
    FillerCutConfig.presentationClear(),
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

  /// Inter-word gap (ms) at or above which a token is treated as
  /// starting a new sentence when [sentenceStartProtect] is on.
  /// Not specified in the Phase 22 plan; held as a deterministic
  /// implementation constant.
  static const sentenceGapMs = 700;

  static const jsonKeys = <String>[
    'fps',
    'id',
    'minFillerDurationMs',
    'minKeepDurationMs',
    'nameEn',
    'nameZh',
    'padAfterMs',
    'padBeforeMs',
    'preset',
    'sentenceStartProtect',
  ];

  /// Stable identifier; equals [FillerCutPreset.id] for catalog presets.
  final String id;

  /// Catalog preset this config was built from, or `null` for a custom
  /// parameter set produced via [copyWith].
  final FillerCutPreset? preset;

  final String nameEn;
  final String nameZh;

  /// Extra milliseconds trimmed before each matched filler. Clamped so
  /// pads cannot swallow the core of a neighbouring kept word.
  final int padBeforeMs;

  /// Extra milliseconds trimmed after each matched filler.
  final int padAfterMs;

  /// If a leftover keep segment would be shorter than this, it is
  /// absorbed into the neighbouring cut(s) so the plan does not emit
  /// flash-frame fragments.
  final int minKeepDurationMs;

  /// When true, fillers that start a sentence are kept and recorded
  /// as `sentence_start_protect`.
  final bool sentenceStartProtect;

  /// Fillers shorter than this are left in place (`min_filler_duration`).
  final int minFillerDurationMs;

  /// Frame rate used to snap cut timestamps onto frame boundaries.
  final double fps;

  int alignTimestampMs(int timestampMs) =>
      alignTimestampMsToFps(timestampMs, fps);

  FillerCutConfig copyWith({
    String? id,
    FillerCutPreset? preset,
    bool clearPreset = false,
    String? nameEn,
    String? nameZh,
    int? padBeforeMs,
    int? padAfterMs,
    int? minKeepDurationMs,
    bool? sentenceStartProtect,
    int? minFillerDurationMs,
    double? fps,
  }) {
    return FillerCutConfig(
      id: id ?? this.id,
      preset: clearPreset ? null : (preset ?? this.preset),
      nameEn: nameEn ?? this.nameEn,
      nameZh: nameZh ?? this.nameZh,
      padBeforeMs: padBeforeMs ?? this.padBeforeMs,
      padAfterMs: padAfterMs ?? this.padAfterMs,
      minKeepDurationMs: minKeepDurationMs ?? this.minKeepDurationMs,
      sentenceStartProtect: sentenceStartProtect ?? this.sentenceStartProtect,
      minFillerDurationMs: minFillerDurationMs ?? this.minFillerDurationMs,
      fps: fps ?? this.fps,
    );
  }

  Map<String, Object?> toJson() => {
    'fps': fps,
    'id': id,
    'minFillerDurationMs': minFillerDurationMs,
    'minKeepDurationMs': minKeepDurationMs,
    'nameEn': nameEn,
    'nameZh': nameZh,
    'padAfterMs': padAfterMs,
    'padBeforeMs': padBeforeMs,
    'preset': preset?.id,
    'sentenceStartProtect': sentenceStartProtect,
  };

  String toCanonicalJson() => encodeCanonicalJson(toJson());

  factory FillerCutConfig.fromJson(Map<String, Object?> json) {
    final rawPreset = json['preset'];
    return FillerCutConfig(
      id: requireJsonString(json, 'id'),
      preset: rawPreset == null ? null : FillerCutPreset.fromJson(rawPreset),
      nameEn: requireJsonString(json, 'nameEn'),
      nameZh: requireJsonString(json, 'nameZh'),
      padBeforeMs: requireJsonInt(json, 'padBeforeMs'),
      padAfterMs: requireJsonInt(json, 'padAfterMs'),
      minKeepDurationMs: requireJsonInt(json, 'minKeepDurationMs'),
      sentenceStartProtect: requireJsonBool(json, 'sentenceStartProtect'),
      minFillerDurationMs: requireJsonInt(json, 'minFillerDurationMs'),
      fps: requireJsonFinite(json, 'fps'),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is FillerCutConfig &&
      other.id == id &&
      other.preset == preset &&
      other.nameEn == nameEn &&
      other.nameZh == nameZh &&
      other.padBeforeMs == padBeforeMs &&
      other.padAfterMs == padAfterMs &&
      other.minKeepDurationMs == minKeepDurationMs &&
      other.sentenceStartProtect == sentenceStartProtect &&
      other.minFillerDurationMs == minFillerDurationMs &&
      other.fps == fps;

  @override
  int get hashCode => Object.hash(
    id,
    preset,
    nameEn,
    nameZh,
    padBeforeMs,
    padAfterMs,
    minKeepDurationMs,
    sentenceStartProtect,
    minFillerDurationMs,
    fps,
  );

  @override
  String toString() =>
      'FillerCutConfig($id pad=$padBeforeMs/$padAfterMs '
      'minKeep=$minKeepDurationMs sentenceProtect=$sentenceStartProtect '
      'minFiller=$minFillerDurationMs fps=$fps)';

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
  for (final legal in FillerCutConfig.supportedFps) {
    if ((fps - legal).abs() <= FillerCutConfig.fpsMatchTolerance) {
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
