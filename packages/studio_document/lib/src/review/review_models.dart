part of 'review.dart';

/// Lifecycle of a review-comment thread.
enum ReviewCommentStatus {
  open,
  inProgress,
  resolved,
  wontFix;

  /// `open` and `inProgress` are still outstanding.
  bool get isUnresolved =>
      this == ReviewCommentStatus.open ||
      this == ReviewCommentStatus.inProgress;

  /// `resolved` and `wontFix` are closed.
  bool get isClosed => !isUnresolved;

  /// Wire name written into JSON and exports (`open`, `inProgress`, ...).
  String toJson() => name;

  /// Upper-snake label used in EDL / Markdown status tags.
  String get displayLabel => switch (this) {
    ReviewCommentStatus.open => 'OPEN',
    ReviewCommentStatus.inProgress => 'IN_PROGRESS',
    ReviewCommentStatus.resolved => 'RESOLVED',
    ReviewCommentStatus.wontFix => 'WONT_FIX',
  };

  /// Parse a wire name (camelCase or common aliases).
  static ReviewCommentStatus fromJson(
    Object? value, {
    String field = 'status',
  }) {
    final raw = _asString(value, field: field).trim();
    final normalized = raw.replaceAll(RegExp(r'[- ]'), '_').toLowerCase();
    return switch (normalized) {
      'open' => ReviewCommentStatus.open,
      'inprogress' || 'in_progress' => ReviewCommentStatus.inProgress,
      'resolved' => ReviewCommentStatus.resolved,
      'wontfix' || 'wont_fix' || "won't_fix" => ReviewCommentStatus.wontFix,
      _ => throw ReviewCommentsException(
        ReviewCommentsCodes.invalidStatus,
        path: field,
        message: 'unknown status "$raw"',
      ),
    };
  }

  /// Whether a transition from [from] to [to] is legal.
  ///
  /// Allowed edges: `open` ↔ `inProgress` → `resolved` / `wontFix`,
  /// plus reopen of a closed thread back to `open`.
  static bool isLegalTransition(
    ReviewCommentStatus from,
    ReviewCommentStatus to,
  ) {
    if (from == to) return false;
    if (from.isUnresolved) {
      return to == ReviewCommentStatus.open ||
          to == ReviewCommentStatus.inProgress ||
          to == ReviewCommentStatus.resolved ||
          to == ReviewCommentStatus.wontFix;
    }
    return to == ReviewCommentStatus.open;
  }
}

/// A picture annotation coordinate in normalized composition space.
///
/// Both [x] and [y] must be finite and in the closed unit interval `[0, 1]`.
final class NormalizedAnnotationPoint {
  NormalizedAnnotationPoint({
    required this.x,
    required this.y,
    String? color,
    String? label,
  }) : color = _emptyToNull(color),
       label = _emptyToNull(label) {
    _validateCoordinate(x, 'x');
    _validateCoordinate(y, 'y');
  }

  final double x;
  final double y;
  final String? color;
  final String? label;

  factory NormalizedAnnotationPoint.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    return NormalizedAnnotationPoint(
      x: _asDouble(map['x'], field: 'annotationPoint.x'),
      y: _asDouble(map['y'], field: 'annotationPoint.y'),
      color: _asStringOrNull(map['color']),
      label: _asStringOrNull(map['label']),
    );
  }

  Map<String, Object?> toJson() => {
    'x': x,
    'y': y,
    if (color != null) 'color': color,
    if (label != null) 'label': label,
  };

  String get canonicalJson => canonicalize(toJson());
  String toCanonicalJson() => canonicalJson;
  String get canonicalHash => _hash(toJson());

  static void _validateCoordinate(double value, String field) {
    if (value.isNaN || value.isInfinite || value < 0.0 || value > 1.0) {
      throw ReviewCommentsException(
        ReviewCommentsCodes.invalidCoordinate,
        path: 'annotationPoint.$field',
        message: '$field must be a finite value in [0.0, 1.0], got $value',
      );
    }
  }

  @override
  bool operator ==(Object other) =>
      other is NormalizedAnnotationPoint &&
      other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;

  @override
  String toString() =>
      'NormalizedAnnotationPoint($x, $y'
      '${color == null ? '' : ', color=$color'}'
      '${label == null ? '' : ', label=$label'})';
}

/// One immutable review note, anchored to a timeline point or range.
final class ReviewCommentItem {
  ReviewCommentItem({
    required this.commentId,
    required this.authorId,
    required this.authorName,
    required this.body,
    required this.createdAtMs,
    required this.startMs,
    this.updatedAtMs,
    this.endMs,
    this.annotationPoint,
    List<String> tags = const [],
    Map<String, Object?> metadata = const {},
  }) : tags = tags.isEmpty ? const [] : List.unmodifiable(tags),
       metadata = _freezeJsonMap(metadata) {
    _validateId(commentId, field: 'commentId');
    _validateId(authorId, field: 'authorId');
    if (authorName.trim().isEmpty) {
      throw const ReviewCommentsException(
        ReviewCommentsCodes.invalidStructure,
        path: 'authorName',
        message: 'authorName must not be empty',
      );
    }
    _validateNonNegative(createdAtMs, field: 'createdAtMs');
    _validateNonNegative(startMs, field: 'startMs');
    final updated = updatedAtMs;
    if (updated != null) {
      _validateNonNegative(updated, field: 'updatedAtMs');
    }
    final end = endMs;
    if (end != null) {
      _validateNonNegative(end, field: 'endMs');
      if (end < startMs) {
        throw ReviewCommentsException(
          ReviewCommentsCodes.invalidRange,
          path: 'endMs',
          message: 'endMs ($end) must be >= startMs ($startMs)',
        );
      }
    }
  }

  final String commentId;
  final String authorId;
  final String authorName;
  final String body;
  final int createdAtMs;
  final int? updatedAtMs;
  final int startMs;
  final int? endMs;
  final NormalizedAnnotationPoint? annotationPoint;
  final List<String> tags;
  final Map<String, Object?> metadata;

  /// True when this comment is a closed interval rather than a single point.
  bool get isRange => endMs != null;

  /// Exclusive of nothing: a point comment reports [startMs] as its end.
  int get resolvedEndMs => endMs ?? startMs;

  factory ReviewCommentItem.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    final pointRaw = map['annotationPoint'];
    return ReviewCommentItem(
      commentId: _asString(map['commentId'], field: 'commentId'),
      authorId: _asString(map['authorId'], field: 'authorId'),
      authorName: _asString(map['authorName'], field: 'authorName'),
      body: _asString(map['body'], defaultValue: '', field: 'body'),
      createdAtMs: _asInt(map['createdAtMs'], field: 'createdAtMs'),
      updatedAtMs: _asIntOrNull(map['updatedAtMs'], field: 'updatedAtMs'),
      startMs: _asInt(map['startMs'], field: 'startMs'),
      endMs: _asIntOrNull(map['endMs'], field: 'endMs'),
      annotationPoint: pointRaw == null
          ? null
          : NormalizedAnnotationPoint.fromJson(
              _requireMap(pointRaw, 'annotationPoint'),
            ),
      tags: _asStringList(map['tags'], 'tags'),
      metadata: _asMetadata(map['metadata'], 'metadata'),
    );
  }

  Map<String, Object?> toJson() => {
    'commentId': commentId,
    'authorId': authorId,
    'authorName': authorName,
    'body': body,
    'createdAtMs': createdAtMs,
    if (updatedAtMs != null) 'updatedAtMs': updatedAtMs,
    'startMs': startMs,
    if (endMs != null) 'endMs': endMs,
    if (annotationPoint != null) 'annotationPoint': annotationPoint!.toJson(),
    if (tags.isNotEmpty) 'tags': tags,
    if (metadata.isNotEmpty) 'metadata': metadata,
  };

  String get canonicalJson => canonicalize(toJson());
  String toCanonicalJson() => canonicalJson;
  String get canonicalHash => _hash(toJson());

  ReviewCommentItem copyWith({
    String? commentId,
    String? authorId,
    String? authorName,
    String? body,
    int? createdAtMs,
    int? updatedAtMs,
    bool clearUpdatedAtMs = false,
    int? startMs,
    int? endMs,
    bool clearEndMs = false,
    NormalizedAnnotationPoint? annotationPoint,
    bool clearAnnotationPoint = false,
    List<String>? tags,
    Map<String, Object?>? metadata,
  }) => ReviewCommentItem(
    commentId: commentId ?? this.commentId,
    authorId: authorId ?? this.authorId,
    authorName: authorName ?? this.authorName,
    body: body ?? this.body,
    createdAtMs: createdAtMs ?? this.createdAtMs,
    updatedAtMs: clearUpdatedAtMs ? null : (updatedAtMs ?? this.updatedAtMs),
    startMs: startMs ?? this.startMs,
    endMs: clearEndMs ? null : (endMs ?? this.endMs),
    annotationPoint: clearAnnotationPoint
        ? null
        : (annotationPoint ?? this.annotationPoint),
    tags: tags ?? this.tags,
    metadata: metadata ?? this.metadata,
  );

  /// Inclusive overlap of this comment's span with `[rangeStartMs, rangeEndMs]`.
  bool overlapsRange(int rangeStartMs, int rangeEndMs) =>
      startMs <= rangeEndMs && rangeStartMs <= resolvedEndMs;

  @override
  bool operator ==(Object other) =>
      other is ReviewCommentItem && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// One recorded status change on a [ReviewCommentThread].
final class ReviewStatusTransition {
  ReviewStatusTransition({
    required this.from,
    required this.to,
    required this.actorId,
    required this.atMs,
    String? actorName,
    String? note,
    String? action,
  }) : actorName = _emptyToNull(actorName),
       note = _emptyToNull(note),
       action = _emptyToNull(action) {
    _validateId(actorId, field: 'statusHistory.actorId');
    _validateNonNegative(atMs, field: 'statusHistory.atMs');
  }

  final ReviewCommentStatus from;
  final ReviewCommentStatus to;
  final String actorId;
  final String? actorName;
  final int atMs;
  final String? note;
  final String? action;

  factory ReviewStatusTransition.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    return ReviewStatusTransition(
      from: ReviewCommentStatus.fromJson(
        map['from'],
        field: 'statusHistory.from',
      ),
      to: ReviewCommentStatus.fromJson(map['to'], field: 'statusHistory.to'),
      actorId: _asString(map['actorId'], field: 'statusHistory.actorId'),
      actorName: _asStringOrNull(map['actorName']),
      atMs: _asInt(map['atMs'], field: 'statusHistory.atMs'),
      note: _asStringOrNull(map['note']),
      action: _asStringOrNull(map['action']),
    );
  }

  Map<String, Object?> toJson() => {
    'from': from.toJson(),
    'to': to.toJson(),
    'actorId': actorId,
    if (actorName != null) 'actorName': actorName,
    'atMs': atMs,
    if (note != null) 'note': note,
    if (action != null) 'action': action,
  };

  String get canonicalJson => canonicalize(toJson());
  String toCanonicalJson() => canonicalJson;
  String get canonicalHash => _hash(toJson());

  @override
  bool operator ==(Object other) =>
      other is ReviewStatusTransition && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// Immutable threaded review comment with ordered replies and status history.
final class ReviewCommentThread {
  ReviewCommentThread({
    required this.threadId,
    required this.rootComment,
    List<ReviewCommentItem> replies = const [],
    this.status = ReviewCommentStatus.open,
    List<ReviewStatusTransition> statusHistory = const [],
  }) : replies = replies.isEmpty ? const [] : List.unmodifiable(replies),
       statusHistory = statusHistory.isEmpty
           ? const []
           : List.unmodifiable(statusHistory) {
    _validateId(threadId, field: 'threadId');
    _validateUniqueIds([
      rootComment.commentId,
      ...this.replies.map((item) => item.commentId),
    ], scope: 'thread/$threadId');
  }

  final String threadId;
  final ReviewCommentItem rootComment;
  final List<ReviewCommentItem> replies;
  final ReviewCommentStatus status;
  final List<ReviewStatusTransition> statusHistory;

  bool get isUnresolved => status.isUnresolved;

  int get replyCount => replies.length;

  /// Root plus replies, in thread order.
  List<ReviewCommentItem> get allComments =>
      List.unmodifiable([rootComment, ...replies]);

  int get startMs => rootComment.startMs;

  int get resolvedEndMs => rootComment.resolvedEndMs;

  factory ReviewCommentThread.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    return ReviewCommentThread(
      threadId: _asString(map['threadId'], field: 'threadId'),
      rootComment: ReviewCommentItem.fromJson(
        _requireMap(map['rootComment'], 'rootComment'),
      ),
      replies: [
        for (final item in _asMapList(map['replies'], 'replies'))
          ReviewCommentItem.fromJson(item),
      ],
      status: ReviewCommentStatus.fromJson(
        map['status'] ?? ReviewCommentStatus.open.toJson(),
        field: 'status',
      ),
      statusHistory: [
        for (final item in _asMapList(map['statusHistory'], 'statusHistory'))
          ReviewStatusTransition.fromJson(item),
      ],
    );
  }

  Map<String, Object?> toJson() => {
    'threadId': threadId,
    'rootComment': rootComment.toJson(),
    'replies': [for (final item in replies) item.toJson()],
    'status': status.toJson(),
    if (statusHistory.isNotEmpty)
      'statusHistory': [for (final item in statusHistory) item.toJson()],
  };

  String get canonicalJson => canonicalize(toJson());
  String toCanonicalJson() => canonicalJson;
  String get canonicalHash => _hash(toJson());

  /// Append an immutable reply. The thread status is unchanged.
  ReviewCommentThread addReply(ReviewCommentItem reply) => ReviewCommentThread(
    threadId: threadId,
    rootComment: rootComment,
    replies: [...replies, reply],
    status: status,
    statusHistory: statusHistory,
  );

  /// Whether [next] is a legal status from the current [status].
  bool canTransitionTo(ReviewCommentStatus next) =>
      ReviewCommentStatus.isLegalTransition(status, next);

  /// Return a copy with [next] status and an appended history record.
  ReviewCommentThread transitionTo(
    ReviewCommentStatus next, {
    required String actorId,
    String? actorName,
    required int atMs,
    String? note,
    String? action,
  }) {
    if (!canTransitionTo(next)) {
      throw ReviewCommentsException(
        ReviewCommentsCodes.illegalTransition,
        path: 'status',
        message:
            'cannot transition from ${status.toJson()} to ${next.toJson()}',
      );
    }
    final resolvedAction =
        action ??
        (status.isClosed && next == ReviewCommentStatus.open
            ? 'reopen'
            : 'transition');
    return ReviewCommentThread(
      threadId: threadId,
      rootComment: rootComment,
      replies: replies,
      status: next,
      statusHistory: [
        ...statusHistory,
        ReviewStatusTransition(
          from: status,
          to: next,
          actorId: actorId,
          actorName: actorName,
          atMs: atMs,
          note: note,
          action: resolvedAction,
        ),
      ],
    );
  }

  /// Reopen a closed thread back to [ReviewCommentStatus.open].
  ReviewCommentThread reopen({
    required String actorId,
    String? actorName,
    required int atMs,
    String? note,
  }) => transitionTo(
    ReviewCommentStatus.open,
    actorId: actorId,
    actorName: actorName,
    atMs: atMs,
    note: note,
    action: 'reopen',
  );

  ReviewCommentThread copyWith({
    String? threadId,
    ReviewCommentItem? rootComment,
    List<ReviewCommentItem>? replies,
    ReviewCommentStatus? status,
    List<ReviewStatusTransition>? statusHistory,
  }) => ReviewCommentThread(
    threadId: threadId ?? this.threadId,
    rootComment: rootComment ?? this.rootComment,
    replies: replies ?? this.replies,
    status: status ?? this.status,
    statusHistory: statusHistory ?? this.statusHistory,
  );

  @override
  bool operator ==(Object other) =>
      other is ReviewCommentThread && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}
