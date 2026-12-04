/// Dialogue cues, B-roll candidates, placements, coverage statistics,
/// suppression records, and the compiled FFmpeg overlay graph.
/// Web-safe: no dart:io.
library;

import 'broll_insert_json.dart';

/// How B-roll audio is led relative to the picture window.
///
/// When both a J-cut lead and an L-cut trail are applied, [jCut] is
/// used as the primary kind and the trailing duration is still stored
/// on [BrollInsertPlacement.lCutTrailMs].
enum AudioLeadKind {
  /// B-roll audio starts before the picture (and may also trail).
  jCut('jCut'),

  /// B-roll audio only lingers after the picture leaves.
  lCut('lCut'),

  /// Audio and picture share the same window.
  straightCut('straightCut');

  const AudioLeadKind(this.id);

  /// Stable wire key (`jCut` / `lCut` / `straightCut`).
  final String id;

  static AudioLeadKind fromId(String id) {
    for (final value in AudioLeadKind.values) {
      if (value.id == id) return value;
    }
    throw ArgumentError.value(id, 'audioLeadKind', 'unknown audio lead kind');
  }

  static AudioLeadKind fromJson(Object? json) {
    if (json is! String) {
      throw ArgumentError.value(json, 'audioLeadKind', 'must be a string');
    }
    return fromId(json);
  }
}

/// Why a candidate match was not placed on the timeline.
enum BrollSuppressedReason {
  /// Placement would start inside the opening hook protection window
  /// and could not be shifted while still overlapping the cue.
  hookProtect('hook_protect'),

  /// Placement would sit closer than [BrollInsertConfig.minGapMs] to
  /// an already accepted insert, or would overlap one.
  minGap('min_gap'),

  /// Accepting the placement would exceed
  /// [BrollInsertConfig.maxCoverageRatio].
  maxCoverage('max_coverage'),

  /// The candidate, cue window, or remaining hole is shorter than
  /// [BrollInsertConfig.minClipDurationMs].
  clipTooShort('clip_too_short'),

  /// The same [BrollCandidate.clipId] was already used on this plan.
  duplicateClip('duplicate_clip'),

  /// The cue's keywords/topic tags do not intersect the candidate tags.
  noTagOverlap('no_tag_overlap'),

  /// The cue or computed window lies outside `[0, sourceDurationMs]`.
  outsideTimeline('outside_timeline');

  const BrollSuppressedReason(this.id);

  /// Stable snake_case wire key.
  final String id;

  static BrollSuppressedReason fromId(String id) {
    for (final value in BrollSuppressedReason.values) {
      if (value.id == id) return value;
    }
    throw ArgumentError.value(id, 'reason', 'unknown B-roll suppress reason');
  }

  static BrollSuppressedReason fromJson(Object? json) {
    if (json is! String) {
      throw ArgumentError.value(json, 'reason', 'must be a string');
    }
    return fromId(json);
  }
}

/// A dialogue timeline cue that can attract a B-roll insert.
final class DialogueCue {
  DialogueCue({
    required String cueId,
    required int startMs,
    required int endMs,
    required List<String> keywords,
    required List<String> topicTags,
    this.priority = 0,
  }) : cueId = requireNonEmptyString(cueId, 'cueId'),
       startMs = _start(startMs),
       endMs = _end(startMs, endMs),
       keywords = normalizeTagList(keywords),
       topicTags = normalizeTagList(topicTags);

  static const jsonKeys = <String>[
    'cueId',
    'endMs',
    'keywords',
    'priority',
    'startMs',
    'topicTags',
  ];

  /// Stable cue identifier, unique within a plan request.
  final String cueId;

  /// Inclusive start of the cue window, in milliseconds.
  final int startMs;

  /// Exclusive end of the cue window, in milliseconds.
  final int endMs;

  /// Normalized (lower-case, trimmed, de-duplicated) keywords.
  final List<String> keywords;

  /// Normalized topic tags, combined with [keywords] during matching.
  final List<String> topicTags;

  /// Optional cue-level priority; higher is preferred. Finite integer.
  final int priority;

  int get durationMs => endMs - startMs;

  /// Union of [keywords] and [topicTags], first-seen order.
  List<String> get matchTags => normalizeTagList([...keywords, ...topicTags]);

  Map<String, Object?> toJson() => {
    'cueId': cueId,
    'endMs': endMs,
    'keywords': List<String>.from(keywords),
    'priority': priority,
    'startMs': startMs,
    'topicTags': List<String>.from(topicTags),
  };

  String toCanonicalJson() => encodeCanonicalJson(toJson());

  factory DialogueCue.fromJson(Map<String, Object?> json) => DialogueCue(
    cueId: requireJsonString(json, 'cueId'),
    startMs: requireJsonInt(json, 'startMs'),
    endMs: requireJsonInt(json, 'endMs'),
    keywords: requireJsonStringList(json, 'keywords'),
    topicTags: requireJsonStringList(json, 'topicTags'),
    priority: optionalJsonInt(json, 'priority') ?? 0,
  );

  @override
  bool operator ==(Object other) =>
      other is DialogueCue &&
      other.cueId == cueId &&
      other.startMs == startMs &&
      other.endMs == endMs &&
      listEquals(other.keywords, keywords) &&
      listEquals(other.topicTags, topicTags) &&
      other.priority == priority;

  @override
  int get hashCode => Object.hash(
    cueId,
    startMs,
    endMs,
    Object.hashAll(keywords),
    Object.hashAll(topicTags),
    priority,
  );

  @override
  String toString() => 'DialogueCue($cueId $startMs-$endMs)';

  static int _start(int startMs) {
    requireNonNegativeInt(startMs, 'startMs');
    return startMs;
  }

  static int _end(int startMs, int endMs) {
    requirePositiveInt(endMs, 'endMs');
    if (startMs >= endMs) {
      throw ArgumentError.value(
        endMs,
        'endMs',
        'must be > startMs ($startMs)',
      );
    }
    return endMs;
  }
}

/// One B-roll clip in the candidate library.
final class BrollCandidate {
  BrollCandidate({
    required String clipId,
    required int durationMs,
    required List<String> tags,
    required this.priority,
    String? sourceLabel,
  }) : clipId = requireNonEmptyString(clipId, 'clipId'),
       durationMs = _positive(durationMs, 'durationMs'),
       tags = normalizeTagList(tags),
       sourceLabel = sourceLabel == null || sourceLabel.isEmpty
           ? null
           : sourceLabel;

  static const jsonKeys = <String>[
    'clipId',
    'durationMs',
    'priority',
    'sourceLabel',
    'tags',
  ];

  final String clipId;
  final int durationMs;

  /// Normalized tags used for cue matching.
  final List<String> tags;

  /// Higher is preferred. Finite integer (may be negative).
  final int priority;

  /// Optional human-readable source label.
  final String? sourceLabel;

  Map<String, Object?> toJson() => {
    'clipId': clipId,
    'durationMs': durationMs,
    'priority': priority,
    'sourceLabel': sourceLabel,
    'tags': List<String>.from(tags),
  };

  String toCanonicalJson() => encodeCanonicalJson(toJson());

  factory BrollCandidate.fromJson(Map<String, Object?> json) => BrollCandidate(
    clipId: requireJsonString(json, 'clipId'),
    durationMs: requireJsonInt(json, 'durationMs'),
    tags: requireJsonStringList(json, 'tags'),
    priority: requireJsonInt(json, 'priority'),
    sourceLabel: optionalJsonString(json, 'sourceLabel'),
  );

  @override
  bool operator ==(Object other) =>
      other is BrollCandidate &&
      other.clipId == clipId &&
      other.durationMs == durationMs &&
      listEquals(other.tags, tags) &&
      other.priority == priority &&
      other.sourceLabel == sourceLabel;

  @override
  int get hashCode => Object.hash(
    clipId,
    durationMs,
    Object.hashAll(tags),
    priority,
    sourceLabel,
  );

  @override
  String toString() =>
      'BrollCandidate($clipId ${durationMs}ms p=$priority tags=$tags)';

  static int _positive(int value, String name) {
    requirePositiveInt(value, name);
    return value;
  }
}

/// One accepted V2 B-roll insert on the base timeline.
final class BrollInsertPlacement {
  BrollInsertPlacement({
    required int insertIndex,
    required String insertId,
    required String clipId,
    required String cueId,
    required int videoStartMs,
    required int videoEndMs,
    required int durationMs,
    required int sourceInMs,
    required int sourceOutMs,
    required int audioStartMs,
    required int audioEndMs,
    required int jCutLeadMs,
    required int lCutTrailMs,
    required this.audioLeadKind,
    required double matchScore,
    required List<String> matchedTags,
  }) : insertIndex = _nonNegative(insertIndex, 'insertIndex'),
       insertId = requireNonEmptyString(insertId, 'insertId'),
       clipId = requireNonEmptyString(clipId, 'clipId'),
       cueId = requireNonEmptyString(cueId, 'cueId'),
       videoStartMs = _nonNegative(videoStartMs, 'videoStartMs'),
       videoEndMs = _positive(videoEndMs, 'videoEndMs'),
       durationMs = _positive(durationMs, 'durationMs'),
       sourceInMs = _nonNegative(sourceInMs, 'sourceInMs'),
       sourceOutMs = _positive(sourceOutMs, 'sourceOutMs'),
       audioStartMs = _nonNegative(audioStartMs, 'audioStartMs'),
       audioEndMs = _positive(audioEndMs, 'audioEndMs'),
       jCutLeadMs = _nonNegative(jCutLeadMs, 'jCutLeadMs'),
       lCutTrailMs = _nonNegative(lCutTrailMs, 'lCutTrailMs'),
       matchScore = canonicalDouble(matchScore, 'matchScore'),
       matchedTags = unmodifiableList(matchedTags) {
    if (this.videoStartMs >= this.videoEndMs) {
      throw ArgumentError.value(
        this.videoEndMs,
        'videoEndMs',
        'must be > videoStartMs (${this.videoStartMs})',
      );
    }
    if (this.durationMs != this.videoEndMs - this.videoStartMs) {
      throw ArgumentError.value(
        this.durationMs,
        'durationMs',
        'must equal videoEndMs - videoStartMs '
            '(${this.videoEndMs - this.videoStartMs})',
      );
    }
    if (this.sourceInMs >= this.sourceOutMs) {
      throw ArgumentError.value(
        this.sourceOutMs,
        'sourceOutMs',
        'must be > sourceInMs (${this.sourceInMs})',
      );
    }
    if (this.sourceOutMs - this.sourceInMs != this.durationMs) {
      throw ArgumentError.value(
        this.sourceOutMs,
        'sourceOutMs',
        'must equal sourceInMs + durationMs',
      );
    }
    if (this.audioStartMs > this.videoStartMs) {
      throw ArgumentError.value(
        this.audioStartMs,
        'audioStartMs',
        'must be <= videoStartMs (${this.videoStartMs})',
      );
    }
    if (this.audioEndMs < this.videoEndMs) {
      throw ArgumentError.value(
        this.audioEndMs,
        'audioEndMs',
        'must be >= videoEndMs (${this.videoEndMs})',
      );
    }
    if (this.jCutLeadMs != this.videoStartMs - this.audioStartMs) {
      throw ArgumentError.value(
        this.jCutLeadMs,
        'jCutLeadMs',
        'must equal videoStartMs - audioStartMs '
            '(${this.videoStartMs - this.audioStartMs})',
      );
    }
    if (this.lCutTrailMs != this.audioEndMs - this.videoEndMs) {
      throw ArgumentError.value(
        this.lCutTrailMs,
        'lCutTrailMs',
        'must equal audioEndMs - videoEndMs '
            '(${this.audioEndMs - this.videoEndMs})',
      );
    }
    final expectedKind = audioLeadKindFor(
      jCutLeadMs: this.jCutLeadMs,
      lCutTrailMs: this.lCutTrailMs,
    );
    if (audioLeadKind != expectedKind) {
      throw ArgumentError.value(
        audioLeadKind.id,
        'audioLeadKind',
        'must be ${expectedKind.id} for the recorded J/L offsets',
      );
    }
  }

  static const jsonKeys = <String>[
    'audioEndMs',
    'audioLeadKind',
    'audioStartMs',
    'clipId',
    'cueId',
    'durationMs',
    'insertId',
    'insertIndex',
    'jCutLeadMs',
    'lCutTrailMs',
    'matchScore',
    'matchedTags',
    'sourceInMs',
    'sourceOutMs',
    'videoEndMs',
    'videoStartMs',
  ];

  final int insertIndex;
  final String insertId;
  final String clipId;
  final String cueId;
  final int videoStartMs;
  final int videoEndMs;
  final int durationMs;
  final int sourceInMs;
  final int sourceOutMs;
  final int audioStartMs;
  final int audioEndMs;
  final int jCutLeadMs;
  final int lCutTrailMs;
  final AudioLeadKind audioLeadKind;
  final double matchScore;
  final List<String> matchedTags;

  Map<String, Object?> toJson() => {
    'audioEndMs': audioEndMs,
    'audioLeadKind': audioLeadKind.id,
    'audioStartMs': audioStartMs,
    'clipId': clipId,
    'cueId': cueId,
    'durationMs': durationMs,
    'insertId': insertId,
    'insertIndex': insertIndex,
    'jCutLeadMs': jCutLeadMs,
    'lCutTrailMs': lCutTrailMs,
    'matchScore': canonicalDouble(matchScore, 'matchScore'),
    'matchedTags': List<String>.from(matchedTags),
    'sourceInMs': sourceInMs,
    'sourceOutMs': sourceOutMs,
    'videoEndMs': videoEndMs,
    'videoStartMs': videoStartMs,
  };

  String toCanonicalJson() => encodeCanonicalJson(toJson());

  factory BrollInsertPlacement.fromJson(Map<String, Object?> json) =>
      BrollInsertPlacement(
        insertIndex: requireJsonInt(json, 'insertIndex'),
        insertId: requireJsonString(json, 'insertId'),
        clipId: requireJsonString(json, 'clipId'),
        cueId: requireJsonString(json, 'cueId'),
        videoStartMs: requireJsonInt(json, 'videoStartMs'),
        videoEndMs: requireJsonInt(json, 'videoEndMs'),
        durationMs: requireJsonInt(json, 'durationMs'),
        sourceInMs: requireJsonInt(json, 'sourceInMs'),
        sourceOutMs: requireJsonInt(json, 'sourceOutMs'),
        audioStartMs: requireJsonInt(json, 'audioStartMs'),
        audioEndMs: requireJsonInt(json, 'audioEndMs'),
        jCutLeadMs: requireJsonInt(json, 'jCutLeadMs'),
        lCutTrailMs: requireJsonInt(json, 'lCutTrailMs'),
        audioLeadKind: AudioLeadKind.fromJson(json['audioLeadKind']),
        matchScore: requireJsonFinite(json, 'matchScore'),
        matchedTags: requireJsonStringList(json, 'matchedTags'),
      );

  @override
  bool operator ==(Object other) =>
      other is BrollInsertPlacement &&
      other.insertIndex == insertIndex &&
      other.insertId == insertId &&
      other.clipId == clipId &&
      other.cueId == cueId &&
      other.videoStartMs == videoStartMs &&
      other.videoEndMs == videoEndMs &&
      other.durationMs == durationMs &&
      other.sourceInMs == sourceInMs &&
      other.sourceOutMs == sourceOutMs &&
      other.audioStartMs == audioStartMs &&
      other.audioEndMs == audioEndMs &&
      other.jCutLeadMs == jCutLeadMs &&
      other.lCutTrailMs == lCutTrailMs &&
      other.audioLeadKind == audioLeadKind &&
      other.matchScore == matchScore &&
      listEquals(other.matchedTags, matchedTags);

  @override
  int get hashCode => Object.hash(
    insertIndex,
    insertId,
    clipId,
    cueId,
    videoStartMs,
    videoEndMs,
    durationMs,
    sourceInMs,
    sourceOutMs,
    audioStartMs,
    audioEndMs,
    jCutLeadMs,
    lCutTrailMs,
    audioLeadKind,
    matchScore,
    Object.hashAll(matchedTags),
  );

  @override
  String toString() =>
      'BrollInsertPlacement($insertId $clipId @ $videoStartMs-$videoEndMs)';

  static int _positive(int value, String name) {
    requirePositiveInt(value, name);
    return value;
  }

  static int _nonNegative(int value, String name) {
    requireNonNegativeInt(value, name);
    return value;
  }
}

/// Decide the primary [AudioLeadKind] from effective J/L offsets.
///
/// When both offsets are non-zero the kind is [AudioLeadKind.jCut] and
/// the L-cut trail is still recorded separately on the placement.
AudioLeadKind audioLeadKindFor({
  required int jCutLeadMs,
  required int lCutTrailMs,
}) {
  requireNonNegativeInt(jCutLeadMs, 'jCutLeadMs');
  requireNonNegativeInt(lCutTrailMs, 'lCutTrailMs');
  if (jCutLeadMs > 0) return AudioLeadKind.jCut;
  if (lCutTrailMs > 0) return AudioLeadKind.lCut;
  return AudioLeadKind.straightCut;
}

/// Build a 3-digit (or wider) `insert_00N` identifier from a 0-based
/// index.
String insertIdForIndex(int insertIndex) {
  requireNonNegativeInt(insertIndex, 'insertIndex');
  final ordinal = insertIndex + 1;
  return 'insert_${ordinal.toString().padLeft(3, '0')}';
}

/// Aggregate coverage statistics for a compiled plan.
final class BrollCoverageStats {
  BrollCoverageStats({
    required int sourceDurationMs,
    required int insertCount,
    required int insertedDurationMs,
    required double coverageRatio,
    required int cuesCovered,
    required int cuesTotal,
    required int uniqueClipsUsed,
    required int hookProtectedMs,
    required int suppressedCount,
  }) : sourceDurationMs = _positive(sourceDurationMs, 'sourceDurationMs'),
       insertCount = _nonNegative(insertCount, 'insertCount'),
       insertedDurationMs = _nonNegative(
         insertedDurationMs,
         'insertedDurationMs',
       ),
       coverageRatio = _unitClosed(coverageRatio, 'coverageRatio'),
       cuesCovered = _nonNegative(cuesCovered, 'cuesCovered'),
       cuesTotal = _nonNegative(cuesTotal, 'cuesTotal'),
       uniqueClipsUsed = _nonNegative(uniqueClipsUsed, 'uniqueClipsUsed'),
       hookProtectedMs = _nonNegative(hookProtectedMs, 'hookProtectedMs'),
       suppressedCount = _nonNegative(suppressedCount, 'suppressedCount') {
    if (this.cuesCovered > this.cuesTotal) {
      throw ArgumentError.value(
        this.cuesCovered,
        'cuesCovered',
        'must be <= cuesTotal (${this.cuesTotal})',
      );
    }
    if (this.insertCount > 0 && this.insertedDurationMs <= 0) {
      throw ArgumentError.value(
        this.insertedDurationMs,
        'insertedDurationMs',
        'must be > 0 when insertCount is ${this.insertCount}',
      );
    }
  }

  static const jsonKeys = <String>[
    'coverageRatio',
    'cuesCovered',
    'cuesTotal',
    'hookProtectedMs',
    'insertCount',
    'insertedDurationMs',
    'sourceDurationMs',
    'suppressedCount',
    'uniqueClipsUsed',
  ];

  final int sourceDurationMs;
  final int insertCount;
  final int insertedDurationMs;
  final double coverageRatio;
  final int cuesCovered;
  final int cuesTotal;
  final int uniqueClipsUsed;
  final int hookProtectedMs;
  final int suppressedCount;

  Map<String, Object?> toJson() => {
    'coverageRatio': canonicalDouble(coverageRatio, 'coverageRatio'),
    'cuesCovered': cuesCovered,
    'cuesTotal': cuesTotal,
    'hookProtectedMs': hookProtectedMs,
    'insertCount': insertCount,
    'insertedDurationMs': insertedDurationMs,
    'sourceDurationMs': sourceDurationMs,
    'suppressedCount': suppressedCount,
    'uniqueClipsUsed': uniqueClipsUsed,
  };

  String toCanonicalJson() => encodeCanonicalJson(toJson());

  factory BrollCoverageStats.fromJson(Map<String, Object?> json) =>
      BrollCoverageStats(
        sourceDurationMs: requireJsonInt(json, 'sourceDurationMs'),
        insertCount: requireJsonInt(json, 'insertCount'),
        insertedDurationMs: requireJsonInt(json, 'insertedDurationMs'),
        coverageRatio: requireJsonFinite(json, 'coverageRatio'),
        cuesCovered: requireJsonInt(json, 'cuesCovered'),
        cuesTotal: requireJsonInt(json, 'cuesTotal'),
        uniqueClipsUsed: requireJsonInt(json, 'uniqueClipsUsed'),
        hookProtectedMs: requireJsonInt(json, 'hookProtectedMs'),
        suppressedCount: requireJsonInt(json, 'suppressedCount'),
      );

  @override
  bool operator ==(Object other) =>
      other is BrollCoverageStats &&
      other.sourceDurationMs == sourceDurationMs &&
      other.insertCount == insertCount &&
      other.insertedDurationMs == insertedDurationMs &&
      other.coverageRatio == coverageRatio &&
      other.cuesCovered == cuesCovered &&
      other.cuesTotal == cuesTotal &&
      other.uniqueClipsUsed == uniqueClipsUsed &&
      other.hookProtectedMs == hookProtectedMs &&
      other.suppressedCount == suppressedCount;

  @override
  int get hashCode => Object.hash(
    sourceDurationMs,
    insertCount,
    insertedDurationMs,
    coverageRatio,
    cuesCovered,
    cuesTotal,
    uniqueClipsUsed,
    hookProtectedMs,
    suppressedCount,
  );

  @override
  String toString() =>
      'BrollCoverageStats(inserts: $insertCount, '
      'coverage: $coverageRatio, suppressed: $suppressedCount)';

  static int _positive(int value, String name) {
    requirePositiveInt(value, name);
    return value;
  }

  static int _nonNegative(int value, String name) {
    requireNonNegativeInt(value, name);
    return value;
  }

  static double _unitClosed(double value, String name) {
    requireInRange(value, name, 0, 1);
    return canonicalDouble(value, name);
  }
}

/// An audited match that was considered and then rejected.
final class SuppressedBrollCandidate {
  SuppressedBrollCandidate({
    required String clipId,
    required String cueId,
    required this.reason,
    required int timestampMs,
  }) : clipId = requireNonEmptyString(clipId, 'clipId'),
       cueId = requireNonEmptyString(cueId, 'cueId'),
       timestampMs = _nonNegative(timestampMs, 'timestampMs');

  static const jsonKeys = <String>[
    'clipId',
    'cueId',
    'reason',
    'timestampMs',
  ];

  final String clipId;
  final String cueId;
  final BrollSuppressedReason reason;
  final int timestampMs;

  Map<String, Object?> toJson() => {
    'clipId': clipId,
    'cueId': cueId,
    'reason': reason.id,
    'timestampMs': timestampMs,
  };

  String toCanonicalJson() => encodeCanonicalJson(toJson());

  factory SuppressedBrollCandidate.fromJson(Map<String, Object?> json) =>
      SuppressedBrollCandidate(
        clipId: requireJsonString(json, 'clipId'),
        cueId: requireJsonString(json, 'cueId'),
        reason: BrollSuppressedReason.fromJson(json['reason']),
        timestampMs: requireJsonInt(json, 'timestampMs'),
      );

  @override
  bool operator ==(Object other) =>
      other is SuppressedBrollCandidate &&
      other.clipId == clipId &&
      other.cueId == cueId &&
      other.reason == reason &&
      other.timestampMs == timestampMs;

  @override
  int get hashCode => Object.hash(clipId, cueId, reason, timestampMs);

  @override
  String toString() =>
      'SuppressedBrollCandidate($clipId/$cueId ${reason.id} @ $timestampMs)';

  static int _nonNegative(int value, String name) {
    requireNonNegativeInt(value, name);
    return value;
  }
}

/// One FFmpeg input in the overlay command plan.
final class FfmpegOverlayInput {
  FfmpegOverlayInput({
    required String label,
    required String pathPlaceholder,
    this.clipId,
  }) : label = requireNonEmptyString(label, 'label'),
       pathPlaceholder = requireNonEmptyString(
         pathPlaceholder,
         'pathPlaceholder',
       );

  /// Placeholder used for the base / A-roll input.
  static const basePlaceholder = 'BASE';

  /// Build the placeholder used for a B-roll clip input.
  static String clipPlaceholder(String clipId) =>
      'CLIP_${requireNonEmptyString(clipId, 'clipId')}';

  static const jsonKeys = <String>['clipId', 'label', 'pathPlaceholder'];

  final String label;
  final String pathPlaceholder;
  final String? clipId;

  Map<String, Object?> toJson() => {
    'clipId': clipId,
    'label': label,
    'pathPlaceholder': pathPlaceholder,
  };

  String toCanonicalJson() => encodeCanonicalJson(toJson());

  factory FfmpegOverlayInput.fromJson(Map<String, Object?> json) =>
      FfmpegOverlayInput(
        label: requireJsonString(json, 'label'),
        pathPlaceholder: requireJsonString(json, 'pathPlaceholder'),
        clipId: optionalJsonString(json, 'clipId'),
      );

  @override
  bool operator ==(Object other) =>
      other is FfmpegOverlayInput &&
      other.label == label &&
      other.pathPlaceholder == pathPlaceholder &&
      other.clipId == clipId;

  @override
  int get hashCode => Object.hash(label, pathPlaceholder, clipId);

  @override
  String toString() =>
      'FfmpegOverlayInput($label $pathPlaceholder clipId=$clipId)';
}

/// Deterministic FFmpeg overlay / trim filter graph and argument list.
final class FfmpegOverlayFilterGraph {
  FfmpegOverlayFilterGraph({
    required String filterComplex,
    required List<String> args,
    required List<FfmpegOverlayInput> inputs,
    required String outputFilename,
  }) : filterComplex = requireNonEmptyString(filterComplex, 'filterComplex'),
       args = unmodifiableList(args),
       inputs = unmodifiableList(inputs),
       outputFilename = requireNonEmptyString(
         outputFilename,
         'outputFilename',
       ) {
    if (this.args.isEmpty) {
      throw ArgumentError.value(this.args, 'args', 'must not be empty');
    }
    if (this.inputs.isEmpty) {
      throw ArgumentError.value(
        this.inputs,
        'inputs',
        'must contain at least the base input',
      );
    }
    if (this.inputs.first.clipId != null ||
        this.inputs.first.pathPlaceholder != FfmpegOverlayInput.basePlaceholder) {
      throw ArgumentError.value(
        this.inputs.first.pathPlaceholder,
        'inputs[0]',
        'must be the base input with placeholder '
            '${FfmpegOverlayInput.basePlaceholder}',
      );
    }
    if (!this.args.contains(this.filterComplex)) {
      throw ArgumentError.value(
        this.filterComplex,
        'filterComplex',
        'must appear in args',
      );
    }
    if (this.args.last != this.outputFilename) {
      throw ArgumentError.value(
        this.args.last,
        'args',
        'must end with outputFilename ($outputFilename)',
      );
    }
  }

  /// Default composed output file name.
  static const defaultOutputFilename = 'broll_composed.mp4';

  static const jsonKeys = <String>[
    'args',
    'filterComplex',
    'inputs',
    'outputFilename',
  ];

  /// Single deterministic `-filter_complex` string.
  final String filterComplex;

  /// Full FFmpeg argument list (not including the `ffmpeg` binary).
  /// Input paths are placeholders from [inputs] and must be substituted
  /// by the caller.
  final List<String> args;

  /// Input entries: base first, then used clips sorted by [clipId].
  final List<FfmpegOverlayInput> inputs;

  final String outputFilename;

  Map<String, Object?> toJson() => {
    'args': List<String>.from(args),
    'filterComplex': filterComplex,
    'inputs': [for (final input in inputs) input.toJson()],
    'outputFilename': outputFilename,
  };

  String toCanonicalJson() => encodeCanonicalJson(toJson());

  factory FfmpegOverlayFilterGraph.fromJson(Map<String, Object?> json) =>
      FfmpegOverlayFilterGraph(
        filterComplex: requireJsonString(json, 'filterComplex'),
        args: requireJsonStringList(json, 'args'),
        inputs: [
          for (final item in requireJsonList(json, 'inputs'))
            FfmpegOverlayInput.fromJson(asJsonMap(item, 'inputs[]')),
        ],
        outputFilename: requireJsonString(json, 'outputFilename'),
      );

  @override
  bool operator ==(Object other) =>
      other is FfmpegOverlayFilterGraph &&
      other.filterComplex == filterComplex &&
      listEquals(other.args, args) &&
      listEquals(other.inputs, inputs) &&
      other.outputFilename == outputFilename;

  @override
  int get hashCode => Object.hash(
    filterComplex,
    Object.hashAll(args),
    Object.hashAll(inputs),
    outputFilename,
  );

  @override
  String toString() =>
      'FfmpegOverlayFilterGraph(${inputs.length} inputs -> $outputFilename)';
}
