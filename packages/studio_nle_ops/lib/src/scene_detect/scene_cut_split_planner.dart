import 'json_values.dart';
import 'scene_cut_detect_result.dart';
import 'scene_cut_point.dart';

/// Why a candidate cut was not used in the resulting split plan.
abstract final class SceneCutSkipReasons {
  static const outOfRange = 'outOfRange';
  static const duplicate = 'duplicate';
  static const mergedWithinTolerance = 'mergedWithinTolerance';
  static const minDurationHead = 'minDurationHead';
  static const minDurationTail = 'minDurationTail';
  static const detectorUnavailable = 'detectorUnavailable';
}

/// One continuous target segment covering part of the original clip.
final class SceneCutSplitSegment {
  SceneCutSplitSegment({
    required this.index,
    required this.clipId,
    required this.startMs,
    required this.endMs,
    required this.timelineStartMs,
    required this.timelineEndMs,
  }) : durationMs = endMs - startMs {
    if (index < 0) throw ArgumentError('index must be >= 0');
    if (clipId.isEmpty) throw ArgumentError('clipId must not be empty');
    if (startMs < 0) throw ArgumentError('startMs must be >= 0');
    if (endMs <= startMs) {
      throw ArgumentError('endMs must be > startMs');
    }
    if (timelineStartMs < 0) {
      throw ArgumentError('timelineStartMs must be >= 0');
    }
    if (timelineEndMs <= timelineStartMs) {
      throw ArgumentError('timelineEndMs must be > timelineStartMs');
    }
    if (durationMs != endMs - startMs) {
      throw ArgumentError('durationMs must equal endMs - startMs');
    }
  }

  final int index;
  final String clipId;

  /// Inclusive start, exclusive end, relative to the original clip origin.
  final int startMs, endMs, durationMs;

  /// Timeline mapping: `[clipStartMs + startMs, clipStartMs + endMs)`.
  final int timelineStartMs, timelineEndMs;

  Map<String, dynamic> toJson() => {
    'index': index,
    'clipId': clipId,
    'startMs': startMs,
    'endMs': endMs,
    'durationMs': durationMs,
    'timelineStartMs': timelineStartMs,
    'timelineEndMs': timelineEndMs,
  };

  factory SceneCutSplitSegment.fromJson(Map<String, dynamic> j) =>
      SceneCutSplitSegment(
        index: number(j['index']).round(),
        clipId: (j['clipId'] as String?) ?? (j['clip_id'] as String?) ?? '',
        startMs: number(j['startMs'] ?? j['start_ms']).round(),
        endMs: number(j['endMs'] ?? j['end_ms']).round(),
        timelineStartMs: number(j['timelineStartMs'] ?? j['timeline_start_ms'])
            .round(),
        timelineEndMs: number(j['timelineEndMs'] ?? j['timeline_end_ms'])
            .round(),
      );

  @override
  bool operator ==(Object other) =>
      other is SceneCutSplitSegment &&
      other.index == index &&
      other.clipId == clipId &&
      other.startMs == startMs &&
      other.endMs == endMs &&
      other.durationMs == durationMs &&
      other.timelineStartMs == timelineStartMs &&
      other.timelineEndMs == timelineEndMs;

  @override
  int get hashCode => Object.hash(
    index,
    clipId,
    startMs,
    endMs,
    durationMs,
    timelineStartMs,
    timelineEndMs,
  );
}

enum SceneCutSplitStepKind { split }

/// One deterministic split of a source clip into left / right children.
final class SceneCutSplitStep {
  SceneCutSplitStep({
    required this.index,
    required this.sourceClipId,
    required this.atOriginalMs,
    required this.atSourceMs,
    required this.leftClipId,
    required this.rightClipId,
    this.kind = SceneCutSplitStepKind.split,
  }) {
    if (index < 0) throw ArgumentError('index must be >= 0');
    if (sourceClipId.isEmpty) {
      throw ArgumentError('sourceClipId must not be empty');
    }
    if (leftClipId.isEmpty || rightClipId.isEmpty) {
      throw ArgumentError('leftClipId and rightClipId must not be empty');
    }
    if (atOriginalMs < 0) throw ArgumentError('atOriginalMs must be >= 0');
    if (atSourceMs < 0) throw ArgumentError('atSourceMs must be >= 0');
  }

  final int index;
  final SceneCutSplitStepKind kind;
  final String sourceClipId;

  /// Cut time relative to the original undivided clip.
  final int atOriginalMs;

  /// Cut time relative to [sourceClipId] (the clip being split in this step).
  final int atSourceMs;
  final String leftClipId, rightClipId;

  Map<String, dynamic> toJson() => {
    'index': index,
    'kind': kind.name,
    'sourceClipId': sourceClipId,
    'atOriginalMs': atOriginalMs,
    'atSourceMs': atSourceMs,
    'leftClipId': leftClipId,
    'rightClipId': rightClipId,
  };

  factory SceneCutSplitStep.fromJson(
    Map<String, dynamic> j,
  ) => SceneCutSplitStep(
    index: number(j['index']).round(),
    kind: SceneCutSplitStepKind.values.byName(
      (j['kind'] as String?) ?? 'split',
    ),
    sourceClipId:
        (j['sourceClipId'] as String?) ??
        (j['source_clip_id'] as String?) ??
        '',
    atOriginalMs: number(j['atOriginalMs'] ?? j['at_original_ms']).round(),
    atSourceMs: number(j['atSourceMs'] ?? j['at_source_ms']).round(),
    leftClipId:
        (j['leftClipId'] as String?) ?? (j['left_clip_id'] as String?) ?? '',
    rightClipId:
        (j['rightClipId'] as String?) ?? (j['right_clip_id'] as String?) ?? '',
  );

  @override
  bool operator ==(Object other) =>
      other is SceneCutSplitStep &&
      other.index == index &&
      other.kind == kind &&
      other.sourceClipId == sourceClipId &&
      other.atOriginalMs == atOriginalMs &&
      other.atSourceMs == atSourceMs &&
      other.leftClipId == leftClipId &&
      other.rightClipId == rightClipId;

  @override
  int get hashCode => Object.hash(
    index,
    kind,
    sourceClipId,
    atOriginalMs,
    atSourceMs,
    leftClipId,
    rightClipId,
  );
}

/// A candidate cut that was considered and then skipped or merged.
final class SceneCutSkippedCut {
  SceneCutSkippedCut({
    required this.timestampMs,
    required this.reasonCode,
    required this.message,
    this.cut,
  }) {
    if (timestampMs < 0) throw ArgumentError('timestampMs must be >= 0');
    if (reasonCode.isEmpty) {
      throw ArgumentError('reasonCode must not be empty');
    }
  }

  final int timestampMs;
  final String reasonCode;
  final String message;
  final SceneCutPoint? cut;

  Map<String, dynamic> toJson() => {
    'timestampMs': timestampMs,
    'reasonCode': reasonCode,
    'message': message,
    if (cut != null) 'cut': cut!.toJson(),
  };

  factory SceneCutSkippedCut.fromJson(Map<String, dynamic> j) =>
      SceneCutSkippedCut(
        timestampMs: number(j['timestampMs'] ?? j['timestamp_ms']).round(),
        reasonCode:
            (j['reasonCode'] as String?) ?? (j['reason_code'] as String?) ?? '',
        message: j['message'] as String? ?? '',
        cut: j['cut'] == null ? null : SceneCutPoint.fromJson(object(j['cut'])),
      );

  @override
  bool operator ==(Object other) =>
      other is SceneCutSkippedCut &&
      other.timestampMs == timestampMs &&
      other.reasonCode == reasonCode &&
      other.message == message &&
      other.cut == cut;

  @override
  int get hashCode => Object.hash(timestampMs, reasonCode, message, cut);
}

/// Deterministic batch-split plan covering `[0, durationMs]` exactly.
final class SceneCutSplitPlan {
  SceneCutSplitPlan({
    required this.durationMs,
    required this.minClipDurationMs,
    required this.dedupeToleranceMs,
    this.clipId,
    this.trackId,
    this.clipStartMs = 0,
    this.available = true,
    this.reasonCode,
    this.message = '',
    List<SceneCutSplitSegment> segments = const [],
    List<SceneCutSplitStep> steps = const [],
    List<SceneCutSkippedCut> skippedCuts = const [],
    List<SceneCutPoint> acceptedCuts = const [],
  }) : segments = List.unmodifiable(List<SceneCutSplitSegment>.from(segments)),
       steps = List.unmodifiable(List<SceneCutSplitStep>.from(steps)),
       skippedCuts = List.unmodifiable(
         List<SceneCutSkippedCut>.from(skippedCuts),
       ),
       acceptedCuts = List.unmodifiable(
         List<SceneCutPoint>.from(acceptedCuts),
       ) {
    if (durationMs <= 0) throw ArgumentError('durationMs must be > 0');
    if (minClipDurationMs <= 0) {
      throw ArgumentError('minClipDurationMs must be > 0');
    }
    if (dedupeToleranceMs < 0) {
      throw ArgumentError('dedupeToleranceMs must be >= 0');
    }
    if (clipStartMs < 0) throw ArgumentError('clipStartMs must be >= 0');
    _assertCoverage();
  }

  final String? clipId, trackId;
  final int clipStartMs, durationMs;
  final int minClipDurationMs, dedupeToleranceMs;
  final bool available;
  final String? reasonCode;
  final String message;
  final List<SceneCutSplitSegment> segments;
  final List<SceneCutSplitStep> steps;
  final List<SceneCutSkippedCut> skippedCuts;
  final List<SceneCutPoint> acceptedCuts;

  bool get hasSplits => steps.isNotEmpty;

  void _assertCoverage() {
    if (segments.isEmpty) {
      throw ArgumentError('A split plan must contain at least one segment');
    }
    if (segments.first.startMs != 0 || segments.last.endMs != durationMs) {
      throw ArgumentError(
        'Segments must cover [0, durationMs] exactly '
        '(first.startMs=${segments.first.startMs}, '
        'last.endMs=${segments.last.endMs}, durationMs=$durationMs)',
      );
    }
    for (var i = 0; i < segments.length; i++) {
      final segment = segments[i];
      if (segment.index != i) {
        throw ArgumentError('segments[$i].index must equal $i');
      }
      // A single unsplit clip may already be shorter than minClipDurationMs;
      // the planner only refuses to *create* a shorter piece by splitting.
      if (segments.length > 1 && segment.durationMs < minClipDurationMs) {
        throw ArgumentError('segments[$i] is shorter than minClipDurationMs');
      }
      if (segment.timelineStartMs != clipStartMs + segment.startMs ||
          segment.timelineEndMs != clipStartMs + segment.endMs) {
        throw ArgumentError('segment timeline mapping is inconsistent');
      }
      if (i > 0 && segment.startMs != segments[i - 1].endMs) {
        throw ArgumentError('segments must be contiguous');
      }
    }
    if (steps.length != segments.length - 1) {
      throw ArgumentError('steps.length must equal segments.length - 1');
    }
    if (acceptedCuts.length != steps.length) {
      throw ArgumentError('acceptedCuts.length must equal steps.length');
    }
  }

  Map<String, dynamic> toJson() => {
    'available': available,
    'durationMs': durationMs,
    'minClipDurationMs': minClipDurationMs,
    'dedupeToleranceMs': dedupeToleranceMs,
    'clipStartMs': clipStartMs,
    'hasSplits': hasSplits,
    'message': message,
    'segments': segments.map((s) => s.toJson()).toList(),
    'steps': steps.map((s) => s.toJson()).toList(),
    'skippedCuts': skippedCuts.map((s) => s.toJson()).toList(),
    'acceptedCuts': acceptedCuts.map((s) => s.toJson()).toList(),
    if (clipId != null) 'clipId': clipId,
    if (trackId != null) 'trackId': trackId,
    if (reasonCode != null) 'reasonCode': reasonCode,
  };

  factory SceneCutSplitPlan.fromJson(Map<String, dynamic> j) =>
      SceneCutSplitPlan(
        durationMs: number(j['durationMs'] ?? j['duration_ms']).round(),
        minClipDurationMs: number(
          j['minClipDurationMs'] ?? j['min_clip_duration_ms'],
        ).round(),
        dedupeToleranceMs: number(
          j['dedupeToleranceMs'] ?? j['dedupe_tolerance_ms'],
        ).round(),
        clipId: j['clipId'] as String? ?? j['clip_id'] as String?,
        trackId: j['trackId'] as String? ?? j['track_id'] as String?,
        clipStartMs: j['clipStartMs'] == null && j['clip_start_ms'] == null
            ? 0
            : number(j['clipStartMs'] ?? j['clip_start_ms']).round(),
        available: j['available'] as bool? ?? true,
        reasonCode: j['reasonCode'] as String? ?? j['reason_code'] as String?,
        message: j['message'] as String? ?? '',
        segments: [
          for (final item in (j['segments'] as List? ?? const []))
            SceneCutSplitSegment.fromJson(object(item)),
        ],
        steps: [
          for (final item in (j['steps'] as List? ?? const []))
            SceneCutSplitStep.fromJson(object(item)),
        ],
        skippedCuts: [
          for (final item
              in (j['skippedCuts'] as List? ??
                  j['skipped_cuts'] as List? ??
                  const []))
            SceneCutSkippedCut.fromJson(object(item)),
        ],
        acceptedCuts: [
          for (final item
              in (j['acceptedCuts'] as List? ??
                  j['accepted_cuts'] as List? ??
                  const []))
            SceneCutPoint.fromJson(object(item)),
        ],
      );

  @override
  bool operator ==(Object other) =>
      other is SceneCutSplitPlan &&
      other.durationMs == durationMs &&
      other.minClipDurationMs == minClipDurationMs &&
      other.dedupeToleranceMs == dedupeToleranceMs &&
      other.clipId == clipId &&
      other.trackId == trackId &&
      other.clipStartMs == clipStartMs &&
      other.available == available &&
      other.reasonCode == reasonCode &&
      other.message == message &&
      listEquals(other.segments, segments) &&
      listEquals(other.steps, steps) &&
      listEquals(other.skippedCuts, skippedCuts) &&
      listEquals(other.acceptedCuts, acceptedCuts);

  @override
  int get hashCode => Object.hash(
    durationMs,
    minClipDurationMs,
    dedupeToleranceMs,
    clipId,
    trackId,
    clipStartMs,
    available,
    reasonCode,
    message,
    Object.hashAll(segments),
    Object.hashAll(steps),
    Object.hashAll(skippedCuts),
    Object.hashAll(acceptedCuts),
  );
}

/// Builds a deterministic timeline batch-split plan from scene-cut results.
///
/// This is not a TrimPlanner or PlanGraph; it only emits a pure data plan
/// that a later NLE apply step can consume.
final class SceneCutSplitPlanner {
  const SceneCutSplitPlanner({
    this.minClipDurationMs = defaultMinClipDurationMs,
    this.dedupeToleranceMs = defaultDedupeToleranceMs,
  });

  static const int defaultMinClipDurationMs = 200;
  static const int defaultDedupeToleranceMs = 40;

  final int minClipDurationMs;
  final int dedupeToleranceMs;

  SceneCutSplitPlan plan({
    int? durationMs,
    int? clipDurationMs,
    SceneCutDetectResult? result,
    List<SceneCutPoint>? cuts,
    List<int>? cutTimestampsMs,
    String? clipId,
    String? trackId,
    int clipStartMs = 0,
    int? minClipDurationMs,
    int? dedupeToleranceMs,
  }) {
    final duration = durationMs ?? clipDurationMs ?? result?.durationMs ?? 0;
    if (duration <= 0) {
      throw ArgumentError('durationMs must be > 0');
    }
    final minDuration = minClipDurationMs ?? this.minClipDurationMs;
    final tolerance = dedupeToleranceMs ?? this.dedupeToleranceMs;
    if (minDuration <= 0) {
      throw ArgumentError('minClipDurationMs must be > 0');
    }
    if (tolerance < 0) {
      throw ArgumentError('dedupeToleranceMs must be >= 0');
    }
    if (clipStartMs < 0) throw ArgumentError('clipStartMs must be >= 0');

    if (result != null && !result.available) {
      return _singleSegmentPlan(
        duration: duration,
        minDuration: minDuration,
        tolerance: tolerance,
        clipId: clipId,
        trackId: trackId,
        clipStartMs: clipStartMs,
        skipped: [
          for (final cut in _collectCuts(
            result: result,
            cuts: cuts,
            timestamps: cutTimestampsMs,
          ))
            SceneCutSkippedCut(
              timestampMs: cut.timestampMs,
              reasonCode: SceneCutSkipReasons.detectorUnavailable,
              message:
                  'Detector result is unavailable; the clip is left unsplit.',
              cut: cut,
            ),
        ],
        reasonCode:
            result.reasonCode ?? SceneCutSkipReasons.detectorUnavailable,
        message: 'Detector result is unavailable; returning a single unsplit segment.',
        available: false,
      );
    }

    final candidates = _collectCuts(
      result: result,
      cuts: cuts,
      timestamps: cutTimestampsMs,
    );
    final skipped = <SceneCutSkippedCut>[];
    final inRange = <SceneCutPoint>[];
    for (final cut in candidates) {
      if (cut.timestampMs <= 0 || cut.timestampMs >= duration) {
        skipped.add(
          SceneCutSkippedCut(
            timestampMs: cut.timestampMs,
            reasonCode: SceneCutSkipReasons.outOfRange,
            message:
                'Cut at ${cut.timestampMs}ms is outside (0, $duration); skipped.',
            cut: cut,
          ),
        );
        continue;
      }
      inRange.add(cut);
    }

    inRange.sort(_compareCuts);
    final deduped = <SceneCutPoint>[];
    for (final cut in inRange) {
      if (deduped.isEmpty) {
        deduped.add(cut);
        continue;
      }
      final previous = deduped.last;
      final gap = cut.timestampMs - previous.timestampMs;
      if (gap == 0) {
        final replace = _shouldReplace(previous, cut);
        skipped.add(
          SceneCutSkippedCut(
            timestampMs: (replace ? previous : cut).timestampMs,
            reasonCode: SceneCutSkipReasons.duplicate,
            message:
                'Exact duplicate cut at ${cut.timestampMs}ms; kept the higher-confidence earlier-or-equal entry.',
            cut: replace ? previous : cut,
          ),
        );
        if (replace) {
          deduped[deduped.length - 1] = cut;
        }
        continue;
      }
      if (gap <= tolerance) {
        final replace = _shouldReplace(previous, cut);
        final discarded = replace ? previous : cut;
        skipped.add(
          SceneCutSkippedCut(
            timestampMs: discarded.timestampMs,
            reasonCode: SceneCutSkipReasons.mergedWithinTolerance,
            message:
                'Cut at ${cut.timestampMs}ms is within ${tolerance}ms of '
                '${previous.timestampMs}ms; merged, keeping the higher-confidence entry.',
            cut: discarded,
          ),
        );
        if (replace) {
          deduped[deduped.length - 1] = cut;
        }
        continue;
      }
      deduped.add(cut);
    }

    final accepted = <SceneCutPoint>[];
    var lastBoundary = 0;
    for (final cut in deduped) {
      final head = cut.timestampMs - lastBoundary;
      if (head < minDuration) {
        skipped.add(
          SceneCutSkippedCut(
            timestampMs: cut.timestampMs,
            reasonCode: SceneCutSkipReasons.minDurationHead,
            message:
                'Cut at ${cut.timestampMs}ms would leave a ${head}ms head '
                '(min $minDuration ms); skipped.',
            cut: cut,
          ),
        );
        continue;
      }
      final tail = duration - cut.timestampMs;
      if (tail < minDuration) {
        skipped.add(
          SceneCutSkippedCut(
            timestampMs: cut.timestampMs,
            reasonCode: SceneCutSkipReasons.minDurationTail,
            message:
                'Cut at ${cut.timestampMs}ms would leave a ${tail}ms tail '
                '(min $minDuration ms); skipped.',
            cut: cut,
          ),
        );
        continue;
      }
      accepted.add(cut);
      lastBoundary = cut.timestampMs;
    }

    return _buildPlan(
      duration: duration,
      minDuration: minDuration,
      tolerance: tolerance,
      clipId: clipId,
      trackId: trackId,
      clipStartMs: clipStartMs,
      accepted: accepted,
      skipped: skipped,
      available: true,
      message: accepted.isEmpty
          ? 'No accepted cuts; returning a single unsplit segment.'
          : 'Planned ${accepted.length} split(s) into ${accepted.length + 1} segments.',
    );
  }

  SceneCutSplitPlan _singleSegmentPlan({
    required int duration,
    required int minDuration,
    required int tolerance,
    required String? clipId,
    required String? trackId,
    required int clipStartMs,
    required List<SceneCutSkippedCut> skipped,
    required String? reasonCode,
    required String message,
    required bool available,
  }) => _buildPlan(
    duration: duration,
    minDuration: minDuration,
    tolerance: tolerance,
    clipId: clipId,
    trackId: trackId,
    clipStartMs: clipStartMs,
    accepted: const [],
    skipped: skipped,
    available: available,
    reasonCode: reasonCode,
    message: message,
  );

  SceneCutSplitPlan _buildPlan({
    required int duration,
    required int minDuration,
    required int tolerance,
    required String? clipId,
    required String? trackId,
    required int clipStartMs,
    required List<SceneCutPoint> accepted,
    required List<SceneCutSkippedCut> skipped,
    required bool available,
    required String message,
    String? reasonCode,
  }) {
    final base = (clipId == null || clipId.isEmpty) ? 'clip' : clipId;
    final boundaries = <int>[
      0,
      for (final cut in accepted) cut.timestampMs,
      duration,
    ];
    final segments = <SceneCutSplitSegment>[
      for (var i = 0; i < boundaries.length - 1; i++)
        SceneCutSplitSegment(
          index: i,
          clipId: _segmentId(base, i, boundaries.length - 1),
          startMs: boundaries[i],
          endMs: boundaries[i + 1],
          timelineStartMs: clipStartMs + boundaries[i],
          timelineEndMs: clipStartMs + boundaries[i + 1],
        ),
    ];
    final steps = <SceneCutSplitStep>[];
    var sourceId = base;
    var sourceOrigin = 0;
    for (var i = 0; i < accepted.length; i++) {
      final cut = accepted[i];
      final isLast = i == accepted.length - 1;
      final leftId = segments[i].clipId;
      final rightId = isLast ? segments[i + 1].clipId : _rightId(base, i + 1);
      steps.add(
        SceneCutSplitStep(
          index: i,
          sourceClipId: sourceId,
          atOriginalMs: cut.timestampMs,
          atSourceMs: cut.timestampMs - sourceOrigin,
          leftClipId: leftId,
          rightClipId: rightId,
        ),
      );
      sourceId = rightId;
      sourceOrigin = cut.timestampMs;
    }
    return SceneCutSplitPlan(
      durationMs: duration,
      minClipDurationMs: minDuration,
      dedupeToleranceMs: tolerance,
      clipId: clipId,
      trackId: trackId,
      clipStartMs: clipStartMs,
      available: available,
      reasonCode: reasonCode,
      message: message,
      segments: segments,
      steps: steps,
      skippedCuts: skipped,
      acceptedCuts: accepted,
    );
  }

  static String _segmentId(String base, int index, int count) {
    if (count == 1) return base;
    return '$base-scene-${index + 1}';
  }

  static String _rightId(String base, int splitNumber) =>
      '$base-right-$splitNumber';

  static List<SceneCutPoint> _collectCuts({
    SceneCutDetectResult? result,
    List<SceneCutPoint>? cuts,
    List<int>? timestamps,
  }) {
    if (cuts != null) return List<SceneCutPoint>.from(cuts);
    if (timestamps != null) {
      return [for (final ts in timestamps) SceneCutPoint.fromTimestamp(ts)];
    }
    if (result != null) {
      if (result.cuts.isNotEmpty) return List<SceneCutPoint>.from(result.cuts);
      return [
        for (final ts in result.cutTimestampsMs)
          SceneCutPoint.fromTimestamp(ts),
      ];
    }
    return const [];
  }

  static int _compareCuts(SceneCutPoint a, SceneCutPoint b) {
    final byTime = a.timestampMs.compareTo(b.timestampMs);
    if (byTime != 0) return byTime;
    final byConfidence = b.confidence.compareTo(a.confidence);
    if (byConfidence != 0) return byConfidence;
    final aFrame = a.frameIndex ?? 1 << 30;
    final bFrame = b.frameIndex ?? 1 << 30;
    return aFrame.compareTo(bFrame);
  }

  /// Prefer the later cut only when it has strictly higher confidence.
  /// Equal confidence keeps the earlier (already stored) entry.
  static bool _shouldReplace(SceneCutPoint kept, SceneCutPoint incoming) =>
      incoming.confidence > kept.confidence;
}
