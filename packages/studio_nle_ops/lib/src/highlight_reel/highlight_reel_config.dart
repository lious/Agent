/// Built-in highlight-reel presets, signal weights, and validated
/// planner configuration. Web-safe: no dart:io.
library;

import 'highlight_reel_json.dart';

/// Catalogued target-duration presets for a highlight reel.
///
/// Identifiers are stable snake_case wire keys matching the Increment
/// 19.02 brief.
enum HighlightReelPresetKind {
  /// TikTok / Douyin 30-second hook reel.
  tiktok30sHook('tiktok_30s_hook', 'TikTok 30s Hook', '抖音快节奏 30 秒高光'),

  /// YouTube Shorts 60-second vertical highlight.
  youtubeShorts60s('youtube_shorts_60s', 'YouTube Shorts 60s', '60 秒竖屏高光'),

  /// 90-second narrative trailer (Hook → Build → Climax → CTA).
  trailer90sArc('trailer_90s_arc', 'Trailer 90s Arc', '90 秒完整叙事预告片');

  const HighlightReelPresetKind(this.id, this.nameEn, this.nameZh);

  /// Stable wire name, e.g. `tiktok_30s_hook`.
  final String id;

  /// Short English display name.
  final String nameEn;

  /// Short Chinese display name.
  final String nameZh;

  static const List<HighlightReelPresetKind> catalog =
      <HighlightReelPresetKind>[
        HighlightReelPresetKind.tiktok30sHook,
        HighlightReelPresetKind.youtubeShorts60s,
        HighlightReelPresetKind.trailer90sArc,
      ];

  static HighlightReelPresetKind fromId(String id) {
    for (final value in HighlightReelPresetKind.values) {
      if (value.id == id) return value;
    }
    throw ArgumentError.value(id, 'kind', 'unknown highlight reel preset');
  }

  static HighlightReelPresetKind fromJson(Object? json) {
    if (json is! String) {
      throw ArgumentError.value(json, 'kind', 'must be a string');
    }
    return fromId(json);
  }
}

/// Four-dimensional scoring weights for highlight-candidate ranking.
///
/// Every component is finite and non-negative, and the total weight
/// must be strictly positive. [normalized] returns a copy whose
/// components sum to `1.0`.
final class HighlightSignalWeights {
  HighlightSignalWeights({
    double audioEnergyWeight = defaultAudioEnergyWeight,
    double visualMotionWeight = defaultVisualMotionWeight,
    double subtitleKeywordWeight = defaultSubtitleKeywordWeight,
    double manualStarWeight = defaultManualStarWeight,
  }) : audioEnergyWeight = canonicalDouble(
         audioEnergyWeight,
         'audioEnergyWeight',
       ),
       visualMotionWeight = canonicalDouble(
         visualMotionWeight,
         'visualMotionWeight',
       ),
       subtitleKeywordWeight = canonicalDouble(
         subtitleKeywordWeight,
         'subtitleKeywordWeight',
       ),
       manualStarWeight = canonicalDouble(
         manualStarWeight,
         'manualStarWeight',
       ) {
    _validate(
      audioEnergyWeight: this.audioEnergyWeight,
      visualMotionWeight: this.visualMotionWeight,
      subtitleKeywordWeight: this.subtitleKeywordWeight,
      manualStarWeight: this.manualStarWeight,
    );
  }

  /// Default catalog weights (already sum to `1.0`).
  static const defaultAudioEnergyWeight = 0.35;
  static const defaultVisualMotionWeight = 0.30;
  static const defaultSubtitleKeywordWeight = 0.20;
  static const defaultManualStarWeight = 0.15;

  static const jsonKeys = <String>[
    'audioEnergyWeight',
    'manualStarWeight',
    'subtitleKeywordWeight',
    'visualMotionWeight',
  ];

  /// Weight applied to the audio-energy signal.
  final double audioEnergyWeight;

  /// Weight applied to the visual-motion / scene-change signal.
  final double visualMotionWeight;

  /// Weight applied to subtitle / keyword hit strength.
  final double subtitleKeywordWeight;

  /// Weight applied to a manual star / favourite score.
  final double manualStarWeight;

  /// Sum of the four raw weights. Always finite and `> 0`.
  double get totalWeight => canonicalDouble(
    audioEnergyWeight +
        visualMotionWeight +
        subtitleKeywordWeight +
        manualStarWeight,
    'totalWeight',
  );

  double get normalizedAudioEnergyWeight => _normalized(audioEnergyWeight);

  double get normalizedVisualMotionWeight => _normalized(visualMotionWeight);

  double get normalizedSubtitleKeywordWeight =>
      _normalized(subtitleKeywordWeight);

  double get normalizedManualStarWeight => _normalized(manualStarWeight);

  /// A copy of these weights scaled so the four components sum to `1.0`.
  HighlightSignalWeights get normalized => HighlightSignalWeights(
    audioEnergyWeight: normalizedAudioEnergyWeight,
    visualMotionWeight: normalizedVisualMotionWeight,
    subtitleKeywordWeight: normalizedSubtitleKeywordWeight,
    manualStarWeight: normalizedManualStarWeight,
  );

  double _normalized(double weight) =>
      canonicalDouble(weight / totalWeight, 'normalizedWeight');

  /// Weighted composite of four `[0, 1]` signals, itself in `[0, 1]`.
  double compositeScore({
    required double audioEnergy,
    required double visualMotion,
    required double subtitleKeywordScore,
    required double manualStarScore,
  }) {
    final score = canonicalDouble(
      audioEnergy * normalizedAudioEnergyWeight +
          visualMotion * normalizedVisualMotionWeight +
          subtitleKeywordScore * normalizedSubtitleKeywordWeight +
          manualStarScore * normalizedManualStarWeight,
      'compositeScore',
    );
    if (score < 0) return 0;
    if (score > 1) return 1;
    return score;
  }

  static void _validate({
    required double audioEnergyWeight,
    required double visualMotionWeight,
    required double subtitleKeywordWeight,
    required double manualStarWeight,
  }) {
    requireNonNegative(audioEnergyWeight, 'audioEnergyWeight');
    requireNonNegative(visualMotionWeight, 'visualMotionWeight');
    requireNonNegative(subtitleKeywordWeight, 'subtitleKeywordWeight');
    requireNonNegative(manualStarWeight, 'manualStarWeight');
    final total =
        audioEnergyWeight +
        visualMotionWeight +
        subtitleKeywordWeight +
        manualStarWeight;
    if (!total.isFinite || total <= 0) {
      throw ArgumentError.value(
        total,
        'weights',
        'must have a finite positive total',
      );
    }
  }

  HighlightSignalWeights copyWith({
    double? audioEnergyWeight,
    double? visualMotionWeight,
    double? subtitleKeywordWeight,
    double? manualStarWeight,
  }) {
    return HighlightSignalWeights(
      audioEnergyWeight: audioEnergyWeight ?? this.audioEnergyWeight,
      visualMotionWeight: visualMotionWeight ?? this.visualMotionWeight,
      subtitleKeywordWeight:
          subtitleKeywordWeight ?? this.subtitleKeywordWeight,
      manualStarWeight: manualStarWeight ?? this.manualStarWeight,
    );
  }

  Map<String, Object?> toJson() => {
    'audioEnergyWeight': canonicalDouble(
      audioEnergyWeight,
      'audioEnergyWeight',
    ),
    'manualStarWeight': canonicalDouble(manualStarWeight, 'manualStarWeight'),
    'subtitleKeywordWeight': canonicalDouble(
      subtitleKeywordWeight,
      'subtitleKeywordWeight',
    ),
    'visualMotionWeight': canonicalDouble(
      visualMotionWeight,
      'visualMotionWeight',
    ),
  };

  String toCanonicalJson() => encodeCanonicalJson(toJson());

  factory HighlightSignalWeights.fromJson(Map<String, Object?> json) =>
      HighlightSignalWeights(
        audioEnergyWeight: requireJsonFinite(json, 'audioEnergyWeight'),
        visualMotionWeight: requireJsonFinite(json, 'visualMotionWeight'),
        subtitleKeywordWeight: requireJsonFinite(json, 'subtitleKeywordWeight'),
        manualStarWeight: requireJsonFinite(json, 'manualStarWeight'),
      );

  @override
  bool operator ==(Object other) =>
      other is HighlightSignalWeights &&
      other.audioEnergyWeight == audioEnergyWeight &&
      other.visualMotionWeight == visualMotionWeight &&
      other.subtitleKeywordWeight == subtitleKeywordWeight &&
      other.manualStarWeight == manualStarWeight;

  @override
  int get hashCode => Object.hash(
    audioEnergyWeight,
    visualMotionWeight,
    subtitleKeywordWeight,
    manualStarWeight,
  );

  @override
  String toString() =>
      'HighlightSignalWeights(audio: $audioEnergyWeight, '
      'visual: $visualMotionWeight, keyword: $subtitleKeywordWeight, '
      'star: $manualStarWeight)';
}

/// Immutable, validated parameters that drive [HighlightReelPlanner].
final class HighlightReelConfig {
  HighlightReelConfig({
    required String id,
    required this.kind,
    required String nameEn,
    required String nameZh,
    required int targetDurationMs,
    this.pinGoldenHookFirst = true,
    int goldenHookMaxDurationMs = defaultGoldenHookMaxDurationMs,
    required int minSegmentDurationMs,
    required int maxSegmentDurationMs,
    HighlightSignalWeights? weights,
    required int transitionOverlapMs,
    int mergeGapMs = defaultMergeGapMs,
  }) : id = requireNonEmptyString(id, 'id'),
       nameEn = requireNonEmptyString(nameEn, 'nameEn'),
       nameZh = requireNonEmptyString(nameZh, 'nameZh'),
       targetDurationMs = _positive(targetDurationMs, 'targetDurationMs'),
       goldenHookMaxDurationMs = _positive(
         goldenHookMaxDurationMs,
         'goldenHookMaxDurationMs',
       ),
       minSegmentDurationMs = _positive(
         minSegmentDurationMs,
         'minSegmentDurationMs',
       ),
       maxSegmentDurationMs = _positive(
         maxSegmentDurationMs,
         'maxSegmentDurationMs',
       ),
       weights = weights ?? HighlightSignalWeights(),
       transitionOverlapMs = _nonNegative(
         transitionOverlapMs,
         'transitionOverlapMs',
       ),
       mergeGapMs = _nonNegative(mergeGapMs, 'mergeGapMs') {
    if (this.goldenHookMaxDurationMs > this.targetDurationMs) {
      throw ArgumentError.value(
        this.goldenHookMaxDurationMs,
        'goldenHookMaxDurationMs',
        'must be <= targetDurationMs (${this.targetDurationMs})',
      );
    }
    if (this.maxSegmentDurationMs < this.minSegmentDurationMs) {
      throw ArgumentError.value(
        this.maxSegmentDurationMs,
        'maxSegmentDurationMs',
        'must be >= minSegmentDurationMs (${this.minSegmentDurationMs})',
      );
    }
    if (this.transitionOverlapMs >= this.minSegmentDurationMs) {
      throw ArgumentError.value(
        this.transitionOverlapMs,
        'transitionOverlapMs',
        'must be < minSegmentDurationMs (${this.minSegmentDurationMs})',
      );
    }
    if (this.goldenHookMaxDurationMs < this.minSegmentDurationMs) {
      throw ArgumentError.value(
        this.goldenHookMaxDurationMs,
        'goldenHookMaxDurationMs',
        'must be >= minSegmentDurationMs (${this.minSegmentDurationMs})',
      );
    }
  }

  /// TikTok / Douyin 30-second hook reel.
  factory HighlightReelConfig.tiktok30sHook() =>
      HighlightReelConfig.forKind(HighlightReelPresetKind.tiktok30sHook);

  /// YouTube Shorts 60-second vertical highlight.
  factory HighlightReelConfig.youtubeShorts60s() =>
      HighlightReelConfig.forKind(HighlightReelPresetKind.youtubeShorts60s);

  /// 90-second narrative trailer.
  factory HighlightReelConfig.trailer90sArc() =>
      HighlightReelConfig.forKind(HighlightReelPresetKind.trailer90sArc);

  /// Build the catalogued preset identified by [kind].
  factory HighlightReelConfig.forKind(HighlightReelPresetKind kind) {
    switch (kind) {
      case HighlightReelPresetKind.tiktok30sHook:
        return HighlightReelConfig(
          id: kind.id,
          kind: kind,
          nameEn: kind.nameEn,
          nameZh: kind.nameZh,
          targetDurationMs: 30000,
          pinGoldenHookFirst: true,
          goldenHookMaxDurationMs: defaultGoldenHookMaxDurationMs,
          minSegmentDurationMs: 1500,
          maxSegmentDurationMs: 5000,
          weights: HighlightSignalWeights(),
          transitionOverlapMs: 200,
          mergeGapMs: defaultMergeGapMs,
        );
      case HighlightReelPresetKind.youtubeShorts60s:
        return HighlightReelConfig(
          id: kind.id,
          kind: kind,
          nameEn: kind.nameEn,
          nameZh: kind.nameZh,
          targetDurationMs: 60000,
          pinGoldenHookFirst: true,
          goldenHookMaxDurationMs: defaultGoldenHookMaxDurationMs,
          minSegmentDurationMs: 2000,
          maxSegmentDurationMs: 8000,
          weights: HighlightSignalWeights(),
          transitionOverlapMs: 250,
          mergeGapMs: defaultMergeGapMs,
        );
      case HighlightReelPresetKind.trailer90sArc:
        return HighlightReelConfig(
          id: kind.id,
          kind: kind,
          nameEn: kind.nameEn,
          nameZh: kind.nameZh,
          targetDurationMs: 90000,
          pinGoldenHookFirst: true,
          goldenHookMaxDurationMs: defaultGoldenHookMaxDurationMs,
          minSegmentDurationMs: 2500,
          maxSegmentDurationMs: 12000,
          weights: HighlightSignalWeights(),
          transitionOverlapMs: 300,
          mergeGapMs: defaultMergeGapMs,
        );
    }
  }

  /// Look up a built-in preset by its stable [id] wire key.
  factory HighlightReelConfig.byId(String id) =>
      HighlightReelConfig.forKind(HighlightReelPresetKind.fromId(id));

  /// The three catalogued presets, in enum declaration order.
  static List<HighlightReelConfig> get builtInPresets => [
    HighlightReelConfig.tiktok30sHook(),
    HighlightReelConfig.youtubeShorts60s(),
    HighlightReelConfig.trailer90sArc(),
  ];

  static const defaultGoldenHookMaxDurationMs = 3000;
  static const defaultMergeGapMs = 300;

  static const jsonKeys = <String>[
    'goldenHookMaxDurationMs',
    'id',
    'kind',
    'maxSegmentDurationMs',
    'mergeGapMs',
    'minSegmentDurationMs',
    'nameEn',
    'nameZh',
    'pinGoldenHookFirst',
    'targetDurationMs',
    'transitionOverlapMs',
    'weights',
  ];

  /// Stable configuration identifier (the preset wire key for catalog
  /// entries).
  final String id;

  /// Catalog kind this config was built from, or a kind used as the
  /// template for a customized copy.
  final HighlightReelPresetKind kind;

  /// Short English display name.
  final String nameEn;

  /// Short Chinese display name.
  final String nameZh;

  /// Target highlight-reel duration, in integer milliseconds.
  final int targetDurationMs;

  /// When `true`, a golden hook no longer than
  /// [goldenHookMaxDurationMs] is forced to the front of the reel.
  final bool pinGoldenHookFirst;

  /// Maximum duration of the pinned hook, in milliseconds.
  final int goldenHookMaxDurationMs;

  /// Shortest allowed selected (or expanded) segment, in milliseconds.
  final int minSegmentDurationMs;

  /// Longest allowed selected (or cropped) segment, in milliseconds.
  final int maxSegmentDurationMs;

  /// Four-dimensional scoring weights.
  final HighlightSignalWeights weights;

  /// Requested transition overlap between adjacent selected segments,
  /// in milliseconds. The compiled FFmpeg graph uses hard-cut
  /// `concat` so this value is a downstream xfade budget and a
  /// segment-length guardrail, not a change to reel timestamps.
  final int transitionOverlapMs;

  /// Maximum gap, in milliseconds, at which neighbouring candidates
  /// are merged into one segment.
  final int mergeGapMs;

  static int _positive(int value, String name) {
    requirePositiveInt(value, name);
    return value;
  }

  static int _nonNegative(int value, String name) {
    requireNonNegativeInt(value, name);
    return value;
  }

  HighlightReelConfig copyWith({
    String? id,
    HighlightReelPresetKind? kind,
    String? nameEn,
    String? nameZh,
    int? targetDurationMs,
    bool? pinGoldenHookFirst,
    int? goldenHookMaxDurationMs,
    int? minSegmentDurationMs,
    int? maxSegmentDurationMs,
    HighlightSignalWeights? weights,
    int? transitionOverlapMs,
    int? mergeGapMs,
  }) {
    return HighlightReelConfig(
      id: id ?? this.id,
      kind: kind ?? this.kind,
      nameEn: nameEn ?? this.nameEn,
      nameZh: nameZh ?? this.nameZh,
      targetDurationMs: targetDurationMs ?? this.targetDurationMs,
      pinGoldenHookFirst: pinGoldenHookFirst ?? this.pinGoldenHookFirst,
      goldenHookMaxDurationMs:
          goldenHookMaxDurationMs ?? this.goldenHookMaxDurationMs,
      minSegmentDurationMs: minSegmentDurationMs ?? this.minSegmentDurationMs,
      maxSegmentDurationMs: maxSegmentDurationMs ?? this.maxSegmentDurationMs,
      weights: weights ?? this.weights,
      transitionOverlapMs: transitionOverlapMs ?? this.transitionOverlapMs,
      mergeGapMs: mergeGapMs ?? this.mergeGapMs,
    );
  }

  Map<String, Object?> toJson() => {
    'goldenHookMaxDurationMs': goldenHookMaxDurationMs,
    'id': id,
    'kind': kind.id,
    'maxSegmentDurationMs': maxSegmentDurationMs,
    'mergeGapMs': mergeGapMs,
    'minSegmentDurationMs': minSegmentDurationMs,
    'nameEn': nameEn,
    'nameZh': nameZh,
    'pinGoldenHookFirst': pinGoldenHookFirst,
    'targetDurationMs': targetDurationMs,
    'transitionOverlapMs': transitionOverlapMs,
    'weights': weights.toJson(),
  };

  String toCanonicalJson() => encodeCanonicalJson(toJson());

  factory HighlightReelConfig.fromJson(Map<String, Object?> json) {
    return HighlightReelConfig(
      id: requireJsonString(json, 'id'),
      kind: HighlightReelPresetKind.fromJson(json['kind']),
      nameEn: requireJsonString(json, 'nameEn'),
      nameZh: requireJsonString(json, 'nameZh'),
      targetDurationMs: requireJsonInt(json, 'targetDurationMs'),
      pinGoldenHookFirst: requireJsonBool(json, 'pinGoldenHookFirst'),
      goldenHookMaxDurationMs: requireJsonInt(json, 'goldenHookMaxDurationMs'),
      minSegmentDurationMs: requireJsonInt(json, 'minSegmentDurationMs'),
      maxSegmentDurationMs: requireJsonInt(json, 'maxSegmentDurationMs'),
      weights: HighlightSignalWeights.fromJson(requireJsonMap(json, 'weights')),
      transitionOverlapMs: requireJsonInt(json, 'transitionOverlapMs'),
      mergeGapMs: requireJsonInt(json, 'mergeGapMs'),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is HighlightReelConfig &&
      other.id == id &&
      other.kind == kind &&
      other.nameEn == nameEn &&
      other.nameZh == nameZh &&
      other.targetDurationMs == targetDurationMs &&
      other.pinGoldenHookFirst == pinGoldenHookFirst &&
      other.goldenHookMaxDurationMs == goldenHookMaxDurationMs &&
      other.minSegmentDurationMs == minSegmentDurationMs &&
      other.maxSegmentDurationMs == maxSegmentDurationMs &&
      other.weights == weights &&
      other.transitionOverlapMs == transitionOverlapMs &&
      other.mergeGapMs == mergeGapMs;

  @override
  int get hashCode => Object.hash(
    id,
    kind,
    nameEn,
    nameZh,
    targetDurationMs,
    pinGoldenHookFirst,
    goldenHookMaxDurationMs,
    minSegmentDurationMs,
    maxSegmentDurationMs,
    weights,
    transitionOverlapMs,
    mergeGapMs,
  );

  @override
  String toString() =>
      'HighlightReelConfig(id: $id, kind: ${kind.id}, '
      'target: $targetDurationMs ms, pinHook: $pinGoldenHookFirst)';
}
