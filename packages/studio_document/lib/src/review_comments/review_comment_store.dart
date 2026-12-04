part of 'review_comments.dart';

/// Immutable, pure-functional store of comments for one [ReviewSession].
///
/// Every mutating method returns a new store and never modifies its inputs.
final class ReviewCommentStore {
  ReviewCommentStore({
    required this.session,
    List<ReviewComment> comments = const [],
    List<ReviewResolutionEvent> events = const [],
  }) : comments = comments.isEmpty ? const [] : _sortedComments(comments),
       events = events.isEmpty ? const [] : _sortedEvents(events) {
    _validateResourceLimit(
      this.comments.length,
      _maxComments,
      field: 'comments',
    );
    _validateResourceLimit(this.events.length, _maxEvents, field: 'events');
    _validateUniqueIds(
      this.comments.map((item) => item.commentId),
      field: 'comments',
    );
    _validateUniqueIds(
      this.events.map((item) => item.eventId),
      field: 'events',
    );
    for (final comment in this.comments) {
      if (comment.sessionId != session.sessionId) {
        throw ClientReviewException(
          ClientReviewCodes.sessionMismatch,
          path: 'comments/${comment.commentId}',
          message:
              'comment session ${comment.sessionId} does not match '
              'store session ${session.sessionId}',
        );
      }
    }
    final commentIds = {for (final comment in this.comments) comment.commentId};
    for (final event in this.events) {
      if (!commentIds.contains(event.commentId)) {
        throw ClientReviewException(
          ClientReviewCodes.notFound,
          path: 'events/${event.eventId}',
          message: 'event references unknown comment "${event.commentId}"',
        );
      }
    }
  }

  factory ReviewCommentStore.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    return ReviewCommentStore(
      session: ReviewSession.fromJson(_requireMap(map['session'], 'session')),
      comments: [
        for (final item in _asMapList(map['comments'], 'comments'))
          ReviewComment.fromJson(item),
      ],
      events: [
        for (final item in _asMapList(map['events'], 'events'))
          ReviewResolutionEvent.fromJson(item),
      ],
    );
  }

  final ReviewSession session;
  final List<ReviewComment> comments;
  final List<ReviewResolutionEvent> events;

  Map<String, Object?> toJson() => {
    'comments': [for (final item in comments) item.toJson()],
    'events': [for (final item in events) item.toJson()],
    'session': session.toJson(),
  };

  String get canonicalJson => canonicalize(toJson());
  String get canonicalHash => _hash(toJson());

  /// Look up a comment by id, or `null` if it is not in this store.
  ReviewComment? findComment(String commentId) {
    for (final comment in comments) {
      if (comment.commentId == commentId) return comment;
    }
    return null;
  }

  /// Look up a comment by id, throwing [ClientReviewCodes.notFound] if missing.
  ReviewComment requireComment(String commentId) {
    final comment = findComment(commentId);
    if (comment == null) {
      throw ClientReviewException(
        ClientReviewCodes.notFound,
        path: 'commentId',
        message: 'unknown comment "$commentId"',
      );
    }
    return comment;
  }

  /// Append [comment] (must belong to this session) and return a new store.
  ReviewCommentStore addComment(ReviewComment comment) {
    if (comment.sessionId != session.sessionId) {
      throw ClientReviewException(
        ClientReviewCodes.sessionMismatch,
        path: 'commentId',
        message:
            'comment session ${comment.sessionId} does not match '
            'store session ${session.sessionId}',
      );
    }
    if (findComment(comment.commentId) != null) {
      throw ClientReviewException(
        ClientReviewCodes.duplicateId,
        path: 'commentId',
        message: 'duplicate comment "${comment.commentId}"',
      );
    }
    return ReviewCommentStore(
      session: session,
      comments: [...comments, comment],
      events: events,
    );
  }

  /// Append [reply] to [commentId] and return a new store.
  ReviewCommentStore addReply({
    required String commentId,
    required ReviewReply reply,
    int? updatedAtEpochMs,
  }) {
    final current = requireComment(commentId);
    final existingIds = {for (final item in current.replies) item.replyId};
    if (existingIds.contains(reply.replyId)) {
      throw ClientReviewException(
        ClientReviewCodes.duplicateId,
        path: 'replies',
        message: 'duplicate reply "${reply.replyId}"',
      );
    }
    final updatedAt =
        updatedAtEpochMs ??
        (reply.createdAtEpochMs >= current.updatedAtEpochMs
            ? reply.createdAtEpochMs
            : current.updatedAtEpochMs);
    final updated = current.copyWith(
      replies: [...current.replies, reply],
      updatedAtEpochMs: updatedAt,
    );
    return _replaceComment(updated);
  }

  /// Update (or clear) the assignee on [commentId] and return a new store.
  ReviewCommentStore assign({
    required String commentId,
    String? assigneeId,
    required int updatedAtEpochMs,
  }) {
    final current = requireComment(commentId);
    _validateOptionalId(assigneeId, field: 'assigneeId');
    _validateNonNegativeInt(updatedAtEpochMs, field: 'updatedAtEpochMs');
    final updated = current.copyWith(
      assigneeId: assigneeId,
      clearAssigneeId: assigneeId == null || assigneeId.isEmpty,
      updatedAtEpochMs: updatedAtEpochMs,
    );
    return _replaceComment(updated);
  }

  /// Mark [commentId] as `in_progress`.
  ReviewCommentStore startProgress({
    required String commentId,
    required String actorId,
    required int actedAtEpochMs,
    String? reason,
    String? eventId,
  }) => _applyResolution(
    commentId: commentId,
    actorId: actorId,
    actedAtEpochMs: actedAtEpochMs,
    action: ReviewResolutionAction.startProgress,
    reason: reason,
    eventId: eventId,
  );

  /// Mark [commentId] as `resolved`.
  ReviewCommentStore resolve({
    required String commentId,
    required String actorId,
    required int actedAtEpochMs,
    String? reason,
    String? eventId,
  }) => _applyResolution(
    commentId: commentId,
    actorId: actorId,
    actedAtEpochMs: actedAtEpochMs,
    action: ReviewResolutionAction.resolve,
    reason: reason,
    eventId: eventId,
  );

  /// Reopen a closed [commentId] back to `open`.
  ReviewCommentStore reopen({
    required String commentId,
    required String actorId,
    required int actedAtEpochMs,
    String? reason,
    String? eventId,
  }) => _applyResolution(
    commentId: commentId,
    actorId: actorId,
    actedAtEpochMs: actedAtEpochMs,
    action: ReviewResolutionAction.reopen,
    reason: reason,
    eventId: eventId,
  );

  /// Mark [commentId] as `wontfix`.
  ReviewCommentStore wontFix({
    required String commentId,
    required String actorId,
    required int actedAtEpochMs,
    String? reason,
    String? eventId,
  }) => _applyResolution(
    commentId: commentId,
    actorId: actorId,
    actedAtEpochMs: actedAtEpochMs,
    action: ReviewResolutionAction.wontFix,
    reason: reason,
    eventId: eventId,
  );

  /// Deterministic filter; results are sorted by `startMs`, `endMs`,
  /// `commentId`.
  List<ReviewComment> query([
    ReviewCommentQuery query = ReviewCommentQuery.all,
  ]) {
    if (query.fromMs != null) {
      _validateNonNegativeInt(query.fromMs!, field: 'fromMs');
    }
    if (query.toMs != null) {
      _validateNonNegativeInt(query.toMs!, field: 'toMs');
    }
    if (query.fromMs != null &&
        query.toMs != null &&
        query.toMs! < query.fromMs!) {
      throw ClientReviewException(
        ClientReviewCodes.invalidRange,
        path: 'toMs',
        message: 'toMs (${query.toMs}) must be >= fromMs (${query.fromMs})',
      );
    }
    final matches = <ReviewComment>[];
    for (final comment in comments) {
      if (query.sessionId != null && comment.sessionId != query.sessionId) {
        continue;
      }
      if (query.statuses != null &&
          query.statuses!.isNotEmpty &&
          !query.statuses!.contains(comment.status)) {
        continue;
      }
      if (query.severities != null &&
          query.severities!.isNotEmpty &&
          !query.severities!.contains(comment.severity)) {
        continue;
      }
      if (query.assigneeId != null && comment.assigneeId != query.assigneeId) {
        continue;
      }
      if (query.authorId != null && comment.authorId != query.authorId) {
        continue;
      }
      if (!_intersectsRange(comment, query.fromMs, query.toMs)) continue;
      if (!_keywordMatches(comment, query.keyword)) continue;
      matches.add(comment);
    }
    // comments is already sorted; a filter preserves that order.
    return List.unmodifiable(matches);
  }

  /// Cluster unresolved (`open` / `in_progress`) comments that are dense on
  /// the timeline. Isolated comments are not reported; every conflicting
  /// comment appears in exactly one cluster.
  List<ReviewConflictCluster> detectConflicts({
    int clusterWindowMs = clientReviewDefaultClusterWindowMs,
  }) {
    _validateNonNegativeInt(clusterWindowMs, field: 'clusterWindowMs');
    final unresolved = [
      for (final comment in comments)
        if (comment.status.isUnresolved) comment,
    ];
    final n = unresolved.length;
    if (n < 2) return const [];

    final parent = List<int>.generate(n, (index) => index);
    int find(int index) {
      var current = index;
      while (parent[current] != current) {
        parent[current] = parent[parent[current]];
        current = parent[current];
      }
      return current;
    }

    void union(int a, int b) {
      final rootA = find(a);
      final rootB = find(b);
      if (rootA == rootB) return;
      if (rootA < rootB) {
        parent[rootB] = rootA;
      } else {
        parent[rootA] = rootB;
      }
    }

    for (var i = 0; i < n; i++) {
      final left = unresolved[i];
      final pruneAfter = _saturatingAdd(left.resolvedEndMs, clusterWindowMs);
      for (var j = i + 1; j < n; j++) {
        final right = unresolved[j];
        if (right.startMs > pruneAfter) break;
        if (commentsConflict(left, right, clusterWindowMs: clusterWindowMs)) {
          union(i, j);
        }
      }
    }

    final groups = <int, List<ReviewComment>>{};
    for (var i = 0; i < n; i++) {
      (groups[find(i)] ??= []).add(unresolved[i]);
    }

    final clusters = <ReviewConflictCluster>[];
    for (final group in groups.values) {
      if (group.length < 2) continue;
      group.sort(_compareComments);
      final ids = [for (final comment in group) comment.commentId];
      var startMs = group.first.startMs;
      var endMs = group.first.resolvedEndMs;
      var blockerCount = 0;
      for (final comment in group) {
        if (comment.startMs < startMs) startMs = comment.startMs;
        if (comment.resolvedEndMs > endMs) endMs = comment.resolvedEndMs;
        if (comment.severity == ReviewSeverity.blocker) blockerCount++;
      }
      final clusterId = _clusterIdFor(ids);
      final startLabel = formatClientReviewTimecode(
        startMs,
        useHours:
            startMs >= clientReviewHourDurationMs ||
            endMs >= clientReviewHourDurationMs,
      );
      final endLabel = formatClientReviewTimecode(
        endMs,
        useHours:
            startMs >= clientReviewHourDurationMs ||
            endMs >= clientReviewHourDurationMs,
      );
      clusters.add(
        ReviewConflictCluster(
          clusterId: clusterId,
          startMs: startMs,
          endMs: endMs,
          commentIds: ids,
          blockerCount: blockerCount,
          description:
              '${group.length} unresolved comments clustered between '
              '$startLabel and $endLabel ($blockerCount blockers)',
        ),
      );
    }
    clusters.sort(_compareClusters);
    _validateResourceLimit(clusters.length, _maxClusters, field: 'conflicts');
    return List.unmodifiable(clusters);
  }

  ReviewCommentStore _replaceComment(ReviewComment updated) {
    final next = [
      for (final comment in comments)
        if (comment.commentId == updated.commentId) updated else comment,
    ];
    return ReviewCommentStore(session: session, comments: next, events: events);
  }

  ReviewCommentStore _applyResolution({
    required String commentId,
    required String actorId,
    required int actedAtEpochMs,
    required ReviewResolutionAction action,
    String? reason,
    String? eventId,
  }) {
    final current = requireComment(commentId);
    _validateId(actorId, field: 'actorId');
    _validateNonNegativeInt(actedAtEpochMs, field: 'actedAtEpochMs');
    if (!action.isLegalFrom(current.status)) {
      throw ClientReviewException(
        ClientReviewCodes.illegalTransition,
        path: 'commentId',
        message:
            'cannot ${action.toJson()} comment "$commentId" from status '
            '${current.status.toJson()}',
      );
    }
    final resolvedEventId = (eventId == null || eventId.isEmpty)
        ? _defaultEventId(commentId, actedAtEpochMs, action)
        : eventId;
    _validateId(resolvedEventId, field: 'eventId');
    for (final event in events) {
      if (event.eventId == resolvedEventId) {
        throw ClientReviewException(
          ClientReviewCodes.duplicateId,
          path: 'eventId',
          message: 'duplicate event "$resolvedEventId"',
        );
      }
    }
    final event = ReviewResolutionEvent(
      eventId: resolvedEventId,
      commentId: commentId,
      actorId: actorId,
      actedAtEpochMs: actedAtEpochMs,
      action: action,
      fromStatus: current.status,
      toStatus: action.targetStatus,
      reason: reason,
    );
    final updatedAt = actedAtEpochMs >= current.updatedAtEpochMs
        ? actedAtEpochMs
        : current.updatedAtEpochMs;
    final updated = current.copyWith(
      status: action.targetStatus,
      updatedAtEpochMs: updatedAt,
    );
    final nextComments = [
      for (final comment in comments)
        if (comment.commentId == updated.commentId) updated else comment,
    ];
    return ReviewCommentStore(
      session: session,
      comments: nextComments,
      events: [...events, event],
    );
  }

  String _defaultEventId(
    String commentId,
    int actedAtEpochMs,
    ReviewResolutionAction action,
  ) {
    final raw = 'evt-$commentId-$actedAtEpochMs-${action.toJson()}';
    if (raw.length <= 128 && _idPattern.hasMatch(raw)) return raw;
    final digest = _hash({
      'actedAtEpochMs': actedAtEpochMs,
      'action': action.toJson(),
      'commentId': commentId,
    });
    return 'evt-${digest.substring(7, 23)}';
  }

  String _clusterIdFor(List<String> commentIds) {
    final digest = _hash(commentIds);
    // Drop the `sha256:` prefix and keep 16 hex chars; prefix with `c` so the
    // value always matches the shared id pattern.
    return 'c${digest.substring(7, 23)}';
  }

  @override
  bool operator ==(Object other) =>
      other is ReviewCommentStore && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}
