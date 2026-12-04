/// Candidate / selected highlight segments, narrative roles, and
/// source ↔ reel time mapping entries. Web-safe: no dart:io.
library;

import 'highlight_reel_json.dart';

/// Narrative-arc role assigned to a selected highlight segment.
///
/// Declaration order is the stable playback order of the highlight
/// reel: Hook → Build → Climax → CTA.
enum HighlightNarrativeRole {
  /// Opening hook, forced to the front when pinning is enabled.
  hook('hook'),

  /// Build-up / rising action, placed between hook and climax and
  /// sorted by source start for narrative continuity.
  build('build'),

  /// Climax, placed just before the CTA.
  climax('climax'),

  /// Call to action / ending sting, placed last.
  cta('cta');

  const HighlightNarrativeRole(this.id);

  /// Stable wire key.
  final String id;

  static const List<HighlightNarrativeRole> catalog = <HighlightNarrativeRole>[
    HighlightNarrativeRole.hook,
    HighlightNarrativeRole.build,
    HighlightNarrativeRole.climax,
    HighlightNarrativeRole.cta,
  ];

  static HighlightNarrativeRole fromId(String id) {
    for (final value in HighlightNarrativeRole.values) {
      if (value.id == id) return value;
    }
    throw ArgumentError.value(id, 'role', 'unknown highlight narrative role');
  }

  static HighlightNarrativeRole fromJson(Object? json) {
    if (json is! String) {
      throw ArgumentError.value(json, 'role', 'must be a string');
    }
    return fromId(json);
  }

  static HighlightNarrativeRole? optionalFromJson(Object? json) {
    if (json == null) return null;
    return fromJson(json);
  }
}

double _unitScore(double value, String name) {
  requireInRange(value, name, 0, 1);
  return canonicalDouble(value, name);
}

/// One scored candidate interval on the source timeline.
final class HighlightCandidateSegment {
  HighlightCandidateSegment({
    required String id,
    required int sourceStartMs,
    required int sourceEndMs,
    required double audioEnergy,
    required double visualMotion,
    required double subtitleKeywordScore,
    double? manualStarScore,
    bool? isStarred,
    String? label,
    List<String>? keywords,
    this.preferredRole,
  }) : id = requireNonEmptyString(id, 'id'),
       sourceStartMs = _nonNegative(sourceStartMs, 'sourceStartMs'),
       sourceEndMs = _validateEnd(sourceStartMs, sourceEndMs),
       audioEnergy = _unitScore(audioEnergy, 'audioEnergy'),
       visualMotion = _unitScore(visualMotion, 'visualMotion'),
       subtitleKeywordScore = _unitScore(
         subtitleKeywordScore,
         'subtitleKeywordScore',
       ),
       manualStarScore = _unitScore(
         _resolveStarScore(manualStarScore, isStarred),
         'manualStarScore',
       ),
       label = _optionalLabel(label),
       keywords = unmodifiableList(keywords ?? const <String>[]);

  static const jsonKeys = <String>[
    'audioEnergy',
    'id',
    'keywords',
    'label',
    'manualStarScore',
    'preferredRole',
    'sourceDurationMs',
    'sourceEndMs',
    'sourceStartMs',
    'subtitleKeywordScore',
    'visualMotion',
  ];

  /// Non-empty unique identifier.
  final String id;

  /// Inclusive source start, in integer milliseconds (`>= 0`).
  final int sourceStartMs;

  /// Exclusive-feeling source end, in integer milliseconds
  /// (`> sourceStartMs`). Duration is `sourceEndMs - sourceStartMs`.
  final int sourceEndMs;

  /// Normalized audio-energy signal in `[0, 1]`.
  final double audioEnergy;

  /// Normalized visual-motion / cut-density signal in `[0, 1]`.
  final double visualMotion;

  /// Normalized subtitle / keyword hit strength in `[0, 1]`.
  final double subtitleKeywordScore;

  /// Normalized manual star score in `[0, 1]`.
  final double manualStarScore;

  /// Optional editorial label.
  final String? label;

  /// Optional keyword list (order preserved).
  final List<String> keywords;

  /// Optional caller-assigned narrative role hint (e.g. hook or CTA).
  final HighlightNarrativeRole? preferredRole;

  /// Source duration in milliseconds.
  int get sourceDurationMs => sourceEndMs - sourceStartMs;

  /// Convenience: a candidate is starred when [manualStarScore] is
  /// strictly positive.
  bool get isStarred => manualStarScore > 0;

  static int _nonNegative(int value, String name) {
    requireNonNegativeInt(value, name);
    return value;
  }

  static int _validateEnd(int sourceStartMs, int sourceEndMs) {
    requireNonNegativeInt(sourceStartMs, 'sourceStartMs');
    if (sourceEndMs <= sourceStartMs) {
      throw ArgumentError.value(
        sourceEndMs,
        'sourceEndMs',
        'must be > sourceStartMs ($sourceStartMs)',
      );
    }
    return sourceEndMs;
  }

  static double _resolveStarScore(double? manualStarScore, bool? isStarred) {
    if (isStarred == null) {
      return manualStarScore ?? 0;
    }
    if (manualStarScore != null) {
      final score = _unitScore(manualStarScore, 'manualStarScore');
      if (isStarred && score <= 0) {
        throw ArgumentError.value(
          manualStarScore,
          'manualStarScore',
          'must be > 0 when isStarred is true',
        );
      }
      if (!isStarred && score > 0) {
        throw ArgumentError.value(
          manualStarScore,
          'manualStarScore',
          'must be 0 when isStarred is false',
        );
      }
      return score;
    }
    return isStarred ? 1 : 0;
  }

  static String? _optionalLabel(String? label) {
    if (label == null) return null;
    return requireNonEmptyString(label, 'label');
  }

  HighlightCandidateSegment copyWith({
    String? id,
    int? sourceStartMs,
    int? sourceEndMs,
    double? audioEnergy,
    double? visualMotion,
    double? subtitleKeywordScore,
    double? manualStarScore,
    String? label,
    List<String>? keywords,
    HighlightNarrativeRole? preferredRole,
    bool clearPreferredRole = false,
    bool clearLabel = false,
  }) {
    return HighlightCandidateSegment(
      id: id ?? this.id,
      sourceStartMs: sourceStartMs ?? this.sourceStartMs,
      sourceEndMs: sourceEndMs ?? this.sourceEndMs,
      audioEnergy: audioEnergy ?? this.audioEnergy,
      visualMotion: visualMotion ?? this.visualMotion,
      subtitleKeywordScore: subtitleKeywordScore ?? this.subtitleKeywordScore,
      manualStarScore: manualStarScore ?? this.manualStarScore,
      label: clearLabel ? null : (label ?? this.label),
      keywords: keywords ?? this.keywords,
      preferredRole: clearPreferredRole
          ? null
          : (preferredRole ?? this.preferredRole),
    );
  }

  Map<String, Object?> toJson() => {
    'audioEnergy': audioEnergy,
    'id': id,
    'keywords': [for (final keyword in keywords) keyword],
    'label': label,
    'manualStarScore': manualStarScore,
    'preferredRole': preferredRole?.id,
    'sourceDurationMs': sourceDurationMs,
    'sourceEndMs': sourceEndMs,
    'sourceStartMs': sourceStartMs,
    'subtitleKeywordScore': subtitleKeywordScore,
    'visualMotion': visualMotion,
  };

  String toCanonicalJson() => encodeCanonicalJson(toJson());

  factory HighlightCandidateSegment.fromJson(Map<String, Object?> json) {
    final segment = HighlightCandidateSegment(
      id: requireJsonString(json, 'id'),
      sourceStartMs: requireJsonInt(json, 'sourceStartMs'),
      sourceEndMs: requireJsonInt(json, 'sourceEndMs'),
      audioEnergy: requireJsonFinite(json, 'audioEnergy'),
      visualMotion: requireJsonFinite(json, 'visualMotion'),
      subtitleKeywordScore: requireJsonFinite(json, 'subtitleKeywordScore'),
      manualStarScore: requireJsonFinite(json, 'manualStarScore'),
      label: optionalJsonString(json, 'label'),
      keywords: json.containsKey('keywords')
          ? requireJsonStringList(json, 'keywords')
          : const <String>[],
      preferredRole: HighlightNarrativeRole.optionalFromJson(
        json['preferredRole'],
      ),
    );
    if (json.containsKey('sourceDurationMs')) {
      final duration = requireJsonInt(json, 'sourceDurationMs');
      if (duration != segment.sourceDurationMs) {
        throw ArgumentError.value(
          duration,
          'sourceDurationMs',
          'does not match sourceEndMs - sourceStartMs '
              '(${segment.sourceDurationMs})',
        );
      }
    }
    return segment;
  }

  @override
  bool operator ==(Object other) =>
      other is HighlightCandidateSegment &&
      other.id == id &&
      other.sourceStartMs == sourceStartMs &&
      other.sourceEndMs == sourceEndMs &&
      other.audioEnergy == audioEnergy &&
      other.visualMotion == visualMotion &&
      other.subtitleKeywordScore == subtitleKeywordScore &&
      other.manualStarScore == manualStarScore &&
      other.label == label &&
      listEquals(other.keywords, keywords) &&
      other.preferredRole == preferredRole;

  @override
  int get hashCode => Object.hash(
    id,
    sourceStartMs,
    sourceEndMs,
    audioEnergy,
    visualMotion,
    subtitleKeywordScore,
    manualStarScore,
    label,
    Object.hashAll(keywords),
    preferredRole,
  );

  @override
  String toString() =>
      'HighlightCandidateSegment(id: $id, '
      '$sourceStartMs..$sourceEndMs, role: ${preferredRole?.id})';
}

/// Per-signal score summary stored on a selected highlight segment.
final class HighlightScoreBreakdown {
  HighlightScoreBreakdown({
    required double audioEnergy,
    required double visualMotion,
    required double subtitleKeywordScore,
    required double manualStarScore,
    required double compositeScore,
  }) : audioEnergy = _unitScore(audioEnergy, 'audioEnergy'),
       visualMotion = _unitScore(visualMotion, 'visualMotion'),
       subtitleKeywordScore = _unitScore(
         subtitleKeywordScore,
         'subtitleKeywordScore',
       ),
       manualStarScore = _unitScore(manualStarScore, 'manualStarScore'),
       compositeScore = _unitScore(compositeScore, 'compositeScore');

  static const jsonKeys = <String>[
    'audioEnergy',
    'compositeScore',
    'manualStarScore',
    'subtitleKeywordScore',
    'visualMotion',
  ];

  final double audioEnergy;
  final double visualMotion;
  final double subtitleKeywordScore;
  final double manualStarScore;
  final double compositeScore;

  Map<String, Object?> toJson() => {
    'audioEnergy': audioEnergy,
    'compositeScore': compositeScore,
    'manualStarScore': manualStarScore,
    'subtitleKeywordScore': subtitleKeywordScore,
    'visualMotion': visualMotion,
  };

  String toCanonicalJson() => encodeCanonicalJson(toJson());

  factory HighlightScoreBreakdown.fromJson(Map<String, Object?> json) =>
      HighlightScoreBreakdown(
        audioEnergy: requireJsonFinite(json, 'audioEnergy'),
        visualMotion: requireJsonFinite(json, 'visualMotion'),
        subtitleKeywordScore: requireJsonFinite(json, 'subtitleKeywordScore'),
        manualStarScore: requireJsonFinite(json, 'manualStarScore'),
        compositeScore: requireJsonFinite(json, 'compositeScore'),
      );

  @override
  bool operator ==(Object other) =>
      other is HighlightScoreBreakdown &&
      other.audioEnergy == audioEnergy &&
      other.visualMotion == visualMotion &&
      other.subtitleKeywordScore == subtitleKeywordScore &&
      other.manualStarScore == manualStarScore &&
      other.compositeScore == compositeScore;

  @override
  int get hashCode => Object.hash(
    audioEnergy,
    visualMotion,
    subtitleKeywordScore,
    manualStarScore,
    compositeScore,
  );
}

/// One segment accepted into the highlight reel, with source and reel
/// timestamps plus the score summary used to select it.
final class HighlightSelectedSegment {
  HighlightSelectedSegment({
    required String segmentId,
    required List<String> mergedSourceIds,
    required this.role,
    required int sourceStartMs,
    required int sourceEndMs,
    required int reelStartMs,
    required int reelEndMs,
    required this.scores,
  }) : segmentId = requireNonEmptyString(segmentId, 'segmentId'),
       mergedSourceIds = _validateMergedIds(segmentId, mergedSourceIds),
       sourceStartMs = _nonNegative(sourceStartMs, 'sourceStartMs'),
       sourceEndMs = _validateEnd(sourceStartMs, sourceEndMs, 'sourceEndMs'),
       reelStartMs = _nonNegative(reelStartMs, 'reelStartMs'),
       reelEndMs = _validateEnd(reelStartMs, reelEndMs, 'reelEndMs');

  static const jsonKeys = <String>[
    'compositeScore',
    'mergedSourceIds',
    'reelDurationMs',
    'reelEndMs',
    'reelStartMs',
    'role',
    'scores',
    'segmentId',
    'sourceDurationMs',
    'sourceEndMs',
    'sourceStartMs',
  ];

  final String segmentId;
  final List<String> mergedSourceIds;
  final HighlightNarrativeRole role;
  final int sourceStartMs;
  final int sourceEndMs;
  final int reelStartMs;
  final int reelEndMs;
  final HighlightScoreBreakdown scores;

  int get sourceDurationMs => sourceEndMs - sourceStartMs;
  int get reelDurationMs => reelEndMs - reelStartMs;
  double get compositeScore => scores.compositeScore;

  static int _nonNegative(int value, String name) {
    requireNonNegativeInt(value, name);
    return value;
  }

  static int _validateEnd(int start, int end, String name) {
    if (end <= start) {
      throw ArgumentError.value(end, name, 'must be > start ($start)');
    }
    return end;
  }

  static List<String> _validateMergedIds(
    String segmentId,
    List<String> mergedSourceIds,
  ) {
    final ids = unmodifiableList(mergedSourceIds);
    if (ids.isEmpty) {
      throw ArgumentError.value(
        mergedSourceIds,
        'mergedSourceIds',
        'must not be empty',
      );
    }
    final seen = <String>{};
    for (var i = 0; i < ids.length; i++) {
      final id = ids[i];
      if (id.isEmpty) {
        throw ArgumentError.value(
          id,
          'mergedSourceIds[$i]',
          'must not be empty',
        );
      }
      if (!seen.add(id)) {
        throw ArgumentError.value(id, 'mergedSourceIds[$i]', 'duplicate id');
      }
    }
    if (!seen.contains(segmentId)) {
      throw ArgumentError.value(
        segmentId,
        'segmentId',
        'must appear in mergedSourceIds',
      );
    }
    return ids;
  }

  Map<String, Object?> toJson() => {
    'compositeScore': compositeScore,
    'mergedSourceIds': [for (final id in mergedSourceIds) id],
    'reelDurationMs': reelDurationMs,
    'reelEndMs': reelEndMs,
    'reelStartMs': reelStartMs,
    'role': role.id,
    'scores': scores.toJson(),
    'segmentId': segmentId,
    'sourceDurationMs': sourceDurationMs,
    'sourceEndMs': sourceEndMs,
    'sourceStartMs': sourceStartMs,
  };

  String toCanonicalJson() => encodeCanonicalJson(toJson());

  factory HighlightSelectedSegment.fromJson(Map<String, Object?> json) {
    final segment = HighlightSelectedSegment(
      segmentId: requireJsonString(json, 'segmentId'),
      mergedSourceIds: requireJsonStringList(json, 'mergedSourceIds'),
      role: HighlightNarrativeRole.fromJson(json['role']),
      sourceStartMs: requireJsonInt(json, 'sourceStartMs'),
      sourceEndMs: requireJsonInt(json, 'sourceEndMs'),
      reelStartMs: requireJsonInt(json, 'reelStartMs'),
      reelEndMs: requireJsonInt(json, 'reelEndMs'),
      scores: HighlightScoreBreakdown.fromJson(requireJsonMap(json, 'scores')),
    );
    if (json.containsKey('sourceDurationMs') &&
        requireJsonInt(json, 'sourceDurationMs') != segment.sourceDurationMs) {
      throw ArgumentError.value(
        json['sourceDurationMs'],
        'sourceDurationMs',
        'does not match sourceEndMs - sourceStartMs',
      );
    }
    if (json.containsKey('reelDurationMs') &&
        requireJsonInt(json, 'reelDurationMs') != segment.reelDurationMs) {
      throw ArgumentError.value(
        json['reelDurationMs'],
        'reelDurationMs',
        'does not match reelEndMs - reelStartMs',
      );
    }
    if (json.containsKey('compositeScore')) {
      final score = requireJsonFinite(json, 'compositeScore');
      if ((score - segment.compositeScore).abs() > 1e-9) {
        throw ArgumentError.value(
          score,
          'compositeScore',
          'does not match scores.compositeScore (${segment.compositeScore})',
        );
      }
    }
    return segment;
  }

  @override
  bool operator ==(Object other) =>
      other is HighlightSelectedSegment &&
      other.segmentId == segmentId &&
      listEquals(other.mergedSourceIds, mergedSourceIds) &&
      other.role == role &&
      other.sourceStartMs == sourceStartMs &&
      other.sourceEndMs == sourceEndMs &&
      other.reelStartMs == reelStartMs &&
      other.reelEndMs == reelEndMs &&
      other.scores == scores;

  @override
  int get hashCode => Object.hash(
    segmentId,
    Object.hashAll(mergedSourceIds),
    role,
    sourceStartMs,
    sourceEndMs,
    reelStartMs,
    reelEndMs,
    scores,
  );

  @override
  String toString() =>
      'HighlightSelectedSegment(id: $segmentId, role: ${role.id}, '
      'source: $sourceStartMs..$sourceEndMs, '
      'reel: $reelStartMs..$reelEndMs)';
}

/// One source-interval ↔ highlight-reel-interval correspondence.
final class HighlightTimeMappingEntry {
  HighlightTimeMappingEntry({
    required String segmentId,
    required int sourceStartMs,
    required int sourceEndMs,
    required int reelStartMs,
    required int reelEndMs,
    required this.role,
  }) : segmentId = requireNonEmptyString(segmentId, 'segmentId'),
       sourceStartMs = _nonNegative(sourceStartMs, 'sourceStartMs'),
       sourceEndMs = _validateEnd(sourceStartMs, sourceEndMs, 'sourceEndMs'),
       reelStartMs = _nonNegative(reelStartMs, 'reelStartMs'),
       reelEndMs = _validateEnd(reelStartMs, reelEndMs, 'reelEndMs') {
    if (sourceEndMs - sourceStartMs != reelEndMs - reelStartMs) {
      throw ArgumentError(
        'source duration (${sourceEndMs - sourceStartMs}) must equal '
        'reel duration (${reelEndMs - reelStartMs})',
      );
    }
  }

  factory HighlightTimeMappingEntry.fromSegment(
    HighlightSelectedSegment segment,
  ) => HighlightTimeMappingEntry(
    segmentId: segment.segmentId,
    sourceStartMs: segment.sourceStartMs,
    sourceEndMs: segment.sourceEndMs,
    reelStartMs: segment.reelStartMs,
    reelEndMs: segment.reelEndMs,
    role: segment.role,
  );

  static const jsonKeys = <String>[
    'reelEndMs',
    'reelStartMs',
    'role',
    'segmentId',
    'sourceEndMs',
    'sourceStartMs',
  ];

  final String segmentId;
  final int sourceStartMs;
  final int sourceEndMs;
  final int reelStartMs;
  final int reelEndMs;
  final HighlightNarrativeRole role;

  static int _nonNegative(int value, String name) {
    requireNonNegativeInt(value, name);
    return value;
  }

  static int _validateEnd(int start, int end, String name) {
    if (end <= start) {
      throw ArgumentError.value(end, name, 'must be > start ($start)');
    }
    return end;
  }

  Map<String, Object?> toJson() => {
    'reelEndMs': reelEndMs,
    'reelStartMs': reelStartMs,
    'role': role.id,
    'segmentId': segmentId,
    'sourceEndMs': sourceEndMs,
    'sourceStartMs': sourceStartMs,
  };

  String toCanonicalJson() => encodeCanonicalJson(toJson());

  factory HighlightTimeMappingEntry.fromJson(Map<String, Object?> json) =>
      HighlightTimeMappingEntry(
        segmentId: requireJsonString(json, 'segmentId'),
        sourceStartMs: requireJsonInt(json, 'sourceStartMs'),
        sourceEndMs: requireJsonInt(json, 'sourceEndMs'),
        reelStartMs: requireJsonInt(json, 'reelStartMs'),
        reelEndMs: requireJsonInt(json, 'reelEndMs'),
        role: HighlightNarrativeRole.fromJson(json['role']),
      );

  @override
  bool operator ==(Object other) =>
      other is HighlightTimeMappingEntry &&
      other.segmentId == segmentId &&
      other.sourceStartMs == sourceStartMs &&
      other.sourceEndMs == sourceEndMs &&
      other.reelStartMs == reelStartMs &&
      other.reelEndMs == reelEndMs &&
      other.role == role;

  @override
  int get hashCode => Object.hash(
    segmentId,
    sourceStartMs,
    sourceEndMs,
    reelStartMs,
    reelEndMs,
    role,
  );
}
