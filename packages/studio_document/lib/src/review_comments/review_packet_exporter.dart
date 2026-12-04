part of 'review_comments.dart';

/// Builds a canonical [ReviewPacket] and a byte-deterministic Markdown
/// resolution report from a [ReviewCommentStore].
final class ReviewPacketExporter {
  const ReviewPacketExporter({
    this.clusterWindowMs = clientReviewDefaultClusterWindowMs,
  });

  /// Clustering window forwarded to [ReviewCommentStore.detectConflicts].
  final int clusterWindowMs;

  /// Assemble a canonical review packet for [store].
  ///
  /// Comments are ordered by timecode, events by action time, and conflict
  /// clusters by range. The same store always yields the same
  /// [ReviewPacket.canonicalHash].
  ReviewPacket exportPacket(ReviewCommentStore store) {
    _validateNonNegativeInt(clusterWindowMs, field: 'clusterWindowMs');
    final comments = store.query(const ReviewCommentQuery());
    final events = _sortedEvents(store.events);
    final conflicts = store.detectConflicts(clusterWindowMs: clusterWindowMs);
    final stats = ReviewPacketStats.fromComments(comments);
    return ReviewPacket(
      session: store.session,
      comments: comments,
      events: events,
      conflicts: conflicts,
      stats: stats,
    );
  }

  /// Byte-deterministic Markdown resolution checklist for [store].
  ///
  /// The document uses LF newlines, a single trailing newline, and a unified
  /// timecode spelling (`HH:MM:SS.mmm` when any time is at least one hour,
  /// otherwise `MM:SS.mmm`). The same input always yields identical bytes.
  String exportMarkdown(ReviewCommentStore store) {
    return exportMarkdownFromPacket(exportPacket(store));
  }

  /// Render [packet] as a byte-deterministic Markdown resolution checklist.
  String exportMarkdownFromPacket(ReviewPacket packet) {
    final useHours = clientReviewUsesHourTimecode(
      programDurationMs: packet.session.programDurationMs,
      comments: packet.comments,
    );
    final buf = StringBuffer();
    final session = packet.session;
    final stats = packet.stats;

    buf.writeln('# ${_escapeHeading(session.title)}');
    buf.writeln();
    buf.writeln('- Session ID: `${session.sessionId}`');
    buf.writeln('- Project ID: `${session.projectId}`');
    buf.writeln('- Timeline ID: `${session.timelineId}`');
    buf.writeln('- Round: ${session.round}');
    buf.writeln('- Session status: ${session.status.toJson()}');
    buf.writeln('- Created by: `${session.createdBy}`');
    if (session.programDurationMs != null) {
      buf.writeln(
        '- Program duration: ${formatClientReviewTimecode(session.programDurationMs!, useHours: useHours)}',
      );
    }
    buf.writeln();
    buf.writeln('## Summary');
    buf.writeln();
    buf.writeln('- Open: ${stats.openCount}');
    buf.writeln('- In progress: ${stats.inProgressCount}');
    buf.writeln('- Open blockers: ${stats.blockerOpenCount}');
    buf.writeln('- Resolved: ${stats.resolvedCount}');
    buf.writeln('- Won\'t fix: ${stats.wontFixCount}');
    buf.writeln('- Unresolved total: ${stats.unresolvedCount}');
    buf.writeln();
    buf.writeln('## Conflicts');
    buf.writeln();
    if (packet.conflicts.isEmpty) {
      buf.writeln('No unresolved conflicts.');
    } else {
      for (var i = 0; i < packet.conflicts.length; i++) {
        final cluster = packet.conflicts[i];
        final start = formatClientReviewTimecode(
          cluster.startMs,
          useHours: useHours,
        );
        final end = formatClientReviewTimecode(
          cluster.endMs,
          useHours: useHours,
        );
        buf.writeln(
          '### Cluster ${i + 1}: $start-$end '
          '(${cluster.commentIds.length} comments, '
          '${cluster.blockerCount} blockers)',
        );
        buf.writeln();
        buf.writeln(cluster.description);
        buf.writeln();
        for (final id in cluster.commentIds) {
          buf.writeln('- `$id`');
        }
        buf.writeln();
      }
    }
    buf.writeln('## Comments');
    buf.writeln();
    if (packet.comments.isEmpty) {
      buf.writeln('No comments.');
    } else {
      final eventsByComment = <String, List<ReviewResolutionEvent>>{};
      for (final event in packet.events) {
        (eventsByComment[event.commentId] ??= []).add(event);
      }
      for (var i = 0; i < packet.comments.length; i++) {
        final comment = packet.comments[i];
        buf.writeln(
          '### ${i + 1}. ${_formatCommentTimecode(comment, useHours)} · '
          '${comment.severity.displayLabel} · '
          '${comment.status.displayLabel} · `${comment.commentId}`',
        );
        buf.writeln();
        final author = comment.authorDisplayName ?? comment.authorId;
        buf.writeln('- Author: $author (`${comment.authorId}`)');
        buf.writeln(
          '- Assignee: ${comment.assigneeId == null ? 'none' : '`${comment.assigneeId}`'}',
        );
        buf.writeln('- Body:');
        buf.writeln();
        _writeIndented(buf, comment.body);
        buf.writeln();
        if (comment.attachmentRefs.isNotEmpty) {
          buf.writeln('#### Attachments');
          buf.writeln();
          for (final attachment in comment.attachmentRefs) {
            final locator = attachment.uri ?? attachment.logicalPath ?? '';
            buf.writeln('- `${attachment.id}` (${attachment.kind}): $locator');
          }
          buf.writeln();
        }
        buf.writeln('#### Replies');
        buf.writeln();
        if (comment.replies.isEmpty) {
          buf.writeln('No replies.');
          buf.writeln();
        } else {
          for (final reply in comment.replies) {
            // Replies are stamped with epoch-ms, not timeline time; render the
            // epoch value as an integer so the export stays byte-stable.
            buf.writeln(
              '- `${reply.replyId}` (${reply.authorId}, epoch ${reply.createdAtEpochMs}):',
            );
            _writeIndented(buf, reply.body);
            buf.writeln();
          }
        }
        buf.writeln('#### Resolution');
        buf.writeln();
        final history = eventsByComment[comment.commentId] ?? const [];
        if (history.isEmpty) {
          if (comment.status.isClosed) {
            buf.writeln(
              '- ${comment.status.displayLabel} (no recorded resolution event).',
            );
          } else {
            buf.writeln('- Unresolved.');
          }
          buf.writeln();
        } else {
          for (final event in history) {
            final reason = event.reason == null || event.reason!.isEmpty
                ? ''
                : ': ${event.reason}';
            buf.writeln(
              '- ${event.action.toJson()} by `${event.actorId}` at epoch '
              '${event.actedAtEpochMs}: ${event.fromStatus.toJson()} -> '
              '${event.toStatus.toJson()}$reason',
            );
          }
          buf.writeln();
        }
      }
    }
    return buf.toString();
  }

  String _formatCommentTimecode(ReviewComment comment, bool useHours) {
    final start = formatClientReviewTimecode(
      comment.startMs,
      useHours: useHours,
    );
    if (comment.isPoint) return start;
    final end = formatClientReviewTimecode(
      comment.resolvedEndMs,
      useHours: useHours,
    );
    return '$start-$end';
  }

  String _escapeHeading(String title) {
    return title.replaceAll('\r', ' ').replaceAll('\n', ' ').trim();
  }

  void _writeIndented(StringBuffer buf, String text) {
    final normalized = text.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
    for (final line in normalized.split('\n')) {
      buf.writeln('  $line');
    }
  }
}
