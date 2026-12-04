/// Built-in B-roll insert density presets and validated planner
/// configuration. Web-safe: no dart:io.
library;

import 'broll_insert_json.dart';

/// Catalogued density / pacing grades for [BrollInsertPlanner].
///
/// Identifiers are stable snake_case wire keys matching the Increment
/// 21.02 brief.
enum BrollInsertPreset {
  /// Low-density talking-head coverage with a long opening hook hold.
  talkingHeadSparse(
    'talking_head_sparse',
    'Talking Head Sparse',
    '讲头稀疏插镜',
  ),

  /// High-density explainer / tutorial coverage.
  explainerDense('explainer_dense', 'Explainer Dense', '解说密集插镜'),

  /// Balanced documentary-style coverage with longer clips.
  documentaryNatural(
    'documentary_natural',
    'Documentary Natural',
    '纪录自然插镜',
  );

  const BrollInsertPreset(this.id, this.nameEn, this.nameZh);

  /// Stable wire name, e.g. `talking_head_sparse`.
  final String id;

  /// Short English display name.
  final String nameEn;

  /// Short Chinese display name.
  final String nameZh;

  static const List<BrollInsertPreset> catalog = <BrollInsertPreset>[
    BrollInsertPreset.talkingHeadSparse,
    BrollInsertPreset.explainerDense,
    BrollInsertPreset.documentaryNatural,
  ];

  static BrollInsertPreset fromId(String id) {
    for (final value in BrollInsertPreset.values) {
      if (value.id == id) return value;
    }
    throw ArgumentError.value(id, 'preset', 'unknown B-roll insert preset');
  }

  static BrollInsertPreset fromJson(Object? json) {
    if (json is! String) {
      throw ArgumentError.value(json, 'preset', 'must be a string');
    }
    return fromId(json);
  }
}

/// Immutable, validated parameters that drive [BrollInsertPlanner].
final class BrollInsertConfig {
  BrollInsertConfig({
    required String id,
    required this.preset,
    required String nameEn,
    required String nameZh,
    required double maxCoverageRatio,
    required int minGapMs,
    required int minClipDurationMs,
    required int maxClipDurationMs,
    required int hookProtectMs,
    required int jCutLeadMs,
    required int lCutTrailMs,
    double fps = defaultFps,
  }) : id = requireNonEmptyString(id, 'id'),
       nameEn = requireNonEmptyString(nameEn, 'nameEn'),
       nameZh = requireNonEmptyString(nameZh, 'nameZh'),
       maxCoverageRatio = _coverageRatio(maxCoverageRatio, 'maxCoverageRatio'),
       minGapMs = _nonNegative(minGapMs, 'minGapMs'),
       minClipDurationMs = _positive(minClipDurationMs, 'minClipDurationMs'),
       maxClipDurationMs = _positive(maxClipDurationMs, 'maxClipDurationMs'),
       hookProtectMs = _nonNegative(hookProtectMs, 'hookProtectMs'),
       jCutLeadMs = _nonNegative(jCutLeadMs, 'jCutLeadMs'),
       lCutTrailMs = _nonNegative(lCutTrailMs, 'lCutTrailMs'),
       fps = canonicalizeFps(fps) {
    if (this.minClipDurationMs > this.maxClipDurationMs) {
      throw ArgumentError.value(
        this.minClipDurationMs,
        'minClipDurationMs',
        'must be <= maxClipDurationMs (${this.maxClipDurationMs})',
      );
    }
  }

  /// Low-density talking-head coverage.
  factory BrollInsertConfig.talkingHeadSparse() =>
      BrollInsertConfig.forPreset(BrollInsertPreset.talkingHeadSparse);

  /// High-density explainer coverage.
  factory BrollInsertConfig.explainerDense() =>
      BrollInsertConfig.forPreset(BrollInsertPreset.explainerDense);

  /// Balanced documentary-style coverage.
  factory BrollInsertConfig.documentaryNatural() =>
      BrollInsertConfig.forPreset(BrollInsertPreset.documentaryNatural);

  /// Build the catalogued preset identified by [preset].
  factory BrollInsertConfig.forPreset(BrollInsertPreset preset) {
    switch (preset) {
      case BrollInsertPreset.talkingHeadSparse:
        return BrollInsertConfig(
          id: preset.id,
          preset: preset,
          nameEn: preset.nameEn,
          nameZh: preset.nameZh,
          maxCoverageRatio: 0.28,
          minGapMs: 1800,
          minClipDurationMs: 1200,
          maxClipDurationMs: 3000,
          hookProtectMs: 3000,
          jCutLeadMs: 250,
          lCutTrailMs: 250,
          fps: defaultFps,
        );
      case BrollInsertPreset.explainerDense:
        return BrollInsertConfig(
          id: preset.id,
          preset: preset,
          nameEn: preset.nameEn,
          nameZh: preset.nameZh,
          maxCoverageRatio: 0.55,
          minGapMs: 600,
          minClipDurationMs: 800,
          maxClipDurationMs: 2500,
          hookProtectMs: 1500,
          jCutLeadMs: 200,
          lCutTrailMs: 200,
          fps: defaultFps,
        );
      case BrollInsertPreset.documentaryNatural:
        return BrollInsertConfig(
          id: preset.id,
          preset: preset,
          nameEn: preset.nameEn,
          nameZh: preset.nameZh,
          maxCoverageRatio: 0.40,
          minGapMs: 1200,
          minClipDurationMs: 1500,
          maxClipDurationMs: 4000,
          hookProtectMs: 2500,
          jCutLeadMs: 400,
          lCutTrailMs: 400,
          fps: defaultFps,
        );
    }
  }

  /// Build the catalogued preset identified by its stable wire [id].
  factory BrollInsertConfig.byId(String id) =>
      BrollInsertConfig.forPreset(BrollInsertPreset.fromId(id));

  /// The three catalogued presets, in enum declaration order.
  static List<BrollInsertConfig> get builtInPresets => [
    BrollInsertConfig.talkingHeadSparse(),
    BrollInsertConfig.explainerDense(),
    BrollInsertConfig.documentaryNatural(),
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
    'hookProtectMs',
    'id',
    'jCutLeadMs',
    'lCutTrailMs',
    'maxClipDurationMs',
    'maxCoverageRatio',
    'minClipDurationMs',
    'minGapMs',
    'nameEn',
    'nameZh',
    'preset',
  ];

  /// Stable configuration identifier (the preset wire key for catalog
  /// entries).
  final String id;

  /// Catalog density this config was built from, or a preset used as
  /// the template for a customized copy.
  final BrollInsertPreset preset;

  /// Short English display name.
  final String nameEn;

  /// Short Chinese display name.
  final String nameZh;

  /// Maximum fraction of the base-track duration that accepted V2
  /// inserts may occupy, in `(0, 1]`.
  final double maxCoverageRatio;

  /// Minimum gap between adjacent accepted video windows, in
  /// milliseconds.
  final int minGapMs;

  /// Minimum accepted insert duration, in milliseconds.
  final int minClipDurationMs;

  /// Maximum accepted insert duration, in milliseconds.
  final int maxClipDurationMs;

  /// Opening hook protection window. Inserts may not *start* inside
  /// `[0, hookProtectMs)`. Validated further against the source
  /// duration at plan time.
  final int hookProtectMs;

  /// J-cut audio lead: B-roll audio may start this many milliseconds
  /// before the picture.
  final int jCutLeadMs;

  /// L-cut audio trail: B-roll audio may linger this many milliseconds
  /// after the picture leaves.
  final int lCutTrailMs;

  /// Frame rate used to snap every output timestamp to a frame
  /// boundary: `round(t * fps) / fps`.
  final double fps;

  /// Snap a millisecond timestamp to the nearest frame boundary of
  /// [fps], returned in integer milliseconds.
  int alignTimestampMs(int timestampMs) =>
      alignTimestampMsToFps(timestampMs, fps);

  /// Duration of a single frame, rounded to the nearest millisecond.
  int get frameDurationMs {
    final duration = canonicalDouble(1000.0 / fps, 'frameDurationMs');
    final rounded = duration.round();
    return rounded < 1 ? 1 : rounded;
  }

  BrollInsertConfig copyWith({
    String? id,
    BrollInsertPreset? preset,
    String? nameEn,
    String? nameZh,
    double? maxCoverageRatio,
    int? minGapMs,
    int? minClipDurationMs,
    int? maxClipDurationMs,
    int? hookProtectMs,
    int? jCutLeadMs,
    int? lCutTrailMs,
    double? fps,
  }) {
    return BrollInsertConfig(
      id: id ?? this.id,
      preset: preset ?? this.preset,
      nameEn: nameEn ?? this.nameEn,
      nameZh: nameZh ?? this.nameZh,
      maxCoverageRatio: maxCoverageRatio ?? this.maxCoverageRatio,
      minGapMs: minGapMs ?? this.minGapMs,
      minClipDurationMs: minClipDurationMs ?? this.minClipDurationMs,
      maxClipDurationMs: maxClipDurationMs ?? this.maxClipDurationMs,
      hookProtectMs: hookProtectMs ?? this.hookProtectMs,
      jCutLeadMs: jCutLeadMs ?? this.jCutLeadMs,
      lCutTrailMs: lCutTrailMs ?? this.lCutTrailMs,
      fps: fps ?? this.fps,
    );
  }

  Map<String, Object?> toJson() => {
    'fps': canonicalDouble(fps, 'fps'),
    'hookProtectMs': hookProtectMs,
    'id': id,
    'jCutLeadMs': jCutLeadMs,
    'lCutTrailMs': lCutTrailMs,
    'maxClipDurationMs': maxClipDurationMs,
    'maxCoverageRatio': canonicalDouble(maxCoverageRatio, 'maxCoverageRatio'),
    'minClipDurationMs': minClipDurationMs,
    'minGapMs': minGapMs,
    'nameEn': nameEn,
    'nameZh': nameZh,
    'preset': preset.id,
  };

  String toCanonicalJson() => encodeCanonicalJson(toJson());

  factory BrollInsertConfig.fromJson(Map<String, Object?> json) {
    return BrollInsertConfig(
      id: requireJsonString(json, 'id'),
      preset: BrollInsertPreset.fromJson(json['preset']),
      nameEn: requireJsonString(json, 'nameEn'),
      nameZh: requireJsonString(json, 'nameZh'),
      maxCoverageRatio: requireJsonFinite(json, 'maxCoverageRatio'),
      minGapMs: requireJsonInt(json, 'minGapMs'),
      minClipDurationMs: requireJsonInt(json, 'minClipDurationMs'),
      maxClipDurationMs: requireJsonInt(json, 'maxClipDurationMs'),
      hookProtectMs: requireJsonInt(json, 'hookProtectMs'),
      jCutLeadMs: requireJsonInt(json, 'jCutLeadMs'),
      lCutTrailMs: requireJsonInt(json, 'lCutTrailMs'),
      fps: requireJsonFinite(json, 'fps'),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is BrollInsertConfig &&
      other.id == id &&
      other.preset == preset &&
      other.nameEn == nameEn &&
      other.nameZh == nameZh &&
      other.maxCoverageRatio == maxCoverageRatio &&
      other.minGapMs == minGapMs &&
      other.minClipDurationMs == minClipDurationMs &&
      other.maxClipDurationMs == maxClipDurationMs &&
      other.hookProtectMs == hookProtectMs &&
      other.jCutLeadMs == jCutLeadMs &&
      other.lCutTrailMs == lCutTrailMs &&
      other.fps == fps;

  @override
  int get hashCode => Object.hash(
    id,
    preset,
    nameEn,
    nameZh,
    maxCoverageRatio,
    minGapMs,
    minClipDurationMs,
    maxClipDurationMs,
    hookProtectMs,
    jCutLeadMs,
    lCutTrailMs,
    fps,
  );

  @override
  String toString() =>
      'BrollInsertConfig(id: $id, preset: ${preset.id}, '
      'coverage: $maxCoverageRatio, gap: $minGapMs, hook: $hookProtectMs, '
      'fps: $fps)';

  static int _positive(int value, String name) {
    requirePositiveInt(value, name);
    return value;
  }

  static int _nonNegative(int value, String name) {
    requireNonNegativeInt(value, name);
    return value;
  }

  /// Accept `(0, 1]`.
  static double _coverageRatio(double value, String name) {
    final canonical = canonicalDouble(value, name);
    if (canonical <= 0 || canonical > 1) {
      throw ArgumentError.value(value, name, 'must be in (0, 1]');
    }
    return canonical;
  }
}

/// Canonicalize [fps] onto the supported catalog, accepting NTSC
/// fractional equivalents such as `24000 / 1001`.
double canonicalizeFps(double fps) {
  requirePositive(fps, 'fps');
  for (final legal in BrollInsertConfig.supportedFps) {
    if ((fps - legal).abs() <= BrollInsertConfig.fpsMatchTolerance) {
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
/// [minMs]. Used so hook protection cannot be rounded downward into
/// the protected window.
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
