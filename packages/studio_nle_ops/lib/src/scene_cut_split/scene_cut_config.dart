/// Built-in scene-cut sensitivity presets and validated planner
/// configuration. Web-safe: no dart:io.
library;

import 'scene_cut_split_json.dart';

/// Catalogued sensitivity grades for [SceneCutDetectorPlanner].
///
/// Identifiers are stable snake_case wire keys matching the Increment
/// 20.02 brief.
enum SceneCutSensitivityPreset {
  /// Fast-cut music-video / MV pacing (low threshold, short shots).
  fastCutMusicVideo(
    'fast_cut_music_video',
    'Fast Cut Music Video',
    '快节奏 MV 切点',
  ),

  /// Balanced editorial cutting.
  standardEditorial('standard_editorial', 'Standard Editorial', '标准剪辑切点'),

  /// Conservative long-take cutting (high threshold, long shots).
  conservativeLongTake(
    'conservative_long_take',
    'Conservative Long Take',
    '长镜头保守切点',
  );

  const SceneCutSensitivityPreset(this.id, this.nameEn, this.nameZh);

  /// Stable wire name, e.g. `standard_editorial`.
  final String id;

  /// Short English display name.
  final String nameEn;

  /// Short Chinese display name.
  final String nameZh;

  static const List<SceneCutSensitivityPreset> catalog =
      <SceneCutSensitivityPreset>[
        SceneCutSensitivityPreset.fastCutMusicVideo,
        SceneCutSensitivityPreset.standardEditorial,
        SceneCutSensitivityPreset.conservativeLongTake,
      ];

  static SceneCutSensitivityPreset fromId(String id) {
    for (final value in SceneCutSensitivityPreset.values) {
      if (value.id == id) return value;
    }
    throw ArgumentError.value(
      id,
      'preset',
      'unknown scene-cut sensitivity preset',
    );
  }

  static SceneCutSensitivityPreset fromJson(Object? json) {
    if (json is! String) {
      throw ArgumentError.value(json, 'preset', 'must be a string');
    }
    return fromId(json);
  }
}

/// Immutable, validated parameters that drive [SceneCutDetectorPlanner].
final class SceneCutConfig {
  SceneCutConfig({
    required String id,
    required this.preset,
    required String nameEn,
    required String nameZh,
    required double sceneScoreThreshold,
    required double dissolveThreshold,
    int dissolveMinFrames = defaultDissolveMinFrames,
    required int minShotDurationMs,
    required int flashDebounceWindowMs,
    double flashLumaHighThreshold = defaultFlashLumaHighThreshold,
    double flashLumaLowThreshold = defaultFlashLumaLowThreshold,
    double fps = defaultFps,
  }) : id = requireNonEmptyString(id, 'id'),
       nameEn = requireNonEmptyString(nameEn, 'nameEn'),
       nameZh = requireNonEmptyString(nameZh, 'nameZh'),
       sceneScoreThreshold = _unitOpenClosed(
         sceneScoreThreshold,
         'sceneScoreThreshold',
       ),
       dissolveThreshold = canonicalDouble(
         dissolveThreshold,
         'dissolveThreshold',
       ),
       dissolveMinFrames = _positive(dissolveMinFrames, 'dissolveMinFrames'),
       minShotDurationMs = _positive(minShotDurationMs, 'minShotDurationMs'),
       flashDebounceWindowMs = _nonNegative(
         flashDebounceWindowMs,
         'flashDebounceWindowMs',
       ),
       flashLumaHighThreshold = _unitClosed(
         flashLumaHighThreshold,
         'flashLumaHighThreshold',
       ),
       flashLumaLowThreshold = _unitClosed(
         flashLumaLowThreshold,
         'flashLumaLowThreshold',
       ),
       fps = canonicalizeFps(fps) {
    if (this.dissolveThreshold <= 0 ||
        this.dissolveThreshold >= this.sceneScoreThreshold) {
      throw ArgumentError.value(
        this.dissolveThreshold,
        'dissolveThreshold',
        'must be in (0, sceneScoreThreshold) '
            '(sceneScoreThreshold=${this.sceneScoreThreshold})',
      );
    }
    if (this.flashLumaLowThreshold >= this.flashLumaHighThreshold) {
      throw ArgumentError.value(
        this.flashLumaLowThreshold,
        'flashLumaLowThreshold',
        'must be < flashLumaHighThreshold '
            '(${this.flashLumaHighThreshold})',
      );
    }
  }

  /// Fast-cut music-video sensitivity.
  factory SceneCutConfig.fastCutMusicVideo() =>
      SceneCutConfig.forPreset(SceneCutSensitivityPreset.fastCutMusicVideo);

  /// Balanced editorial sensitivity.
  factory SceneCutConfig.standardEditorial() =>
      SceneCutConfig.forPreset(SceneCutSensitivityPreset.standardEditorial);

  /// Conservative long-take sensitivity.
  factory SceneCutConfig.conservativeLongTake() =>
      SceneCutConfig.forPreset(SceneCutSensitivityPreset.conservativeLongTake);

  /// Build the catalogued preset identified by [preset].
  factory SceneCutConfig.forPreset(SceneCutSensitivityPreset preset) {
    switch (preset) {
      case SceneCutSensitivityPreset.fastCutMusicVideo:
        return SceneCutConfig(
          id: preset.id,
          preset: preset,
          nameEn: preset.nameEn,
          nameZh: preset.nameZh,
          sceneScoreThreshold: 0.24,
          dissolveThreshold: 0.10,
          dissolveMinFrames: defaultDissolveMinFrames,
          minShotDurationMs: 500,
          flashDebounceWindowMs: 120,
          flashLumaHighThreshold: defaultFlashLumaHighThreshold,
          flashLumaLowThreshold: defaultFlashLumaLowThreshold,
          fps: defaultFps,
        );
      case SceneCutSensitivityPreset.standardEditorial:
        return SceneCutConfig(
          id: preset.id,
          preset: preset,
          nameEn: preset.nameEn,
          nameZh: preset.nameZh,
          sceneScoreThreshold: 0.35,
          dissolveThreshold: 0.14,
          dissolveMinFrames: defaultDissolveMinFrames,
          minShotDurationMs: 1000,
          flashDebounceWindowMs: 200,
          flashLumaHighThreshold: defaultFlashLumaHighThreshold,
          flashLumaLowThreshold: defaultFlashLumaLowThreshold,
          fps: defaultFps,
        );
      case SceneCutSensitivityPreset.conservativeLongTake:
        return SceneCutConfig(
          id: preset.id,
          preset: preset,
          nameEn: preset.nameEn,
          nameZh: preset.nameZh,
          sceneScoreThreshold: 0.50,
          dissolveThreshold: 0.20,
          dissolveMinFrames: defaultDissolveMinFrames,
          minShotDurationMs: 2500,
          flashDebounceWindowMs: 300,
          flashLumaHighThreshold: defaultFlashLumaHighThreshold,
          flashLumaLowThreshold: defaultFlashLumaLowThreshold,
          fps: defaultFps,
        );
    }
  }

  /// Build the catalogued preset identified by its stable wire [id].
  factory SceneCutConfig.byId(String id) =>
      SceneCutConfig.forPreset(SceneCutSensitivityPreset.fromId(id));

  /// The three catalogued presets, in enum declaration order.
  static List<SceneCutConfig> get builtInPresets => [
    SceneCutConfig.fastCutMusicVideo(),
    SceneCutConfig.standardEditorial(),
    SceneCutConfig.conservativeLongTake(),
  ];

  static const defaultDissolveMinFrames = 3;
  static const defaultFlashLumaHighThreshold = 0.92;
  static const defaultFlashLumaLowThreshold = 0.08;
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
    'dissolveMinFrames',
    'dissolveThreshold',
    'flashDebounceWindowMs',
    'flashLumaHighThreshold',
    'flashLumaLowThreshold',
    'fps',
    'id',
    'minShotDurationMs',
    'nameEn',
    'nameZh',
    'preset',
    'sceneScoreThreshold',
  ];

  /// Stable configuration identifier (the preset wire key for catalog
  /// entries).
  final String id;

  /// Catalog sensitivity this config was built from, or a preset used
  /// as the template for a customized copy.
  final SceneCutSensitivityPreset preset;

  /// Short English display name.
  final String nameEn;

  /// Short Chinese display name.
  final String nameZh;

  /// Hard-cut scene-change threshold in `(0, 1]`.
  final double sceneScoreThreshold;

  /// Mid-amplitude dissolve threshold in `(0, sceneScoreThreshold)`.
  final double dissolveThreshold;

  /// Minimum consecutive mid-amplitude frames required to classify a
  /// dissolve.
  final int dissolveMinFrames;

  /// Minimum accepted shot duration, in milliseconds.
  final int minShotDurationMs;

  /// Flash-white / flash-black debounce window, in milliseconds.
  final int flashDebounceWindowMs;

  /// Average luma at or above which a high-score frame is treated as a
  /// flash-white transient.
  final double flashLumaHighThreshold;

  /// Average luma at or below which a high-score frame is treated as a
  /// flash-black transient.
  final double flashLumaLowThreshold;

  /// Frame rate used to snap cut timestamps to frame boundaries.
  final double fps;

  /// Snap a millisecond timestamp to the nearest frame boundary of
  /// [fps]: `round(t * fps) / fps`, returned in integer milliseconds.
  int alignTimestampMs(int timestampMs) =>
      alignTimestampMsToFps(timestampMs, fps);

  /// Duration of a single frame, rounded to the nearest millisecond.
  int get frameDurationMs {
    final duration = canonicalDouble(1000.0 / fps, 'frameDurationMs');
    final rounded = duration.round();
    return rounded < 1 ? 1 : rounded;
  }

  SceneCutConfig copyWith({
    String? id,
    SceneCutSensitivityPreset? preset,
    String? nameEn,
    String? nameZh,
    double? sceneScoreThreshold,
    double? dissolveThreshold,
    int? dissolveMinFrames,
    int? minShotDurationMs,
    int? flashDebounceWindowMs,
    double? flashLumaHighThreshold,
    double? flashLumaLowThreshold,
    double? fps,
  }) {
    return SceneCutConfig(
      id: id ?? this.id,
      preset: preset ?? this.preset,
      nameEn: nameEn ?? this.nameEn,
      nameZh: nameZh ?? this.nameZh,
      sceneScoreThreshold: sceneScoreThreshold ?? this.sceneScoreThreshold,
      dissolveThreshold: dissolveThreshold ?? this.dissolveThreshold,
      dissolveMinFrames: dissolveMinFrames ?? this.dissolveMinFrames,
      minShotDurationMs: minShotDurationMs ?? this.minShotDurationMs,
      flashDebounceWindowMs:
          flashDebounceWindowMs ?? this.flashDebounceWindowMs,
      flashLumaHighThreshold:
          flashLumaHighThreshold ?? this.flashLumaHighThreshold,
      flashLumaLowThreshold:
          flashLumaLowThreshold ?? this.flashLumaLowThreshold,
      fps: fps ?? this.fps,
    );
  }

  Map<String, Object?> toJson() => {
    'dissolveMinFrames': dissolveMinFrames,
    'dissolveThreshold': canonicalDouble(
      dissolveThreshold,
      'dissolveThreshold',
    ),
    'flashDebounceWindowMs': flashDebounceWindowMs,
    'flashLumaHighThreshold': canonicalDouble(
      flashLumaHighThreshold,
      'flashLumaHighThreshold',
    ),
    'flashLumaLowThreshold': canonicalDouble(
      flashLumaLowThreshold,
      'flashLumaLowThreshold',
    ),
    'fps': canonicalDouble(fps, 'fps'),
    'id': id,
    'minShotDurationMs': minShotDurationMs,
    'nameEn': nameEn,
    'nameZh': nameZh,
    'preset': preset.id,
    'sceneScoreThreshold': canonicalDouble(
      sceneScoreThreshold,
      'sceneScoreThreshold',
    ),
  };

  String toCanonicalJson() => encodeCanonicalJson(toJson());

  factory SceneCutConfig.fromJson(Map<String, Object?> json) {
    return SceneCutConfig(
      id: requireJsonString(json, 'id'),
      preset: SceneCutSensitivityPreset.fromJson(json['preset']),
      nameEn: requireJsonString(json, 'nameEn'),
      nameZh: requireJsonString(json, 'nameZh'),
      sceneScoreThreshold: requireJsonFinite(json, 'sceneScoreThreshold'),
      dissolveThreshold: requireJsonFinite(json, 'dissolveThreshold'),
      dissolveMinFrames: requireJsonInt(json, 'dissolveMinFrames'),
      minShotDurationMs: requireJsonInt(json, 'minShotDurationMs'),
      flashDebounceWindowMs: requireJsonInt(json, 'flashDebounceWindowMs'),
      flashLumaHighThreshold: requireJsonFinite(json, 'flashLumaHighThreshold'),
      flashLumaLowThreshold: requireJsonFinite(json, 'flashLumaLowThreshold'),
      fps: requireJsonFinite(json, 'fps'),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is SceneCutConfig &&
      other.id == id &&
      other.preset == preset &&
      other.nameEn == nameEn &&
      other.nameZh == nameZh &&
      other.sceneScoreThreshold == sceneScoreThreshold &&
      other.dissolveThreshold == dissolveThreshold &&
      other.dissolveMinFrames == dissolveMinFrames &&
      other.minShotDurationMs == minShotDurationMs &&
      other.flashDebounceWindowMs == flashDebounceWindowMs &&
      other.flashLumaHighThreshold == flashLumaHighThreshold &&
      other.flashLumaLowThreshold == flashLumaLowThreshold &&
      other.fps == fps;

  @override
  int get hashCode => Object.hash(
    id,
    preset,
    nameEn,
    nameZh,
    sceneScoreThreshold,
    dissolveThreshold,
    dissolveMinFrames,
    minShotDurationMs,
    flashDebounceWindowMs,
    flashLumaHighThreshold,
    flashLumaLowThreshold,
    fps,
  );

  @override
  String toString() =>
      'SceneCutConfig(id: $id, preset: ${preset.id}, '
      'threshold: $sceneScoreThreshold, minShot: $minShotDurationMs, '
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
  static double _unitOpenClosed(double value, String name) {
    final canonical = canonicalDouble(value, name);
    if (canonical <= 0 || canonical > 1) {
      throw ArgumentError.value(value, name, 'must be in (0, 1]');
    }
    return canonical;
  }

  /// Accept `[0, 1]`.
  static double _unitClosed(double value, String name) {
    requireInRange(value, name, 0, 1);
    return canonicalDouble(value, name);
  }
}

/// Canonicalize [fps] onto the supported catalog, accepting NTSC
/// fractional equivalents such as `24000 / 1001`.
double canonicalizeFps(double fps) {
  requirePositive(fps, 'fps');
  for (final legal in SceneCutConfig.supportedFps) {
    if ((fps - legal).abs() <= SceneCutConfig.fpsMatchTolerance) {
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
