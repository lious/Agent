/// Immutable highlight-reel plan, coverage statistics, bidirectional
/// time mapping, and the compiled FFmpeg `trim` / `atrim` / `concat`
/// filter graph. Web-safe: no dart:io.
library;

import 'highlight_reel_config.dart';
import 'highlight_reel_json.dart';
import 'highlight_reel_models.dart';

/// Compiled result of [HighlightReelPlanner]: selected segments in
/// Hook → Build → Climax → CTA order, coverage / budget ratios, a
/// source ↔ reel map, and a deterministic FFmpeg filter graph.
final class HighlightReelPlan {
  HighlightReelPlan({
    required this.config,
    required int sourceTotalDurationMs,
    required List<HighlightSelectedSegment> segments,
    required int droppedCandidateCount,
    required int mergedCandidateCount,
    required this.hasPinnedHook,
    String? ffmpegFilterGraph,
  }) : sourceTotalDurationMs = _validateSource(sourceTotalDurationMs),
       segments = unmodifiableList(segments),
       droppedCandidateCount = _nonNegative(
         droppedCandidateCount,
         'droppedCandidateCount',
       ),
       mergedCandidateCount = _nonNegative(
         mergedCandidateCount,
         'mergedCandidateCount',
       ),
       ffmpegFilterGraph =
           ffmpegFilterGraph ?? compileFfmpegFilterGraph(segments),
       timeMappings = unmodifiableList([
         for (final segment in segments)
           HighlightTimeMappingEntry.fromSegment(segment),
       ]) {
    _validateSegments(
      config,
      this.sourceTotalDurationMs,
      this.segments,
      this.ffmpegFilterGraph,
      hasPinnedHook,
    );
  }

  static const jsonKeys = <String>[
    'budgetUtilizationRatio',
    'config',
    'droppedCandidateCount',
    'ffmpegFilterGraph',
    'hasPinnedHook',
    'mergedCandidateCount',
    'segments',
    'sourceCoverageRatio',
    'sourceTotalDurationMs',
    'timeMappings',
    'totalReelDurationMs',
  ];

  final HighlightReelConfig config;
  final int sourceTotalDurationMs;
  final List<HighlightSelectedSegment> segments;
  final List<HighlightTimeMappingEntry> timeMappings;
  final int droppedCandidateCount;
  final int mergedCandidateCount;
  final bool hasPinnedHook;

  /// Deterministic FFmpeg `-filter_complex` graph ending in
  /// `[outv][outa]`. Empty when no segment was selected.
  final String ffmpegFilterGraph;

  /// Sum of selected reel durations (hard-cut concat), in milliseconds.
  int get totalReelDurationMs => segments.isEmpty ? 0 : segments.last.reelEndMs;

  /// Selected source duration / [sourceTotalDurationMs], in `[0, 1]`.
  double get sourceCoverageRatio {
    if (sourceTotalDurationMs <= 0) return 0;
    var selected = 0;
    for (final segment in segments) {
      selected += segment.sourceDurationMs;
    }
    final ratio = canonicalDouble(
      selected / sourceTotalDurationMs,
      'sourceCoverageRatio',
    );
    if (ratio < 0) return 0;
    if (ratio > 1) return 1;
    return ratio;
  }

  /// [totalReelDurationMs] / [HighlightReelConfig.targetDurationMs],
  /// in `[0, 1]`.
  double get budgetUtilizationRatio {
    final target = config.targetDurationMs;
    if (target <= 0) return 0;
    final ratio = canonicalDouble(
      totalReelDurationMs / target,
      'budgetUtilizationRatio',
    );
    if (ratio < 0) return 0;
    if (ratio > 1) return 1;
    return ratio;
  }

  static int _validateSource(int value) {
    requireNonNegativeInt(value, 'sourceTotalDurationMs');
    return value;
  }

  static int _nonNegative(int value, String name) {
    requireNonNegativeInt(value, name);
    return value;
  }

  static void _validateSegments(
    HighlightReelConfig config,
    int sourceTotalDurationMs,
    List<HighlightSelectedSegment> segments,
    String ffmpegFilterGraph,
    bool hasPinnedHook,
  ) {
    var expectedReel = 0;
    var previousRoleIndex = -1;
    for (var i = 0; i < segments.length; i++) {
      final segment = segments[i];
      if (segment.sourceEndMs > sourceTotalDurationMs) {
        throw ArgumentError.value(
          segment.sourceEndMs,
          'segments[$i].sourceEndMs',
          'must be <= sourceTotalDurationMs ($sourceTotalDurationMs)',
        );
      }
      if (segment.reelStartMs != expectedReel) {
        throw ArgumentError.value(
          segment.reelStartMs,
          'segments[$i].reelStartMs',
          'must equal the running reel time $expectedReel',
        );
      }
      if (segment.reelDurationMs != segment.sourceDurationMs) {
        throw ArgumentError.value(
          segment.reelDurationMs,
          'segments[$i].reelDurationMs',
          'must equal sourceDurationMs (${segment.sourceDurationMs})',
        );
      }
      if (segment.reelDurationMs < config.minSegmentDurationMs) {
        throw ArgumentError.value(
          segment.reelDurationMs,
          'segments[$i].reelDurationMs',
          'must be >= minSegmentDurationMs (${config.minSegmentDurationMs})',
        );
      }
      if (segment.reelDurationMs > config.maxSegmentDurationMs) {
        throw ArgumentError.value(
          segment.reelDurationMs,
          'segments[$i].reelDurationMs',
          'must be <= maxSegmentDurationMs (${config.maxSegmentDurationMs})',
        );
      }
      final roleIndex = segment.role.index;
      if (roleIndex < previousRoleIndex) {
        throw ArgumentError.value(
          segment.role.id,
          'segments[$i].role',
          'narrative roles must be in Hook → Build → Climax → CTA order',
        );
      }
      previousRoleIndex = roleIndex;
      expectedReel = segment.reelEndMs;
    }
    if (expectedReel > config.targetDurationMs) {
      throw ArgumentError.value(
        expectedReel,
        'totalReelDurationMs',
        'must be <= targetDurationMs (${config.targetDurationMs})',
      );
    }
    if (hasPinnedHook) {
      if (segments.isEmpty ||
          segments.first.role != HighlightNarrativeRole.hook) {
        throw ArgumentError.value(
          hasPinnedHook,
          'hasPinnedHook',
          'requires the first selected segment to be a hook',
        );
      }
    }
    final expectedGraph = compileFfmpegFilterGraph(segments);
    if (ffmpegFilterGraph != expectedGraph) {
      throw ArgumentError.value(
        ffmpegFilterGraph,
        'ffmpegFilterGraph',
        'does not match the deterministic trim/atrim/concat graph',
      );
    }
  }

  /// Map a source timestamp onto the highlight reel. Returns `null`
  /// when [sourceMs] falls outside every selected source interval.
  int? mapSourceToReelMs(int sourceMs) {
    for (final mapping in timeMappings) {
      if (sourceMs >= mapping.sourceStartMs && sourceMs < mapping.sourceEndMs) {
        return mapping.reelStartMs + (sourceMs - mapping.sourceStartMs);
      }
    }
    for (var i = timeMappings.length - 1; i >= 0; i--) {
      final mapping = timeMappings[i];
      if (sourceMs == mapping.sourceEndMs) {
        return mapping.reelEndMs;
      }
    }
    return null;
  }

  /// Map a highlight-reel timestamp back onto the source. Returns
  /// `null` when [reelMs] falls outside the compiled reel.
  int? mapReelToSourceMs(int reelMs) {
    for (final mapping in timeMappings) {
      if (reelMs >= mapping.reelStartMs && reelMs < mapping.reelEndMs) {
        return mapping.sourceStartMs + (reelMs - mapping.reelStartMs);
      }
    }
    for (var i = timeMappings.length - 1; i >= 0; i--) {
      final mapping = timeMappings[i];
      if (reelMs == mapping.reelEndMs) {
        return mapping.sourceEndMs;
      }
    }
    return null;
  }

  /// Compile the deterministic FFmpeg `trim` / `atrim` / `concat`
  /// filter graph for [segments]. Times use a fixed 3-decimal-place
  /// second format (`2.500`). The empty list yields an empty string.
  static String compileFfmpegFilterGraph(
    List<HighlightSelectedSegment> segments,
  ) {
    if (segments.isEmpty) return '';
    final parts = <String>[];
    final concatInputs = StringBuffer();
    for (var i = 0; i < segments.length; i++) {
      final start = formatTrimSeconds(segments[i].sourceStartMs);
      final end = formatTrimSeconds(segments[i].sourceEndMs);
      parts.add('[0:v]trim=start=$start:end=$end,setpts=PTS-STARTPTS[v$i]');
      parts.add('[0:a]atrim=start=$start:end=$end,asetpts=PTS-STARTPTS[a$i]');
      concatInputs.write('[v$i][a$i]');
    }
    parts.add('${concatInputs}concat=n=${segments.length}:v=1:a=1[outv][outa]');
    return parts.join(';');
  }

  Map<String, Object?> toJson() => {
    'budgetUtilizationRatio': budgetUtilizationRatio,
    'config': config.toJson(),
    'droppedCandidateCount': droppedCandidateCount,
    'ffmpegFilterGraph': ffmpegFilterGraph,
    'hasPinnedHook': hasPinnedHook,
    'mergedCandidateCount': mergedCandidateCount,
    'segments': [for (final segment in segments) segment.toJson()],
    'sourceCoverageRatio': sourceCoverageRatio,
    'sourceTotalDurationMs': sourceTotalDurationMs,
    'timeMappings': [for (final mapping in timeMappings) mapping.toJson()],
    'totalReelDurationMs': totalReelDurationMs,
  };

  String toCanonicalJson() => encodeCanonicalJson(toJson());

  factory HighlightReelPlan.fromJson(Map<String, Object?> json) {
    final rawSegments = requireJsonList(json, 'segments');
    final plan = HighlightReelPlan(
      config: HighlightReelConfig.fromJson(requireJsonMap(json, 'config')),
      sourceTotalDurationMs: requireJsonInt(json, 'sourceTotalDurationMs'),
      segments: [
        for (var i = 0; i < rawSegments.length; i++)
          HighlightSelectedSegment.fromJson(
            asJsonMap(rawSegments[i], 'segments[$i]'),
          ),
      ],
      droppedCandidateCount: requireJsonInt(json, 'droppedCandidateCount'),
      mergedCandidateCount: requireJsonInt(json, 'mergedCandidateCount'),
      hasPinnedHook: requireJsonBool(json, 'hasPinnedHook'),
      ffmpegFilterGraph: requireJsonString(json, 'ffmpegFilterGraph'),
    );
    if (json.containsKey('totalReelDurationMs') &&
        requireJsonInt(json, 'totalReelDurationMs') !=
            plan.totalReelDurationMs) {
      throw ArgumentError.value(
        json['totalReelDurationMs'],
        'totalReelDurationMs',
        'does not match recomputed value ${plan.totalReelDurationMs}',
      );
    }
    _assertRatio(json, 'sourceCoverageRatio', plan.sourceCoverageRatio);
    _assertRatio(json, 'budgetUtilizationRatio', plan.budgetUtilizationRatio);
    if (json.containsKey('timeMappings')) {
      final rawMappings = requireJsonList(json, 'timeMappings');
      if (rawMappings.length != plan.timeMappings.length) {
        throw ArgumentError.value(
          rawMappings.length,
          'timeMappings',
          'does not match segments (${plan.timeMappings.length})',
        );
      }
      for (var i = 0; i < rawMappings.length; i++) {
        final mapping = HighlightTimeMappingEntry.fromJson(
          asJsonMap(rawMappings[i], 'timeMappings[$i]'),
        );
        if (mapping != plan.timeMappings[i]) {
          throw ArgumentError.value(
            rawMappings[i],
            'timeMappings[$i]',
            'does not match the mapping derived from segments',
          );
        }
      }
    }
    return plan;
  }

  static void _assertRatio(
    Map<String, Object?> json,
    String key,
    double expected,
  ) {
    if (!json.containsKey(key)) return;
    final value = requireJsonFinite(json, key);
    if ((value - expected).abs() > 1e-9) {
      throw ArgumentError.value(
        value,
        key,
        'does not match recomputed value $expected',
      );
    }
  }

  @override
  bool operator ==(Object other) =>
      other is HighlightReelPlan &&
      other.config == config &&
      other.sourceTotalDurationMs == sourceTotalDurationMs &&
      listEquals(other.segments, segments) &&
      other.droppedCandidateCount == droppedCandidateCount &&
      other.mergedCandidateCount == mergedCandidateCount &&
      other.hasPinnedHook == hasPinnedHook &&
      other.ffmpegFilterGraph == ffmpegFilterGraph;

  @override
  int get hashCode => Object.hash(
    config,
    sourceTotalDurationMs,
    Object.hashAll(segments),
    droppedCandidateCount,
    mergedCandidateCount,
    hasPinnedHook,
    ffmpegFilterGraph,
  );
}
