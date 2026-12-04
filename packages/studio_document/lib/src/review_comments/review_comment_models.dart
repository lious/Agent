part of 'review_comments.dart';

/// Inclusive millisecond span for a review comment.
///
/// A point comment uses `endMs == null` (omitted) or `endMs == startMs`.
/// A range comment requires `0 <= startMs < endMs`.
final class ReviewTimecodeRange {
  ReviewTimecodeRange({required this.startMs, this.endMs}) {
    _validateNonNegativeInt(startMs, field: 'startMs');
    if (endMs != null) {
      _validateNonNegativeInt(endMs!, field: 'endMs');
      if (endMs! < startMs) {
        throw ClientReviewException(
          ClientReviewCodes.invalidRange,
          path: 'endMs',
          message: 'endMs ($endMs) must be >= startMs ($startMs)',
        );
      }
    }
  }

  factory ReviewTimecodeRange.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    return ReviewTimecodeRange(
      startMs: _asInt(map['startMs'], field: 'startMs'),
      endMs: _asIntOrNull(map['endMs'], field: 'endMs'),
    );
  }

  factory ReviewTimecodeRange.point(int startMs) =>
      ReviewTimecodeRange(startMs: startMs);

  factory ReviewTimecodeRange.span({
    required int startMs,
    required int endMs,
  }) => ReviewTimecodeRange(startMs: startMs, endMs: endMs);

  final int startMs;

  /// Exclusive of nothing: omitted for a default point, or `>= startMs`.
  final int? endMs;

  /// True when this is a single instant rather than an open interval.
  bool get isPoint => endMs == null || endMs == startMs;

  /// True when this is a proper interval (`endMs > startMs`).
  bool get isRange => endMs != null && endMs! > startMs;

  /// Inclusive end; a point reports [startMs].
  int get resolvedEndMs => endMs ?? startMs;

  /// Inclusive overlap with [other].
  bool intersects(ReviewTimecodeRange other) =>
      startMs <= other.resolvedEndMs && other.startMs <= resolvedEndMs;

  Map<String, Object?> toJson() => {
    if (endMs != null) 'endMs': endMs,
    'startMs': startMs,
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  @override
  bool operator ==(Object other) =>
      other is ReviewTimecodeRange && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// Optional attachment referenced by a [ReviewComment].
///
/// At least one of [uri] or [logicalPath] must be provided.
final class ReviewAttachmentRef {
  ReviewAttachmentRef({
    required this.id,
    required this.kind,
    String? uri,
    String? logicalPath,
  }) : uri = _emptyToNull(uri),
       logicalPath = _emptyToNull(logicalPath) {
    _validateId(id, field: 'attachmentRefs.id');
    _validateNonEmptyText(kind, field: 'attachmentRefs.kind', maxChars: 128);
    if (this.uri != null) {
      _validateText(this.uri!, field: 'attachmentRefs.uri', maxChars: 4096);
    }
    if (this.logicalPath != null) {
      _validateText(
        this.logicalPath!,
        field: 'attachmentRefs.logicalPath',
        maxChars: 4096,
      );
    }
    if (this.uri == null && this.logicalPath == null) {
      throw const ClientReviewException(
        ClientReviewCodes.invalidStructure,
        path: 'attachmentRefs',
        message: 'attachment must provide uri or logicalPath',
      );
    }
  }

  factory ReviewAttachmentRef.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    return ReviewAttachmentRef(
      id: _asString(map['id'], field: 'attachmentRefs.id'),
      kind: _asString(map['kind'], field: 'attachmentRefs.kind'),
      uri: _asStringOrNull(map['uri']),
      logicalPath: _asStringOrNull(map['logicalPath']),
    );
  }

  final String id;
  final String kind;
  final String? uri;
  final String? logicalPath;

  Map<String, Object?> toJson() => {
    'id': id,
    'kind': kind,
    if (logicalPath != null) 'logicalPath': logicalPath,
    if (uri != null) 'uri': uri,
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  @override
  bool operator ==(Object other) =>
      other is ReviewAttachmentRef && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// One immutable reply in a [ReviewComment] thread.
final class ReviewReply {
  ReviewReply({
    required this.replyId,
    required this.authorId,
    required this.body,
    required this.createdAtEpochMs,
  }) {
    _validateId(replyId, field: 'replies.replyId');
    _validateId(authorId, field: 'replies.authorId');
    _validateNonEmptyText(body, field: 'replies.body');
    _validateNonNegativeInt(
      createdAtEpochMs,
      field: 'replies.createdAtEpochMs',
    );
  }

  factory ReviewReply.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    return ReviewReply(
      replyId: _asString(map['replyId'], field: 'replies.replyId'),
      authorId: _asString(map['authorId'], field: 'replies.authorId'),
      body: _asString(map['body'], field: 'replies.body'),
      createdAtEpochMs: _asInt(
        map['createdAtEpochMs'],
        field: 'replies.createdAtEpochMs',
      ),
    );
  }

  final String replyId;
  final String authorId;
  final String body;
  final int createdAtEpochMs;

  Map<String, Object?> toJson() => {
    'authorId': authorId,
    'body': body,
    'createdAtEpochMs': createdAtEpochMs,
    'replyId': replyId,
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  @override
  bool operator ==(Object other) =>
      other is ReviewReply && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// One immutable client-review comment, anchored to a timeline point or range.
final class ReviewComment {
  ReviewComment({
    required this.commentId,
    required this.sessionId,
    required this.startMs,
    int? endMs,
    required this.severity,
    required this.status,
    required this.authorId,
    String? authorDisplayName,
    this.assigneeId,
    required this.body,
    List<ReviewAttachmentRef> attachmentRefs = const [],
    List<ReviewReply> replies = const [],
    required this.createdAtEpochMs,
    required this.updatedAtEpochMs,
  }) : endMs = endMs,
       authorDisplayName = _emptyToNull(authorDisplayName),
       attachmentRefs = attachmentRefs.isEmpty
           ? const []
           : List.unmodifiable(attachmentRefs),
       replies = replies.isEmpty ? const [] : _sortedReplies(replies) {
    _validateId(commentId, field: 'commentId');
    _validateId(sessionId, field: 'sessionId');
    _validateId(authorId, field: 'authorId');
    if (this.authorDisplayName != null) {
      _validateText(
        this.authorDisplayName!,
        field: 'authorDisplayName',
        maxChars: 256,
      );
    }
    _validateOptionalId(assigneeId, field: 'assigneeId');
    _validateNonEmptyText(body, field: 'body');
    _validateNonNegativeInt(createdAtEpochMs, field: 'createdAtEpochMs');
    _validateNonNegativeInt(updatedAtEpochMs, field: 'updatedAtEpochMs');
    if (updatedAtEpochMs < createdAtEpochMs) {
      throw ClientReviewException(
        ClientReviewCodes.invalidRange,
        path: 'updatedAtEpochMs',
        message:
            'updatedAtEpochMs ($updatedAtEpochMs) must be >= '
            'createdAtEpochMs ($createdAtEpochMs)',
      );
    }
    _timecode = ReviewTimecodeRange(startMs: startMs, endMs: endMs);
    _validateResourceLimit(
      this.attachmentRefs.length,
      _maxAttachments,
      field: 'attachmentRefs',
    );
    _validateUniqueIds(
      this.attachmentRefs.map((item) => item.id),
      field: 'attachmentRefs',
    );
    _validateResourceLimit(this.replies.length, _maxReplies, field: 'replies');
    _validateUniqueIds(
      this.replies.map((item) => item.replyId),
      field: 'replies',
    );
  }

  factory ReviewComment.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    return ReviewComment(
      commentId: _asString(map['commentId'], field: 'commentId'),
      sessionId: _asString(map['sessionId'], field: 'sessionId'),
      startMs: _asInt(map['startMs'], field: 'startMs'),
      endMs: _asIntOrNull(map['endMs'], field: 'endMs'),
      severity: ReviewSeverity.fromJson(map['severity'], field: 'severity'),
      status: ReviewStatus.fromJson(map['status'], field: 'status'),
      authorId: _asString(map['authorId'], field: 'authorId'),
      authorDisplayName: _asStringOrNull(map['authorDisplayName']),
      assigneeId: _emptyToNull(_asStringOrNull(map['assigneeId'])),
      body: _asString(map['body'], field: 'body'),
      attachmentRefs: [
        for (final item in _asMapList(map['attachmentRefs'], 'attachmentRefs'))
          ReviewAttachmentRef.fromJson(item),
      ],
      replies: [
        for (final item in _asMapList(map['replies'], 'replies'))
          ReviewReply.fromJson(item),
      ],
      createdAtEpochMs: _asInt(
        map['createdAtEpochMs'],
        field: 'createdAtEpochMs',
      ),
      updatedAtEpochMs: _asInt(
        map['updatedAtEpochMs'],
        field: 'updatedAtEpochMs',
      ),
    );
  }

  final String commentId;
  final String sessionId;
  final int startMs;
  final int? endMs;
  final ReviewSeverity severity;
  final ReviewStatus status;
  final String authorId;
  final String? authorDisplayName;
  final String? assigneeId;
  final String body;
  final List<ReviewAttachmentRef> attachmentRefs;
  final List<ReviewReply> replies;
  final int createdAtEpochMs;
  final int updatedAtEpochMs;

  late final ReviewTimecodeRange _timecode;

  /// Timeline placement as a validated [ReviewTimecodeRange].
  ReviewTimecodeRange get timecode => _timecode;

  /// True when this comment is a single instant.
  bool get isPoint => timecode.isPoint;

  /// True when this comment covers a proper interval.
  bool get isRange => timecode.isRange;

  /// Inclusive end; a point reports [startMs].
  int get resolvedEndMs => timecode.resolvedEndMs;

  Map<String, Object?> toJson() => {
    'attachmentRefs': [for (final item in attachmentRefs) item.toJson()],
    if (assigneeId != null) 'assigneeId': assigneeId,
    if (authorDisplayName != null) 'authorDisplayName': authorDisplayName,
    'authorId': authorId,
    'body': body,
    'commentId': commentId,
    'createdAtEpochMs': createdAtEpochMs,
    if (endMs != null) 'endMs': endMs,
    'replies': [for (final item in replies) item.toJson()],
    'sessionId': sessionId,
    'severity': severity.toJson(),
    'startMs': startMs,
    'status': status.toJson(),
    'updatedAtEpochMs': updatedAtEpochMs,
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  ReviewComment copyWith({
    String? commentId,
    String? sessionId,
    int? startMs,
    int? endMs,
    bool clearEndMs = false,
    ReviewSeverity? severity,
    ReviewStatus? status,
    String? authorId,
    String? authorDisplayName,
    bool clearAuthorDisplayName = false,
    String? assigneeId,
    bool clearAssigneeId = false,
    String? body,
    List<ReviewAttachmentRef>? attachmentRefs,
    List<ReviewReply>? replies,
    int? createdAtEpochMs,
    int? updatedAtEpochMs,
  }) => ReviewComment(
    commentId: commentId ?? this.commentId,
    sessionId: sessionId ?? this.sessionId,
    startMs: startMs ?? this.startMs,
    endMs: clearEndMs ? null : (endMs ?? this.endMs),
    severity: severity ?? this.severity,
    status: status ?? this.status,
    authorId: authorId ?? this.authorId,
    authorDisplayName: clearAuthorDisplayName
        ? null
        : (authorDisplayName ?? this.authorDisplayName),
    assigneeId: clearAssigneeId ? null : (assigneeId ?? this.assigneeId),
    body: body ?? this.body,
    attachmentRefs: attachmentRefs ?? this.attachmentRefs,
    replies: replies ?? this.replies,
    createdAtEpochMs: createdAtEpochMs ?? this.createdAtEpochMs,
    updatedAtEpochMs: updatedAtEpochMs ?? this.updatedAtEpochMs,
  );

  @override
  bool operator ==(Object other) =>
      other is ReviewComment && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// One review round grouping a set of client comments.
final class ReviewSession {
  ReviewSession({
    required this.sessionId,
    required this.round,
    required this.projectId,
    required this.timelineId,
    required this.title,
    required this.createdAtEpochMs,
    required this.createdBy,
    this.programDurationMs,
    this.status = ReviewSessionStatus.open,
  }) {
    _validateId(sessionId, field: 'sessionId');
    if (round < 1) {
      throw ClientReviewException(
        ClientReviewCodes.invalidRange,
        path: 'round',
        message: 'round must be >= 1, got $round',
      );
    }
    _validateId(projectId, field: 'projectId');
    _validateId(timelineId, field: 'timelineId');
    _validateNonEmptyText(title, field: 'title', maxChars: 512);
    _validateNonNegativeInt(createdAtEpochMs, field: 'createdAtEpochMs');
    _validateId(createdBy, field: 'createdBy');
    if (programDurationMs != null) {
      _validateNonNegativeInt(programDurationMs!, field: 'programDurationMs');
    }
  }

  factory ReviewSession.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    return ReviewSession(
      sessionId: _asString(map['sessionId'], field: 'sessionId'),
      round: _asInt(map['round'], field: 'round'),
      projectId: _asString(map['projectId'], field: 'projectId'),
      timelineId: _asString(map['timelineId'], field: 'timelineId'),
      title: _asString(map['title'], field: 'title'),
      createdAtEpochMs: _asInt(
        map['createdAtEpochMs'],
        field: 'createdAtEpochMs',
      ),
      createdBy: _asString(map['createdBy'], field: 'createdBy'),
      programDurationMs: _asIntOrNull(
        map['programDurationMs'],
        field: 'programDurationMs',
      ),
      status: map['status'] == null
          ? ReviewSessionStatus.open
          : ReviewSessionStatus.fromJson(map['status'], field: 'status'),
    );
  }

  final String sessionId;
  final int round;
  final String projectId;
  final String timelineId;
  final String title;
  final int createdAtEpochMs;
  final String createdBy;
  final int? programDurationMs;
  final ReviewSessionStatus status;

  Map<String, Object?> toJson() => {
    'createdAtEpochMs': createdAtEpochMs,
    'createdBy': createdBy,
    if (programDurationMs != null) 'programDurationMs': programDurationMs,
    'projectId': projectId,
    'round': round,
    'schemaVersion': clientReviewSessionSchemaVersion,
    'sessionId': sessionId,
    'status': status.toJson(),
    'timelineId': timelineId,
    'title': title,
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  @override
  bool operator ==(Object other) =>
      other is ReviewSession && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// Immutable audit record of a comment status change.
final class ReviewResolutionEvent {
  ReviewResolutionEvent({
    required this.eventId,
    required this.commentId,
    required this.actorId,
    required this.actedAtEpochMs,
    required this.action,
    required this.fromStatus,
    required this.toStatus,
    String? reason,
  }) : reason = _emptyToNull(reason) {
    _validateId(eventId, field: 'eventId');
    _validateId(commentId, field: 'commentId');
    _validateId(actorId, field: 'actorId');
    _validateNonNegativeInt(actedAtEpochMs, field: 'actedAtEpochMs');
    if (this.reason != null) {
      _validateText(this.reason!, field: 'reason');
    }
    if (toStatus != action.targetStatus) {
      throw ClientReviewException(
        ClientReviewCodes.invalidStatus,
        path: 'toStatus',
        message:
            'toStatus ${toStatus.toJson()} does not match action '
            '${action.toJson()} (expected ${action.targetStatus.toJson()})',
      );
    }
  }

  factory ReviewResolutionEvent.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    return ReviewResolutionEvent(
      eventId: _asString(map['eventId'], field: 'eventId'),
      commentId: _asString(map['commentId'], field: 'commentId'),
      actorId: _asString(map['actorId'], field: 'actorId'),
      actedAtEpochMs: _asInt(map['actedAtEpochMs'], field: 'actedAtEpochMs'),
      action: ReviewResolutionAction.fromJson(map['action'], field: 'action'),
      fromStatus: ReviewStatus.fromJson(map['fromStatus'], field: 'fromStatus'),
      toStatus: ReviewStatus.fromJson(map['toStatus'], field: 'toStatus'),
      reason: _asStringOrNull(map['reason']),
    );
  }

  final String eventId;
  final String commentId;
  final String actorId;
  final int actedAtEpochMs;
  final ReviewResolutionAction action;
  final ReviewStatus fromStatus;
  final ReviewStatus toStatus;
  final String? reason;

  Map<String, Object?> toJson() => {
    'actedAtEpochMs': actedAtEpochMs,
    'action': action.toJson(),
    'actorId': actorId,
    'commentId': commentId,
    'eventId': eventId,
    'fromStatus': fromStatus.toJson(),
    if (reason != null) 'reason': reason,
    'toStatus': toStatus.toJson(),
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  @override
  bool operator ==(Object other) =>
      other is ReviewResolutionEvent && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// One cluster of unresolved comments that collide on the timeline.
final class ReviewConflictCluster {
  ReviewConflictCluster({
    required this.clusterId,
    required this.startMs,
    required this.endMs,
    required List<String> commentIds,
    required this.blockerCount,
    required this.description,
  }) : commentIds = List.unmodifiable(commentIds) {
    _validateId(clusterId, field: 'clusterId');
    _validateNonNegativeInt(startMs, field: 'startMs');
    _validateNonNegativeInt(endMs, field: 'endMs');
    if (endMs < startMs) {
      throw ClientReviewException(
        ClientReviewCodes.invalidRange,
        path: 'endMs',
        message: 'endMs ($endMs) must be >= startMs ($startMs)',
      );
    }
    if (this.commentIds.length < 2) {
      throw ClientReviewException(
        ClientReviewCodes.invalidStructure,
        path: 'commentIds',
        message: 'a conflict cluster must list at least two comment ids',
      );
    }
    for (final id in this.commentIds) {
      _validateId(id, field: 'commentIds');
    }
    _validateUniqueIds(this.commentIds, field: 'commentIds');
    _validateNonNegativeInt(blockerCount, field: 'blockerCount');
    if (blockerCount > this.commentIds.length) {
      throw ClientReviewException(
        ClientReviewCodes.invalidRange,
        path: 'blockerCount',
        message:
            'blockerCount ($blockerCount) exceeds comment count '
            '(${this.commentIds.length})',
      );
    }
    _validateNonEmptyText(description, field: 'description');
  }

  factory ReviewConflictCluster.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    return ReviewConflictCluster(
      clusterId: _asString(map['clusterId'], field: 'clusterId'),
      startMs: _asInt(map['startMs'], field: 'startMs'),
      endMs: _asInt(map['endMs'], field: 'endMs'),
      commentIds: _asStringList(map['commentIds'], 'commentIds'),
      blockerCount: _asInt(map['blockerCount'], field: 'blockerCount'),
      description: _asString(map['description'], field: 'description'),
    );
  }

  final String clusterId;
  final int startMs;
  final int endMs;
  final List<String> commentIds;
  final int blockerCount;
  final String description;

  Map<String, Object?> toJson() => {
    'blockerCount': blockerCount,
    'clusterId': clusterId,
    'commentIds': commentIds,
    'description': description,
    'endMs': endMs,
    'startMs': startMs,
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  @override
  bool operator ==(Object other) =>
      other is ReviewConflictCluster && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// Deterministic filter applied by [ReviewCommentStore.query].
final class ReviewCommentQuery {
  const ReviewCommentQuery({
    this.sessionId,
    this.statuses,
    this.severities,
    this.assigneeId,
    this.authorId,
    this.fromMs,
    this.toMs,
    this.keyword,
  });

  final String? sessionId;
  final Set<ReviewStatus>? statuses;
  final Set<ReviewSeverity>? severities;
  final String? assigneeId;
  final String? authorId;
  final int? fromMs;
  final int? toMs;
  final String? keyword;

  /// Empty query that returns every comment in the store, stably sorted.
  static const ReviewCommentQuery all = ReviewCommentQuery();
}

/// Outstanding / resolved counts written into a [ReviewPacket].
final class ReviewPacketStats {
  const ReviewPacketStats({
    required this.openCount,
    required this.inProgressCount,
    required this.blockerOpenCount,
    required this.resolvedCount,
    required this.wontFixCount,
  });

  factory ReviewPacketStats.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    return ReviewPacketStats(
      openCount: _asInt(map['openCount'], field: 'openCount'),
      inProgressCount: _asInt(map['inProgressCount'], field: 'inProgressCount'),
      blockerOpenCount: _asInt(
        map['blockerOpenCount'],
        field: 'blockerOpenCount',
      ),
      resolvedCount: _asInt(map['resolvedCount'], field: 'resolvedCount'),
      wontFixCount: _asInt(map['wontFixCount'], field: 'wontFixCount'),
    );
  }

  factory ReviewPacketStats.fromComments(Iterable<ReviewComment> comments) {
    var openCount = 0;
    var inProgressCount = 0;
    var blockerOpenCount = 0;
    var resolvedCount = 0;
    var wontFixCount = 0;
    for (final comment in comments) {
      switch (comment.status) {
        case ReviewStatus.open:
          openCount++;
        case ReviewStatus.inProgress:
          inProgressCount++;
        case ReviewStatus.resolved:
          resolvedCount++;
        case ReviewStatus.wontFix:
          wontFixCount++;
      }
      if (comment.severity == ReviewSeverity.blocker &&
          comment.status.isUnresolved) {
        blockerOpenCount++;
      }
    }
    return ReviewPacketStats(
      openCount: openCount,
      inProgressCount: inProgressCount,
      blockerOpenCount: blockerOpenCount,
      resolvedCount: resolvedCount,
      wontFixCount: wontFixCount,
    );
  }

  final int openCount;
  final int inProgressCount;
  final int blockerOpenCount;
  final int resolvedCount;
  final int wontFixCount;

  /// Outstanding comments (`open` + `in_progress`).
  int get unresolvedCount => openCount + inProgressCount;

  /// Total comments across every status.
  int get totalCount =>
      openCount + inProgressCount + resolvedCount + wontFixCount;

  Map<String, Object?> toJson() => {
    'blockerOpenCount': blockerOpenCount,
    'inProgressCount': inProgressCount,
    'openCount': openCount,
    'resolvedCount': resolvedCount,
    'wontFixCount': wontFixCount,
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  @override
  bool operator ==(Object other) =>
      other is ReviewPacketStats && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// Canonical review packet ready for export or archival.
final class ReviewPacket {
  ReviewPacket({
    required this.session,
    required List<ReviewComment> comments,
    required List<ReviewResolutionEvent> events,
    required List<ReviewConflictCluster> conflicts,
    required this.stats,
  }) : comments = List.unmodifiable(comments),
       events = List.unmodifiable(events),
       conflicts = List.unmodifiable(conflicts) {
    _validateResourceLimit(
      this.comments.length,
      _maxComments,
      field: 'comments',
    );
    _validateResourceLimit(this.events.length, _maxEvents, field: 'events');
    _validateResourceLimit(
      this.conflicts.length,
      _maxClusters,
      field: 'conflicts',
    );
    _validateUniqueIds(
      this.comments.map((item) => item.commentId),
      field: 'comments',
    );
    _validateUniqueIds(
      this.events.map((item) => item.eventId),
      field: 'events',
    );
    _validateUniqueIds(
      this.conflicts.map((item) => item.clusterId),
      field: 'conflicts',
    );
    for (final comment in this.comments) {
      if (comment.sessionId != session.sessionId) {
        throw ClientReviewException(
          ClientReviewCodes.sessionMismatch,
          path: 'comments/${comment.commentId}',
          message:
              'comment session ${comment.sessionId} does not match '
              'packet session ${session.sessionId}',
        );
      }
    }
  }

  factory ReviewPacket.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    return ReviewPacket(
      session: ReviewSession.fromJson(_requireMap(map['session'], 'session')),
      comments: [
        for (final item in _asMapList(map['comments'], 'comments'))
          ReviewComment.fromJson(item),
      ],
      events: [
        for (final item in _asMapList(map['events'], 'events'))
          ReviewResolutionEvent.fromJson(item),
      ],
      conflicts: [
        for (final item in _asMapList(map['conflicts'], 'conflicts'))
          ReviewConflictCluster.fromJson(item),
      ],
      stats: ReviewPacketStats.fromJson(_requireMap(map['stats'], 'stats')),
    );
  }

  final ReviewSession session;
  final List<ReviewComment> comments;
  final List<ReviewResolutionEvent> events;
  final List<ReviewConflictCluster> conflicts;
  final ReviewPacketStats stats;

  Map<String, Object?> toJson() => {
    'comments': [for (final item in comments) item.toJson()],
    'conflicts': [for (final item in conflicts) item.toJson()],
    'events': [for (final item in events) item.toJson()],
    'schemaVersion': clientReviewPacketSchemaVersion,
    'session': session.toJson(),
    'stats': stats.toJson(),
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  @override
  bool operator ==(Object other) =>
      other is ReviewPacket && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}
