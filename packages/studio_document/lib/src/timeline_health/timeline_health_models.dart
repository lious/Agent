part of 'timeline_health.dart';

/// One clip on a [TimelineHealthTrack].
final class TimelineHealthClip {
  TimelineHealthClip({
    required this.clipId,
    required this.trackId,
    required this.startMs,
    required this.endMs,
    this.assetId = '',
    this.sourceInMs = 0,
    this.sourceOutMs = 0,
  }) {
    _validateId(clipId, field: 'clipId');
    _validateId(trackId, field: 'trackId');
    _validateOptionalId(assetId, field: 'assetId');
  }

  factory TimelineHealthClip.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    return TimelineHealthClip(
      clipId: _asString(map['clipId'], field: 'clipId'),
      trackId: _asString(map['trackId'], field: 'trackId'),
      assetId: _asString(map['assetId'], defaultValue: '', field: 'assetId'),
      startMs: _asInt(map['startMs'], field: 'startMs'),
      endMs: _asInt(map['endMs'], field: 'endMs'),
      sourceInMs: _asInt(
        map['sourceInMs'],
        defaultValue: 0,
        field: 'sourceInMs',
      ),
      sourceOutMs: _asInt(
        map['sourceOutMs'],
        defaultValue: 0,
        field: 'sourceOutMs',
      ),
    );
  }

  final String clipId;
  final String trackId;
  final String assetId;
  final int startMs;
  final int endMs;
  final int sourceInMs;
  final int sourceOutMs;

  int get durationMs => endMs - startMs;
  int get sourceDurationMs => sourceOutMs - sourceInMs;

  TimelineHealthClip copyWith({
    String? clipId,
    String? trackId,
    String? assetId,
    int? startMs,
    int? endMs,
    int? sourceInMs,
    int? sourceOutMs,
  }) => TimelineHealthClip(
    clipId: clipId ?? this.clipId,
    trackId: trackId ?? this.trackId,
    assetId: assetId ?? this.assetId,
    startMs: startMs ?? this.startMs,
    endMs: endMs ?? this.endMs,
    sourceInMs: sourceInMs ?? this.sourceInMs,
    sourceOutMs: sourceOutMs ?? this.sourceOutMs,
  );

  Map<String, Object?> toJson() => {
    'assetId': assetId,
    'clipId': clipId,
    'endMs': endMs,
    'sourceInMs': sourceInMs,
    'sourceOutMs': sourceOutMs,
    'startMs': startMs,
    'trackId': trackId,
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  @override
  bool operator ==(Object other) =>
      other is TimelineHealthClip && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// One track in a [TimelineHealthSnapshot].
final class TimelineHealthTrack {
  TimelineHealthTrack({
    required this.trackId,
    required this.kind,
    this.muted = false,
    this.locked = false,
    List<TimelineHealthClip> clips = const [],
  }) : clips = List.unmodifiable(clips) {
    _validateId(trackId, field: 'trackId');
    _validateResourceLimit(this.clips.length, _maxEntries, field: 'clips');
    for (final clip in this.clips) {
      if (clip.trackId != trackId) {
        throw TimelineHealthException(
          TimelineHealthCodes.invalidStructure,
          path: 'clips.${clip.clipId}.trackId',
          message: 'clip trackId "${clip.trackId}" must match "$trackId"',
        );
      }
    }
    _validateUniqueIds(this.clips.map((clip) => clip.clipId), field: 'clips');
  }

  factory TimelineHealthTrack.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    return TimelineHealthTrack(
      trackId: _asString(map['trackId'], field: 'trackId'),
      kind: _parseEnum(
        map['kind'],
        values: TimelineHealthTrackKind.values,
        field: 'kind',
      ),
      muted: _asBool(map['muted'], defaultValue: false, field: 'muted'),
      locked: _asBool(map['locked'], defaultValue: false, field: 'locked'),
      clips: [
        for (final item in _asMapList(map['clips'], 'clips'))
          TimelineHealthClip.fromJson(item),
      ],
    );
  }

  final String trackId;
  final TimelineHealthTrackKind kind;
  final bool muted;
  final bool locked;
  final List<TimelineHealthClip> clips;

  TimelineHealthTrack copyWith({
    String? trackId,
    TimelineHealthTrackKind? kind,
    bool? muted,
    bool? locked,
    List<TimelineHealthClip>? clips,
  }) => TimelineHealthTrack(
    trackId: trackId ?? this.trackId,
    kind: kind ?? this.kind,
    muted: muted ?? this.muted,
    locked: locked ?? this.locked,
    clips: clips ?? this.clips,
  );

  Map<String, Object?> toJson() => {
    'clips': [for (final clip in clips) clip.toJson()],
    'kind': kind.name,
    'locked': locked,
    'muted': muted,
    'trackId': trackId,
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  @override
  bool operator ==(Object other) =>
      other is TimelineHealthTrack && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// One caption / subtitle entry in a snapshot.
final class TimelineHealthCaption {
  TimelineHealthCaption({
    required this.captionId,
    required this.trackId,
    required this.startMs,
    required this.endMs,
    this.text = '',
    this.userEdited = false,
  }) {
    _validateId(captionId, field: 'captionId');
    _validateId(trackId, field: 'trackId');
    _validateText(text, field: 'text');
  }

  factory TimelineHealthCaption.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    return TimelineHealthCaption(
      captionId: _asString(map['captionId'], field: 'captionId'),
      trackId: _asString(map['trackId'], field: 'trackId'),
      startMs: _asInt(map['startMs'], field: 'startMs'),
      endMs: _asInt(map['endMs'], field: 'endMs'),
      text: _asString(map['text'], defaultValue: '', field: 'text'),
      userEdited: _asBool(
        map['userEdited'],
        defaultValue: false,
        field: 'userEdited',
      ),
    );
  }

  final String captionId;
  final String trackId;
  final int startMs;
  final int endMs;
  final String text;
  final bool userEdited;

  bool get isBlank => text.trim().isEmpty;

  TimelineHealthCaption copyWith({
    String? captionId,
    String? trackId,
    int? startMs,
    int? endMs,
    String? text,
    bool? userEdited,
  }) => TimelineHealthCaption(
    captionId: captionId ?? this.captionId,
    trackId: trackId ?? this.trackId,
    startMs: startMs ?? this.startMs,
    endMs: endMs ?? this.endMs,
    text: text ?? this.text,
    userEdited: userEdited ?? this.userEdited,
  );

  Map<String, Object?> toJson() => {
    'captionId': captionId,
    'endMs': endMs,
    'startMs': startMs,
    'text': text,
    'trackId': trackId,
    'userEdited': userEdited,
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  @override
  bool operator ==(Object other) =>
      other is TimelineHealthCaption && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// One keyframe attached to a clip.
final class TimelineHealthKeyframe {
  TimelineHealthKeyframe({
    required this.keyframeId,
    required this.clipId,
    required this.property,
    required this.timeMs,
    this.value,
  }) {
    _validateId(keyframeId, field: 'keyframeId');
    _validateId(clipId, field: 'clipId');
    if (property.trim().isEmpty) {
      throw TimelineHealthException(
        TimelineHealthCodes.invalidStructure,
        path: 'property',
        message: 'property must not be empty',
      );
    }
    _validateText(property, field: 'property');
    _asPrimitive(value, field: 'value');
  }

  factory TimelineHealthKeyframe.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    return TimelineHealthKeyframe(
      keyframeId: _asString(map['keyframeId'], field: 'keyframeId'),
      clipId: _asString(map['clipId'], field: 'clipId'),
      property: _asString(map['property'], field: 'property'),
      timeMs: _asInt(map['timeMs'], field: 'timeMs'),
      value: _asPrimitive(map['value'], field: 'value'),
    );
  }

  final String keyframeId;
  final String clipId;
  final String property;
  final int timeMs;
  final Object? value;

  TimelineHealthKeyframe copyWith({
    String? keyframeId,
    String? clipId,
    String? property,
    int? timeMs,
    Object? value,
    bool clearValue = false,
  }) => TimelineHealthKeyframe(
    keyframeId: keyframeId ?? this.keyframeId,
    clipId: clipId ?? this.clipId,
    property: property ?? this.property,
    timeMs: timeMs ?? this.timeMs,
    value: clearValue ? null : (value ?? this.value),
  );

  Map<String, Object?> toJson() => {
    'clipId': clipId,
    'keyframeId': keyframeId,
    'property': property,
    'timeMs': timeMs,
    'value': _jsonPrimitive(value),
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  @override
  bool operator ==(Object other) =>
      other is TimelineHealthKeyframe && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// One media asset referenced by the project.
final class TimelineHealthAsset {
  TimelineHealthAsset({
    required this.assetId,
    required this.isOnline,
    required this.durationMs,
  }) {
    _validateId(assetId, field: 'assetId');
    _validateNonNegativeInt(durationMs, field: 'durationMs');
  }

  factory TimelineHealthAsset.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    return TimelineHealthAsset(
      assetId: _asString(map['assetId'], field: 'assetId'),
      isOnline: _asBool(map['isOnline'], field: 'isOnline'),
      durationMs: _asInt(map['durationMs'], field: 'durationMs'),
    );
  }

  final String assetId;
  final bool isOnline;
  final int durationMs;

  Map<String, Object?> toJson() => {
    'assetId': assetId,
    'durationMs': durationMs,
    'isOnline': isOnline,
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  @override
  bool operator ==(Object other) =>
      other is TimelineHealthAsset && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// Immutable project/timeline snapshot consumed by the analyzer.
final class TimelineHealthSnapshot {
  TimelineHealthSnapshot({
    required this.projectId,
    required this.timelineId,
    this.programDurationMs,
    List<TimelineHealthTrack> tracks = const [],
    List<TimelineHealthCaption> captions = const [],
    List<TimelineHealthKeyframe> keyframes = const [],
    List<TimelineHealthAsset> assets = const [],
  }) : tracks = List.unmodifiable(tracks),
       captions = List.unmodifiable(captions),
       keyframes = List.unmodifiable(keyframes),
       assets = List.unmodifiable(assets) {
    _validateId(projectId, field: 'projectId');
    _validateId(timelineId, field: 'timelineId');
    if (programDurationMs != null) {
      _validateNonNegativeInt(programDurationMs!, field: 'programDurationMs');
    }
    _validateResourceLimit(this.tracks.length, _maxEntries, field: 'tracks');
    _validateResourceLimit(
      this.captions.length,
      _maxEntries,
      field: 'captions',
    );
    _validateResourceLimit(
      this.keyframes.length,
      _maxEntries,
      field: 'keyframes',
    );
    _validateResourceLimit(this.assets.length, _maxEntries, field: 'assets');
    _validateUniqueIds(
      this.tracks.map((track) => track.trackId),
      field: 'tracks',
    );
    _validateUniqueIds(
      this.captions.map((caption) => caption.captionId),
      field: 'captions',
    );
    _validateUniqueIds(
      this.keyframes.map((keyframe) => keyframe.keyframeId),
      field: 'keyframes',
    );
    _validateUniqueIds(
      this.assets.map((asset) => asset.assetId),
      field: 'assets',
    );
    final clipIds = <String>[];
    for (final track in this.tracks) {
      for (final clip in track.clips) {
        clipIds.add(clip.clipId);
      }
    }
    _validateUniqueIds(clipIds, field: 'clips');
  }

  factory TimelineHealthSnapshot.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    return TimelineHealthSnapshot(
      projectId: _asString(map['projectId'], field: 'projectId'),
      timelineId: _asString(map['timelineId'], field: 'timelineId'),
      programDurationMs: _asIntOrNull(
        map['programDurationMs'],
        field: 'programDurationMs',
      ),
      tracks: [
        for (final item in _asMapList(map['tracks'], 'tracks'))
          TimelineHealthTrack.fromJson(item),
      ],
      captions: [
        for (final item in _asMapList(map['captions'], 'captions'))
          TimelineHealthCaption.fromJson(item),
      ],
      keyframes: [
        for (final item in _asMapList(map['keyframes'], 'keyframes'))
          TimelineHealthKeyframe.fromJson(item),
      ],
      assets: [
        for (final item in _asMapList(map['assets'], 'assets'))
          TimelineHealthAsset.fromJson(item),
      ],
    );
  }

  final String projectId;
  final String timelineId;
  final int? programDurationMs;
  final List<TimelineHealthTrack> tracks;
  final List<TimelineHealthCaption> captions;
  final List<TimelineHealthKeyframe> keyframes;
  final List<TimelineHealthAsset> assets;

  /// Explicit program duration, or the max video/audio clip `endMs`.
  int get resolvedProgramDurationMs {
    if (programDurationMs != null) return programDurationMs!;
    var maxEnd = 0;
    for (final track in tracks) {
      if (track.kind == TimelineHealthTrackKind.subtitle) continue;
      for (final clip in track.clips) {
        if (clip.endMs > maxEnd) maxEnd = clip.endMs;
      }
    }
    return maxEnd;
  }

  TimelineHealthTrack? trackById(String trackId) {
    for (final track in tracks) {
      if (track.trackId == trackId) return track;
    }
    return null;
  }

  TimelineHealthClip? clipById(String clipId) {
    for (final track in tracks) {
      for (final clip in track.clips) {
        if (clip.clipId == clipId) return clip;
      }
    }
    return null;
  }

  TimelineHealthAsset? assetById(String assetId) {
    for (final asset in assets) {
      if (asset.assetId == assetId) return asset;
    }
    return null;
  }

  TimelineHealthSnapshot copyWith({
    String? projectId,
    String? timelineId,
    int? programDurationMs,
    bool clearProgramDurationMs = false,
    List<TimelineHealthTrack>? tracks,
    List<TimelineHealthCaption>? captions,
    List<TimelineHealthKeyframe>? keyframes,
    List<TimelineHealthAsset>? assets,
  }) => TimelineHealthSnapshot(
    projectId: projectId ?? this.projectId,
    timelineId: timelineId ?? this.timelineId,
    programDurationMs: clearProgramDurationMs
        ? null
        : (programDurationMs ?? this.programDurationMs),
    tracks: tracks ?? this.tracks,
    captions: captions ?? this.captions,
    keyframes: keyframes ?? this.keyframes,
    assets: assets ?? this.assets,
  );

  Map<String, Object?> toJson() => {
    'assets': [for (final asset in assets) asset.toJson()],
    'captions': [for (final caption in captions) caption.toJson()],
    'keyframes': [for (final keyframe in keyframes) keyframe.toJson()],
    'programDurationMs': programDurationMs,
    'projectId': projectId,
    'schemaVersion': timelineHealthSnapshotSchemaVersion,
    'timelineId': timelineId,
    'tracks': [for (final track in tracks) track.toJson()],
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  @override
  bool operator ==(Object other) =>
      other is TimelineHealthSnapshot && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// One deterministic diagnostic produced by [TimelineHealthAnalyzer].
final class TimelineHealthIssue {
  TimelineHealthIssue({
    required this.issueId,
    required this.code,
    required this.category,
    required this.severity,
    required this.description,
    this.trackId,
    this.clipId,
    this.assetId,
    this.captionId,
    this.keyframeId,
    List<String> relatedIds = const [],
    this.startMs,
    this.endMs,
    this.gapMs,
  }) : relatedIds = List.unmodifiable(relatedIds) {
    _validateId(issueId, field: 'issueId');
    if (code.trim().isEmpty) {
      throw TimelineHealthException(
        TimelineHealthCodes.invalidStructure,
        path: 'code',
        message: 'code must not be empty',
      );
    }
    _validateText(code, field: 'code');
    _validateText(description, field: 'description');
    _validateOptionalId(trackId, field: 'trackId');
    _validateOptionalId(clipId, field: 'clipId');
    _validateOptionalId(assetId, field: 'assetId');
    _validateOptionalId(captionId, field: 'captionId');
    _validateOptionalId(keyframeId, field: 'keyframeId');
    _validateResourceLimit(
      this.relatedIds.length,
      _maxRelatedIds,
      field: 'relatedIds',
    );
    for (final id in this.relatedIds) {
      _validateId(id, field: 'relatedIds');
    }
  }

  factory TimelineHealthIssue.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    return TimelineHealthIssue(
      issueId: _asString(map['issueId'], field: 'issueId'),
      code: _asString(map['code'], field: 'code'),
      category: _parseEnum(
        map['category'],
        values: TimelineHealthCategory.values,
        field: 'category',
      ),
      severity: _parseEnum(
        map['severity'],
        values: TimelineHealthSeverity.values,
        field: 'severity',
      ),
      description: _asString(map['description'], field: 'description'),
      trackId: _emptyToNull(_asStringOrNull(map['trackId'])),
      clipId: _emptyToNull(_asStringOrNull(map['clipId'])),
      assetId: _emptyToNull(_asStringOrNull(map['assetId'])),
      captionId: _emptyToNull(_asStringOrNull(map['captionId'])),
      keyframeId: _emptyToNull(_asStringOrNull(map['keyframeId'])),
      relatedIds: _asStringList(map['relatedIds'], 'relatedIds'),
      startMs: _asIntOrNull(map['startMs'], field: 'startMs'),
      endMs: _asIntOrNull(map['endMs'], field: 'endMs'),
      gapMs: _asIntOrNull(map['gapMs'], field: 'gapMs'),
    );
  }

  final String issueId;
  final String code;
  final TimelineHealthCategory category;
  final TimelineHealthSeverity severity;
  final String description;
  final String? trackId;
  final String? clipId;
  final String? assetId;
  final String? captionId;
  final String? keyframeId;
  final List<String> relatedIds;
  final int? startMs;
  final int? endMs;
  final int? gapMs;

  Map<String, Object?> toJson() => {
    'assetId': assetId,
    'captionId': captionId,
    'category': category.name,
    'clipId': clipId,
    'code': code,
    'description': description,
    'endMs': endMs,
    'gapMs': gapMs,
    'issueId': issueId,
    'keyframeId': keyframeId,
    'relatedIds': relatedIds,
    'severity': severity.name,
    'startMs': startMs,
    'trackId': trackId,
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  @override
  bool operator ==(Object other) =>
      other is TimelineHealthIssue && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// One lossless, previewable, reversible auto-fix action.
final class TimelineFixAction {
  TimelineFixAction({
    required this.actionId,
    required this.issueId,
    required this.kind,
    required this.targetId,
    required this.previewDescription,
    required Map<String, Object?> beforeState,
    required Map<String, Object?> afterState,
    required this.undoHint,
    this.reversible = true,
    this.strategy,
  }) : beforeState = Map<String, Object?>.unmodifiable(
         Map<String, Object?>.from(beforeState),
       ),
       afterState = Map<String, Object?>.unmodifiable(
         Map<String, Object?>.from(afterState),
       ) {
    _validateId(actionId, field: 'actionId');
    _validateId(issueId, field: 'issueId');
    _validateId(targetId, field: 'targetId');
    _validateText(previewDescription, field: 'previewDescription');
    _validateText(undoHint, field: 'undoHint');
    if (!reversible) {
      throw TimelineHealthException(
        TimelineHealthCodes.invalidStructure,
        path: 'reversible',
        message: 'auto-fix actions must be reversible',
      );
    }
  }

  factory TimelineFixAction.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    final rawStrategy = _emptyToNull(_asStringOrNull(map['strategy']));
    return TimelineFixAction(
      actionId: _asString(map['actionId'], field: 'actionId'),
      issueId: _asString(map['issueId'], field: 'issueId'),
      kind: _parseEnum(
        map['kind'],
        values: TimelineFixActionKind.values,
        field: 'kind',
      ),
      targetId: _asString(map['targetId'], field: 'targetId'),
      reversible: _asBool(
        map['reversible'],
        defaultValue: true,
        field: 'reversible',
      ),
      previewDescription: _asString(
        map['previewDescription'],
        field: 'previewDescription',
      ),
      beforeState: _requireMap(map['beforeState'], 'beforeState'),
      afterState: _requireMap(map['afterState'], 'afterState'),
      undoHint: _asString(map['undoHint'], field: 'undoHint'),
      strategy: rawStrategy == null
          ? null
          : _parseEnum(
              rawStrategy,
              values: TimelineMicroGapFixStrategy.values,
              field: 'strategy',
            ),
    );
  }

  final String actionId;
  final String issueId;
  final TimelineFixActionKind kind;
  final String targetId;
  final bool reversible;
  final String previewDescription;
  final Map<String, Object?> beforeState;
  final Map<String, Object?> afterState;
  final String undoHint;
  final TimelineMicroGapFixStrategy? strategy;

  Map<String, Object?> toJson() => {
    'actionId': actionId,
    'afterState': afterState,
    'beforeState': beforeState,
    'issueId': issueId,
    'kind': kind.name,
    'previewDescription': previewDescription,
    'reversible': reversible,
    'strategy': strategy?.name,
    'targetId': targetId,
    'undoHint': undoHint,
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  @override
  bool operator ==(Object other) =>
      other is TimelineFixAction && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// Immutable counts rolled up from a [TimelineHealthReport].
final class TimelineHealthStats {
  const TimelineHealthStats({
    required this.issueCount,
    required this.errorCount,
    required this.warningCount,
    required this.infoCount,
    required this.fixActionCount,
    required this.manualReviewCount,
    required this.categoryCounts,
  });

  factory TimelineHealthStats.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    final rawCounts = map['categoryCounts'];
    final counts = <String, int>{};
    if (rawCounts != null) {
      final countMap = _requireMap(rawCounts, 'categoryCounts');
      for (final entry in countMap.entries) {
        counts[entry.key] = _asInt(
          entry.value,
          field: 'categoryCounts.${entry.key}',
        );
      }
    }
    return TimelineHealthStats(
      issueCount: _asInt(map['issueCount'], field: 'issueCount'),
      errorCount: _asInt(map['errorCount'], field: 'errorCount'),
      warningCount: _asInt(map['warningCount'], field: 'warningCount'),
      infoCount: _asInt(map['infoCount'], field: 'infoCount'),
      fixActionCount: _asInt(map['fixActionCount'], field: 'fixActionCount'),
      manualReviewCount: _asInt(
        map['manualReviewCount'],
        field: 'manualReviewCount',
      ),
      categoryCounts: counts,
    );
  }

  final int issueCount;
  final int errorCount;
  final int warningCount;
  final int infoCount;
  final int fixActionCount;
  final int manualReviewCount;
  final Map<String, int> categoryCounts;

  Map<String, Object?> toJson() {
    final keys = categoryCounts.keys.toList()..sort();
    return {
      'categoryCounts': {for (final key in keys) key: categoryCounts[key]},
      'errorCount': errorCount,
      'fixActionCount': fixActionCount,
      'infoCount': infoCount,
      'issueCount': issueCount,
      'manualReviewCount': manualReviewCount,
      'warningCount': warningCount,
    };
  }

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  @override
  bool operator ==(Object other) =>
      other is TimelineHealthStats && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// Immutable, JSON-canonical health report with auto-fix actions.
final class TimelineHealthReport {
  TimelineHealthReport({
    required this.projectId,
    required this.timelineId,
    required this.programDurationMs,
    required this.snapshotHash,
    required this.configHash,
    required this.healthScore,
    required this.grade,
    required this.stats,
    required List<TimelineHealthIssue> issues,
    required List<TimelineFixAction> fixActions,
    required List<String> manualReviewIssueIds,
  }) : issues = List.unmodifiable(issues),
       fixActions = List.unmodifiable(fixActions),
       manualReviewIssueIds = List.unmodifiable(manualReviewIssueIds) {
    _validateId(projectId, field: 'projectId');
    _validateId(timelineId, field: 'timelineId');
    _validateNonNegativeInt(programDurationMs, field: 'programDurationMs');
    _validateText(snapshotHash, field: 'snapshotHash');
    _validateText(configHash, field: 'configHash');
    if (healthScore < 0 || healthScore > 100) {
      throw TimelineHealthException(
        TimelineHealthCodes.invalidRange,
        path: 'healthScore',
        message: 'healthScore must be in 0..100, got $healthScore',
      );
    }
    for (final id in this.manualReviewIssueIds) {
      _validateId(id, field: 'manualReviewIssueIds');
    }
  }

  factory TimelineHealthReport.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    return TimelineHealthReport(
      projectId: _asString(map['projectId'], field: 'projectId'),
      timelineId: _asString(map['timelineId'], field: 'timelineId'),
      programDurationMs: _asInt(
        map['programDurationMs'],
        field: 'programDurationMs',
      ),
      snapshotHash: _asString(map['snapshotHash'], field: 'snapshotHash'),
      configHash: _asString(map['configHash'], field: 'configHash'),
      healthScore: _asInt(map['healthScore'], field: 'healthScore'),
      grade: _parseEnum(
        map['grade'],
        values: TimelineHealthGrade.values,
        field: 'grade',
      ),
      stats: TimelineHealthStats.fromJson(_requireMap(map['stats'], 'stats')),
      issues: [
        for (final item in _asMapList(map['issues'], 'issues'))
          TimelineHealthIssue.fromJson(item),
      ],
      fixActions: [
        for (final item in _asMapList(map['fixActions'], 'fixActions'))
          TimelineFixAction.fromJson(item),
      ],
      manualReviewIssueIds: _asStringList(
        map['manualReviewIssueIds'],
        'manualReviewIssueIds',
      ),
    );
  }

  final String projectId;
  final String timelineId;
  final int programDurationMs;
  final String snapshotHash;
  final String configHash;
  final int healthScore;
  final TimelineHealthGrade grade;
  final TimelineHealthStats stats;
  final List<TimelineHealthIssue> issues;
  final List<TimelineFixAction> fixActions;
  final List<String> manualReviewIssueIds;

  Map<String, Object?> toJson() => {
    'configHash': configHash,
    'fixActions': [for (final action in fixActions) action.toJson()],
    'grade': grade.name,
    'healthScore': healthScore,
    'issues': [for (final issue in issues) issue.toJson()],
    'manualReviewIssueIds': manualReviewIssueIds,
    'programDurationMs': programDurationMs,
    'projectId': projectId,
    'schemaVersion': timelineHealthReportSchemaVersion,
    'snapshotHash': snapshotHash,
    'stats': stats.toJson(),
    'timelineId': timelineId,
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  @override
  bool operator ==(Object other) =>
      other is TimelineHealthReport && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// Preview of applying a plan: new snapshot plus reversible rollback data.
final class TimelineFixPreview {
  TimelineFixPreview({
    required this.before,
    required this.after,
    required List<TimelineFixAction> appliedActions,
  }) : appliedActions = List.unmodifiable(appliedActions);

  factory TimelineFixPreview.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    return TimelineFixPreview(
      before: TimelineHealthSnapshot.fromJson(
        _requireMap(map['before'], 'before'),
      ),
      after: TimelineHealthSnapshot.fromJson(
        _requireMap(map['after'], 'after'),
      ),
      appliedActions: [
        for (final item in _asMapList(map['appliedActions'], 'appliedActions'))
          TimelineFixAction.fromJson(item),
      ],
    );
  }

  final TimelineHealthSnapshot before;
  final TimelineHealthSnapshot after;
  final List<TimelineFixAction> appliedActions;

  /// Restore the pre-fix snapshot (the original is never mutated).
  TimelineHealthSnapshot revert() =>
      TimelineHealthSnapshot.fromJson(before.toJson());

  Map<String, Object?> toJson() => {
    'after': after.toJson(),
    'appliedActions': [for (final action in appliedActions) action.toJson()],
    'before': before.toJson(),
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  @override
  bool operator ==(Object other) =>
      other is TimelineFixPreview && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}
