part of 'review.dart';

/// Per-status and per-author rollup of a [ReviewChecklistManager].
final class ReviewChecklistStats {
  ReviewChecklistStats({
    required this.total,
    required this.openCount,
    required this.inProgressCount,
    required this.resolvedCount,
    required this.wontFixCount,
    required this.unresolvedCount,
    required this.closedCount,
    List<ReviewAuthorSummary> authors = const [],
  }) : authors = authors.isEmpty ? const [] : List.unmodifiable(authors);

  final int total;
  final int openCount;
  final int inProgressCount;
  final int resolvedCount;
  final int wontFixCount;

  /// `open + inProgress`.
  final int unresolvedCount;

  /// `resolved + wontFix`.
  final int closedCount;

  /// Author summaries sorted by [ReviewAuthorSummary.authorId].
  final List<ReviewAuthorSummary> authors;

  Map<String, int> get countsByStatus => {
    ReviewCommentStatus.open.toJson(): openCount,
    ReviewCommentStatus.inProgress.toJson(): inProgressCount,
    ReviewCommentStatus.resolved.toJson(): resolvedCount,
    ReviewCommentStatus.wontFix.toJson(): wontFixCount,
  };

  Map<String, Object?> toJson() => {
    'total': total,
    'openCount': openCount,
    'inProgressCount': inProgressCount,
    'resolvedCount': resolvedCount,
    'wontFixCount': wontFixCount,
    'unresolvedCount': unresolvedCount,
    'closedCount': closedCount,
    'countsByStatus': countsByStatus,
    'authors': [for (final author in authors) author.toJson()],
  };

  String get canonicalJson => canonicalize(toJson());
  String toCanonicalJson() => canonicalJson;
  String get canonicalHash => _hash(toJson());

  @override
  bool operator ==(Object other) =>
      other is ReviewChecklistStats && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// Per-author comment / thread counts inside a checklist.
final class ReviewAuthorSummary {
  ReviewAuthorSummary({
    required this.authorId,
    required this.authorName,
    required this.threadCount,
    required this.unresolvedCount,
    required this.commentCount,
  });

  final String authorId;
  final String authorName;
  final int threadCount;
  final int unresolvedCount;
  final int commentCount;

  Map<String, Object?> toJson() => {
    'authorId': authorId,
    'authorName': authorName,
    'threadCount': threadCount,
    'unresolvedCount': unresolvedCount,
    'commentCount': commentCount,
  };

  String get canonicalJson => canonicalize(toJson());
  String toCanonicalJson() => canonicalJson;
  String get canonicalHash => _hash(toJson());

  @override
  bool operator ==(Object other) =>
      other is ReviewAuthorSummary && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

/// Immutable review-checklist store with filter, stats and deterministic exports.
final class ReviewChecklistManager {
  ReviewChecklistManager({
    required this.projectId,
    required this.title,
    this.fps = 24,
    List<ReviewCommentThread> threads = const [],
  }) : threads = List.unmodifiable(_sortedThreads(threads)) {
    _validateId(projectId, field: 'projectId');
    _validateFps(fps);
    _validateUniqueIds(
      this.threads.map((item) => item.threadId),
      scope: 'threads',
    );
    _validateUniqueIds([
      for (final thread in this.threads)
        for (final comment in thread.allComments) comment.commentId,
    ], scope: 'comments');
  }

  final String projectId;
  final String title;

  /// Integer non-drop-frame rate used by SMPTE / EDL / Markdown exports.
  final int fps;

  /// Threads in canonical order: `startMs`, `endMs`, `createdAtMs`, `threadId`.
  final List<ReviewCommentThread> threads;

  int get length => threads.length;

  bool get isEmpty => threads.isEmpty;

  factory ReviewChecklistManager.fromJson(Map<Object?, Object?> json) {
    final map = _asStringKeyed(json);
    return ReviewChecklistManager(
      projectId: _asString(map['projectId'], field: 'projectId'),
      title: _asString(map['title'], defaultValue: '', field: 'title'),
      fps: _asInt(map['fps'], defaultValue: 24, field: 'fps'),
      threads: [
        for (final item in _asMapList(map['threads'], 'threads'))
          ReviewCommentThread.fromJson(item),
      ],
    );
  }

  Map<String, Object?> toJson() => {
    'schemaVersion': reviewCommentsSchemaVersion,
    'projectId': projectId,
    'title': title,
    'fps': fps,
    'threads': [for (final thread in threads) thread.toJson()],
  };

  String get canonicalJson => canonicalize(toJson());
  String toCanonicalJson() => canonicalJson;
  String get canonicalHash => _hash(toJson());

  ReviewCommentThread? threadById(String threadId) {
    for (final thread in threads) {
      if (thread.threadId == threadId) return thread;
    }
    return null;
  }

  ReviewCommentThread requireThread(String threadId) {
    final thread = threadById(threadId);
    if (thread == null) {
      throw ReviewCommentsException(
        ReviewCommentsCodes.notFound,
        path: 'threads/$threadId',
        message: 'thread "$threadId" was not found',
      );
    }
    return thread;
  }

  ReviewChecklistManager addThread(ReviewCommentThread thread) =>
      ReviewChecklistManager(
        projectId: projectId,
        title: title,
        fps: fps,
        threads: [...threads, thread],
      );

  ReviewChecklistManager replaceThread(ReviewCommentThread thread) {
    requireThread(thread.threadId);
    return ReviewChecklistManager(
      projectId: projectId,
      title: title,
      fps: fps,
      threads: [
        for (final item in threads)
          if (item.threadId == thread.threadId) thread else item,
      ],
    );
  }

  ReviewChecklistManager removeThread(String threadId) {
    requireThread(threadId);
    return ReviewChecklistManager(
      projectId: projectId,
      title: title,
      fps: fps,
      threads: [
        for (final item in threads)
          if (item.threadId != threadId) item,
      ],
    );
  }

  ReviewChecklistManager addReply(String threadId, ReviewCommentItem reply) =>
      replaceThread(requireThread(threadId).addReply(reply));

  ReviewChecklistManager transitionThread(
    String threadId,
    ReviewCommentStatus next, {
    required String actorId,
    String? actorName,
    required int atMs,
    String? note,
    String? action,
  }) => replaceThread(
    requireThread(threadId).transitionTo(
      next,
      actorId: actorId,
      actorName: actorName,
      atMs: atMs,
      note: note,
      action: action,
    ),
  );

  ReviewChecklistManager reopenThread(
    String threadId, {
    required String actorId,
    String? actorName,
    required int atMs,
    String? note,
  }) => replaceThread(
    requireThread(threadId)
        .reopen(actorId: actorId, actorName: actorName, atMs: atMs, note: note),
  );

  ReviewChecklistManager copyWith({
    String? projectId,
    String? title,
    int? fps,
    List<ReviewCommentThread>? threads,
  }) => ReviewChecklistManager(
    projectId: projectId ?? this.projectId,
    title: title ?? this.title,
    fps: fps ?? this.fps,
    threads: threads ?? this.threads,
  );

  /// Filter threads by status, author (root or reply) and time-range overlap.
  ///
  /// Results are always returned in canonical order
  /// (`startMs` → `endMs` → `createdAtMs` → `threadId`).
  List<ReviewCommentThread> filter({
    ReviewCommentStatus? status,
    Iterable<ReviewCommentStatus>? statuses,
    String? authorId,
    String? authorName,
    int? rangeStartMs,
    int? rangeEndMs,
  }) {
    final statusSet = <ReviewCommentStatus>{?status, ...?statuses};
    final rangeStart = rangeStartMs;
    final rangeEnd = rangeEndMs;
    if (rangeStart != null) {
      _validateNonNegative(rangeStart, field: 'rangeStartMs');
    }
    if (rangeEnd != null) {
      _validateNonNegative(rangeEnd, field: 'rangeEndMs');
    }
    if (rangeStart != null && rangeEnd != null && rangeEnd < rangeStart) {
      throw ReviewCommentsException(
        ReviewCommentsCodes.invalidRange,
        path: 'rangeEndMs',
        message: 'rangeEndMs ($rangeEnd) must be >= rangeStartMs ($rangeStart)',
      );
    }

    final matches = <ReviewCommentThread>[];
    for (final thread in threads) {
      if (statusSet.isNotEmpty && !statusSet.contains(thread.status)) {
        continue;
      }
      if (authorId != null || authorName != null) {
        final hit = thread.allComments.any((comment) {
          if (authorId != null && comment.authorId != authorId) return false;
          if (authorName != null && comment.authorName != authorName) {
            return false;
          }
          return true;
        });
        if (!hit) continue;
      }
      if (rangeStart != null || rangeEnd != null) {
        final comment = thread.rootComment;
        // A null rangeEnd is treated as unbounded so this stays Dart2JS /
        // Web-safe (no int64-max sentinel that cannot be represented in JS).
        final overlaps = rangeEnd == null
            ? comment.resolvedEndMs >= (rangeStart ?? 0)
            : comment.overlapsRange(rangeStart ?? 0, rangeEnd);
        if (!overlaps) {
          continue;
        }
      }
      matches.add(thread);
    }
    return List.unmodifiable(matches);
  }

  /// Outstanding / resolved counts for [filter] (defaults to every thread).
  ReviewChecklistStats stats({
    ReviewCommentStatus? status,
    Iterable<ReviewCommentStatus>? statuses,
    String? authorId,
    String? authorName,
    int? rangeStartMs,
    int? rangeEndMs,
  }) {
    final items = filter(
      status: status,
      statuses: statuses,
      authorId: authorId,
      authorName: authorName,
      rangeStartMs: rangeStartMs,
      rangeEndMs: rangeEndMs,
    );
    var openCount = 0;
    var inProgressCount = 0;
    var resolvedCount = 0;
    var wontFixCount = 0;
    for (final thread in items) {
      switch (thread.status) {
        case ReviewCommentStatus.open:
          openCount++;
        case ReviewCommentStatus.inProgress:
          inProgressCount++;
        case ReviewCommentStatus.resolved:
          resolvedCount++;
        case ReviewCommentStatus.wontFix:
          wontFixCount++;
      }
    }

    final authorThreads = <String, int>{};
    final authorUnresolved = <String, int>{};
    final authorComments = <String, int>{};
    final authorNames = <String, String>{};
    for (final thread in items) {
      final root = thread.rootComment;
      authorThreads[root.authorId] = (authorThreads[root.authorId] ?? 0) + 1;
      if (thread.isUnresolved) {
        authorUnresolved[root.authorId] =
            (authorUnresolved[root.authorId] ?? 0) + 1;
      }
      authorNames.putIfAbsent(root.authorId, () => root.authorName);
      for (final comment in thread.allComments) {
        authorComments[comment.authorId] =
            (authorComments[comment.authorId] ?? 0) + 1;
        authorNames.putIfAbsent(comment.authorId, () => comment.authorName);
      }
    }
    final authors = [
      for (final id in [...authorNames.keys]..sort())
        ReviewAuthorSummary(
          authorId: id,
          authorName: authorNames[id]!,
          threadCount: authorThreads[id] ?? 0,
          unresolvedCount: authorUnresolved[id] ?? 0,
          commentCount: authorComments[id] ?? 0,
        ),
    ];

    return ReviewChecklistStats(
      total: items.length,
      openCount: openCount,
      inProgressCount: inProgressCount,
      resolvedCount: resolvedCount,
      wontFixCount: wontFixCount,
      unresolvedCount: openCount + inProgressCount,
      closedCount: resolvedCount + wontFixCount,
      authors: authors,
    );
  }

  /// Markdown review checklist with stats header, checkboxes and replies.
  String exportMarkdown({
    ReviewCommentStatus? status,
    Iterable<ReviewCommentStatus>? statuses,
    String? authorId,
    String? authorName,
    int? rangeStartMs,
    int? rangeEndMs,
    int? fps,
  }) {
    final rate = fps ?? this.fps;
    _validateFps(rate);
    final items = filter(
      status: status,
      statuses: statuses,
      authorId: authorId,
      authorName: authorName,
      rangeStartMs: rangeStartMs,
      rangeEndMs: rangeEndMs,
    );
    final summary = stats(
      status: status,
      statuses: statuses,
      authorId: authorId,
      authorName: authorName,
      rangeStartMs: rangeStartMs,
      rangeEndMs: rangeEndMs,
    );
    final buf = StringBuffer()
      ..writeln('# Review Checklist: $title')
      ..writeln()
      ..writeln('- projectId: `$projectId`')
      ..writeln('- fps: $rate')
      ..writeln('- threads: ${summary.total}')
      ..writeln('- unresolved: ${summary.unresolvedCount}')
      ..writeln('- resolved: ${summary.resolvedCount}')
      ..writeln('- open: ${summary.openCount}')
      ..writeln('- inProgress: ${summary.inProgressCount}')
      ..writeln('- wontFix: ${summary.wontFixCount}')
      ..writeln()
      ..writeln('## Threads')
      ..writeln();

    if (items.isEmpty) {
      buf.writeln('_No review comments._');
      return buf.toString();
    }

    for (final thread in items) {
      final root = thread.rootComment;
      final box = thread.isUnresolved ? '[ ]' : '[x]';
      buf.writeln(
        '- $box `${thread.threadId}`  ${_formatSpan(root, rate)}  '
        '**${thread.status.toJson()}**  ${root.authorName} (`${root.authorId}`)',
      );
      final point = root.annotationPoint;
      if (point != null) {
        final extras = <String>[
          if (point.color != null) 'color=${point.color}',
          if (point.label != null) 'label=${point.label}',
        ];
        buf.writeln(
          '  - annotation: (${_formatCoord(point.x)}, ${_formatCoord(point.y)})'
          '${extras.isEmpty ? '' : ' ${extras.join(' ')}'}',
        );
      }
      if (root.tags.isNotEmpty) {
        buf.writeln('  - tags: ${root.tags.join(', ')}');
      }
      _writeIndentedBlock(buf, root.body, indent: '  ');
      for (final reply in thread.replies) {
        buf.writeln(
          '  - reply `${reply.commentId}`  ${reply.authorName} (`${reply.authorId}`)',
        );
        _writeIndentedBlock(buf, reply.body, indent: '    ');
      }
      buf.writeln();
    }
    return buf.toString();
  }

  /// RFC 4180 CSV table, one row per thread.
  String exportCsv({
    ReviewCommentStatus? status,
    Iterable<ReviewCommentStatus>? statuses,
    String? authorId,
    String? authorName,
    int? rangeStartMs,
    int? rangeEndMs,
    int? fps,
  }) {
    final rate = fps ?? this.fps;
    _validateFps(rate);
    final items = filter(
      status: status,
      statuses: statuses,
      authorId: authorId,
      authorName: authorName,
      rangeStartMs: rangeStartMs,
      rangeEndMs: rangeEndMs,
    );
    const headers = [
      'thread_id',
      'status',
      'start_ms',
      'end_ms',
      'timecode_in',
      'timecode_out',
      'author_id',
      'author_name',
      'annotation_x',
      'annotation_y',
      'body',
      'reply_count',
      'created_at_ms',
    ];
    final buf = StringBuffer()..writeln(headers.join(','));
    for (final thread in items) {
      final root = thread.rootComment;
      final point = root.annotationPoint;
      final row = [
        thread.threadId,
        thread.status.toJson(),
        root.startMs,
        root.endMs,
        formatReviewTimecode(root.startMs, rate),
        root.endMs == null ? '' : formatReviewTimecode(root.endMs!, rate),
        root.authorId,
        root.authorName,
        point == null ? '' : _formatCoord(point.x),
        point == null ? '' : _formatCoord(point.y),
        root.body,
        thread.replyCount,
        root.createdAtMs,
      ];
      buf.writeln(row.map(encodeCsvField).join(','));
    }
    return buf.toString();
  }

  /// CMX 3600 style marker EDL (`TITLE:`, `FCM: NON-DROP FRAME`, events).
  String exportEdl({
    ReviewCommentStatus? status,
    Iterable<ReviewCommentStatus>? statuses,
    String? authorId,
    String? authorName,
    int? rangeStartMs,
    int? rangeEndMs,
    int? fps,
  }) {
    final rate = fps ?? this.fps;
    _validateFps(rate);
    final items = filter(
      status: status,
      statuses: statuses,
      authorId: authorId,
      authorName: authorName,
      rangeStartMs: rangeStartMs,
      rangeEndMs: rangeEndMs,
    );
    final buf = StringBuffer()
      ..writeln('TITLE: $title')
      ..writeln('FCM: NON-DROP FRAME')
      ..writeln();

    var event = 1;
    for (final thread in items) {
      final root = thread.rootComment;
      final inFrames = reviewTimeMsToFrames(root.startMs, rate);
      var outFrames = reviewTimeMsToFrames(root.resolvedEndMs, rate);
      if (outFrames <= inFrames) outFrames = inFrames + 1;
      final tcIn = formatReviewTimecodeFromFrames(inFrames, rate);
      final tcOut = formatReviewTimecodeFromFrames(outFrames, rate);
      buf
        ..writeln(
          '${_three(event)}  AX       V     C        '
          '$tcIn $tcOut $tcIn $tcOut',
        )
        ..writeln('* FROM CLIP NAME: ${thread.threadId}')
        ..writeln(
          '* COMMENT: [${thread.status.toJson()}] $tcIn'
          '${root.endMs == null ? '' : '-${formatReviewTimecodeFromFrames(reviewTimeMsToFrames(root.endMs!, rate), rate)}'} '
          '${root.authorName} (${root.authorId}): ${_flattenEdlText(root.body)}',
        )
        ..writeln(
          '* LOC: $tcIn ${thread.status.displayLabel}  ${root.authorName}',
        );
      for (final reply in thread.replies) {
        buf.writeln(
          '* COMMENT: reply ${reply.commentId} ${reply.authorName} '
          '(${reply.authorId}): ${_flattenEdlText(reply.body)}',
        );
      }
      event++;
    }
    return buf.toString();
  }

  @override
  bool operator ==(Object other) =>
      other is ReviewChecklistManager && other.canonicalHash == canonicalHash;

  @override
  int get hashCode => canonicalHash.hashCode;
}

List<ReviewCommentThread> _sortedThreads(Iterable<ReviewCommentThread> items) {
  final list = [...items];
  list.sort(_compareThreads);
  return list;
}

int _compareThreads(ReviewCommentThread a, ReviewCommentThread b) {
  final byStart = a.startMs.compareTo(b.startMs);
  if (byStart != 0) return byStart;
  final byEnd = a.resolvedEndMs.compareTo(b.resolvedEndMs);
  if (byEnd != 0) return byEnd;
  final byCreated = a.rootComment.createdAtMs.compareTo(
    b.rootComment.createdAtMs,
  );
  if (byCreated != 0) return byCreated;
  return a.threadId.compareTo(b.threadId);
}

void _writeIndentedBlock(
  StringBuffer buf,
  String body, {
  required String indent,
}) {
  if (body.isEmpty) return;
  for (final line in body.split('\n')) {
    buf.writeln('$indent$line');
  }
}

String _formatSpan(ReviewCommentItem item, int fps) {
  final start = formatReviewTimecode(item.startMs, fps);
  if (item.endMs == null) return start;
  return '$start-${formatReviewTimecode(item.endMs!, fps)}';
}

String _formatCoord(double value) {
  if (value == value.roundToDouble()) {
    return value.toInt() == value ? value.toStringAsFixed(1) : value.toString();
  }
  return value.toString();
}
