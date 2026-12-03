import 'dart:convert';

import 'package:json_canonicalizer/json_canonicalizer.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

Matcher throwsCode(String code) => throwsA(
  isA<ReviewCommentsException>().having((error) => error.code, 'code', code),
);

ReviewCommentItem comment({
  String commentId = 'c-root',
  String authorId = 'alice',
  String authorName = 'Alice',
  String body = 'Please check the logo.',
  int createdAtMs = 1_700_000_000_000,
  int? updatedAtMs,
  int startMs = 10_000,
  int? endMs,
  NormalizedAnnotationPoint? annotationPoint,
  List<String> tags = const [],
  Map<String, Object?> metadata = const {},
}) => ReviewCommentItem(
  commentId: commentId,
  authorId: authorId,
  authorName: authorName,
  body: body,
  createdAtMs: createdAtMs,
  updatedAtMs: updatedAtMs,
  startMs: startMs,
  endMs: endMs,
  annotationPoint: annotationPoint,
  tags: tags,
  metadata: metadata,
);

ReviewCommentThread thread({
  String threadId = 'thread-1',
  ReviewCommentItem? rootComment,
  List<ReviewCommentItem> replies = const [],
  ReviewCommentStatus status = ReviewCommentStatus.open,
  List<ReviewStatusTransition> statusHistory = const [],
}) => ReviewCommentThread(
  threadId: threadId,
  rootComment: rootComment ?? comment(),
  replies: replies,
  status: status,
  statusHistory: statusHistory,
);

ReviewChecklistManager checklist({
  String projectId = 'proj-main',
  String title = 'Feature Cut v3',
  int fps = 24,
  List<ReviewCommentThread>? threads,
}) => ReviewChecklistManager(
  projectId: projectId,
  title: title,
  fps: fps,
  threads: threads ?? [thread()],
);

void expectCanonicalRoundtrip<T>(
  T original,
  T Function(Map<String, Object?> json) fromJson,
  String Function(T value) hashOf,
  Map<String, Object?> Function(T value) toJson,
) {
  final restored = fromJson(toJson(original));
  expect(hashOf(restored), hashOf(original));
  expect(canonicalize(toJson(restored)), canonicalize(toJson(original)));

  final decoded = Map<String, dynamic>.from(
    jsonDecode(canonicalize(toJson(original))) as Map<String, dynamic>,
  );
  final reordered = {
    for (final key in decoded.keys.toList().reversed) key: decoded[key],
  };
  expect(hashOf(fromJson(reordered)), hashOf(original));
}

void main() {
  group('ReviewCommentStatus', () {
    test('isUnresolved covers open and inProgress only', () {
      expect(ReviewCommentStatus.open.isUnresolved, isTrue);
      expect(ReviewCommentStatus.inProgress.isUnresolved, isTrue);
      expect(ReviewCommentStatus.resolved.isUnresolved, isFalse);
      expect(ReviewCommentStatus.wontFix.isUnresolved, isFalse);
      expect(ReviewCommentStatus.resolved.isClosed, isTrue);
      expect(ReviewCommentStatus.wontFix.isClosed, isTrue);
    });

    test('serializes to stable wire names and accepts aliases', () {
      expect(ReviewCommentStatus.open.toJson(), 'open');
      expect(ReviewCommentStatus.inProgress.toJson(), 'inProgress');
      expect(ReviewCommentStatus.resolved.toJson(), 'resolved');
      expect(ReviewCommentStatus.wontFix.toJson(), 'wontFix');
      expect(
        ReviewCommentStatus.fromJson('in_progress'),
        ReviewCommentStatus.inProgress,
      );
      expect(
        ReviewCommentStatus.fromJson('wont-fix'),
        ReviewCommentStatus.wontFix,
      );
      expect(
        () => ReviewCommentStatus.fromJson('pending'),
        throwsCode(ReviewCommentsCodes.invalidStatus),
      );
    });
  });

  group('NormalizedAnnotationPoint', () {
    test('accepts the closed unit-interval bounds 0.0, 0.5 and 1.0', () {
      for (final pair in [
        [0.0, 0.0],
        [0.0, 1.0],
        [1.0, 0.0],
        [1.0, 1.0],
        [0.5, 0.25],
      ]) {
        final point = NormalizedAnnotationPoint(
          x: pair[0],
          y: pair[1],
          color: '#ff0000',
          label: 'logo',
        );
        expect(point.x, pair[0]);
        expect(point.y, pair[1]);
        expect(
          NormalizedAnnotationPoint.fromJson(point.toJson()).canonicalHash,
          point.canonicalHash,
        );
      }
    });

    test('rejects out-of-range, NaN and non-finite coordinates', () {
      expect(
        () => NormalizedAnnotationPoint(x: -0.0001, y: 0.5),
        throwsCode(ReviewCommentsCodes.invalidCoordinate),
      );
      expect(
        () => NormalizedAnnotationPoint(x: 0.5, y: 1.0001),
        throwsCode(ReviewCommentsCodes.invalidCoordinate),
      );
      expect(
        () => NormalizedAnnotationPoint(x: double.nan, y: 0.5),
        throwsCode(ReviewCommentsCodes.invalidCoordinate),
      );
      expect(
        () => NormalizedAnnotationPoint(x: 0.5, y: double.infinity),
        throwsCode(ReviewCommentsCodes.invalidCoordinate),
      );
      expect(
        () => NormalizedAnnotationPoint(x: double.negativeInfinity, y: 0.0),
        throwsCode(ReviewCommentsCodes.invalidCoordinate),
      );
      expect(
        () => NormalizedAnnotationPoint.fromJson({'x': 2, 'y': 0}),
        throwsCode(ReviewCommentsCodes.invalidCoordinate),
      );
    });
  });

  group('ReviewCommentItem', () {
    test('accepts a point anchor and a closed range anchor', () {
      final point = comment(startMs: 1000);
      expect(point.isRange, isFalse);
      expect(point.resolvedEndMs, 1000);

      final range = comment(startMs: 1000, endMs: 2500);
      expect(range.isRange, isTrue);
      expect(range.resolvedEndMs, 2500);
      expect(range.overlapsRange(2000, 3000), isTrue);
      expect(range.overlapsRange(2500, 3000), isTrue);
      expect(range.overlapsRange(0, 999), isFalse);
    });

    test('rejects negative times and a reversed range', () {
      expect(
        () => comment(startMs: -1),
        throwsCode(ReviewCommentsCodes.invalidTime),
      );
      expect(
        () => comment(createdAtMs: -1),
        throwsCode(ReviewCommentsCodes.invalidTime),
      );
      expect(
        () => comment(startMs: 1000, endMs: 999),
        throwsCode(ReviewCommentsCodes.invalidRange),
      );
      expect(
        () => comment(startMs: 1000, endMs: -5),
        throwsCode(ReviewCommentsCodes.invalidTime),
      );
      expect(comment(startMs: 1000, endMs: 1000).endMs, 1000);
    });

    test('round-trips optional point, tags and metadata', () {
      final item = comment(
        annotationPoint: NormalizedAnnotationPoint(
          x: 0.25,
          y: 1.0,
          color: '#00ff00',
          label: 'lower-third',
        ),
        tags: const ['typo', 'color'],
        metadata: const {'priority': 'high'},
        updatedAtMs: 1_700_000_000_500,
        endMs: 12_000,
      );
      expectCanonicalRoundtrip(
        item,
        ReviewCommentItem.fromJson,
        (value) => value.canonicalHash,
        (value) => value.toJson(),
      );
    });
  });

  group('ReviewCommentThread', () {
    test('appends replies immutably and rejects duplicate comment ids', () {
      final root = thread();
      final replied = root.addReply(
        comment(
          commentId: 'c-reply',
          authorId: 'bob',
          authorName: 'Bob',
          body: 'Agreed.',
          startMs: 10_000,
          createdAtMs: 1_700_000_001_000,
        ),
      );
      expect(root.replyCount, 0);
      expect(replied.replyCount, 1);
      expect(replied.replies.single.authorId, 'bob');
      expect(replied.status, ReviewCommentStatus.open);
      expect(
        () => replied.addReply(comment(commentId: 'c-root')),
        throwsCode(ReviewCommentsCodes.duplicateId),
      );
    });

    test('records legal status transitions and reopen history', () {
      var current = thread();
      current = current.transitionTo(
        ReviewCommentStatus.inProgress,
        actorId: 'alice',
        actorName: 'Alice',
        atMs: 10,
        note: 'looking',
      );
      expect(current.status, ReviewCommentStatus.inProgress);
      current = current.transitionTo(
        ReviewCommentStatus.open,
        actorId: 'alice',
        actorName: 'Alice',
        atMs: 11,
      );
      expect(current.status, ReviewCommentStatus.open);
      current = current.transitionTo(
        ReviewCommentStatus.resolved,
        actorId: 'bob',
        actorName: 'Bob',
        atMs: 12,
        note: 'fixed',
      );
      expect(current.status, ReviewCommentStatus.resolved);
      current = current.reopen(
        actorId: 'cara',
        actorName: 'Cara',
        atMs: 13,
        note: 'regressed',
      );
      expect(current.status, ReviewCommentStatus.open);
      expect(current.statusHistory, hasLength(4));
      expect(current.statusHistory.last.action, 'reopen');
      expect(current.statusHistory.last.from, ReviewCommentStatus.resolved);
      expect(current.statusHistory.last.to, ReviewCommentStatus.open);

      current = current.transitionTo(
        ReviewCommentStatus.wontFix,
        actorId: 'alice',
        actorName: 'Alice',
        atMs: 14,
      );
      expect(current.status, ReviewCommentStatus.wontFix);
      expect(
        () => current.transitionTo(
          ReviewCommentStatus.inProgress,
          actorId: 'alice',
          atMs: 15,
        ),
        throwsCode(ReviewCommentsCodes.illegalTransition),
      );
      expect(
        () => current.transitionTo(
          ReviewCommentStatus.wontFix,
          actorId: 'alice',
          atMs: 15,
        ),
        throwsCode(ReviewCommentsCodes.illegalTransition),
      );
      expect(
        current.reopen(actorId: 'alice', atMs: 16).status,
        ReviewCommentStatus.open,
      );
    });
  });

  group('ReviewChecklistManager', () {
    late ReviewChecklistManager manager;

    setUp(() {
      manager = checklist(
        threads: [
          thread(
            threadId: 'thread-b',
            rootComment: comment(
              commentId: 'c-b',
              authorId: 'bob',
              authorName: 'Bob',
              body: 'Need a tighter crop.',
              startMs: 20_000,
              endMs: 22_500,
              createdAtMs: 100,
            ),
            status: ReviewCommentStatus.resolved,
          ),
          thread(
            threadId: 'thread-a',
            rootComment: comment(
              commentId: 'c-a',
              authorId: 'alice',
              authorName: 'Alice',
              body: 'Logo contrast is low.',
              startMs: 10_000,
              createdAtMs: 50,
              annotationPoint: NormalizedAnnotationPoint(x: 0.25, y: 0.5),
              tags: const ['color'],
            ),
            replies: [
              comment(
                commentId: 'c-a-reply',
                authorId: 'cara',
                authorName: 'Cara',
                body: 'I can bump the gain.',
                startMs: 10_000,
                createdAtMs: 80,
              ),
            ],
          ),
          thread(
            threadId: 'thread-c',
            rootComment: comment(
              commentId: 'c-c',
              authorId: 'alice',
              authorName: 'Alice',
              body: 'Hold on the reaction.',
              startMs: 20_000,
              endMs: 21_000,
              createdAtMs: 60,
            ),
            status: ReviewCommentStatus.inProgress,
          ),
          thread(
            threadId: 'thread-d',
            rootComment: comment(
              commentId: 'c-d',
              authorId: 'dana',
              authorName: 'Dana',
              body: 'Optional sting.',
              startMs: 40_000,
              createdAtMs: 90,
            ),
            status: ReviewCommentStatus.wontFix,
          ),
        ],
      );
    });

    test('sorts threads by startMs, endMs, createdAtMs, then threadId', () {
      expect(manager.threads.map((item) => item.threadId), [
        'thread-a',
        'thread-c',
        'thread-b',
        'thread-d',
      ]);
    });

    test('filters by status, author (root or reply) and overlapping range', () {
      expect(
        manager
            .filter(
              statuses: {
                ReviewCommentStatus.open,
                ReviewCommentStatus.inProgress,
              },
            )
            .map((item) => item.threadId),
        ['thread-a', 'thread-c'],
      );
      expect(manager.filter(authorId: 'cara').map((item) => item.threadId), [
        'thread-a',
      ]);
      expect(manager.filter(authorName: 'Alice').map((item) => item.threadId), [
        'thread-a',
        'thread-c',
      ]);
      expect(
        manager
            .filter(rangeStartMs: 21_000, rangeEndMs: 21_500)
            .map((item) => item.threadId),
        ['thread-c', 'thread-b'],
      );
      expect(
        manager
            .filter(
              status: ReviewCommentStatus.inProgress,
              authorId: 'alice',
              rangeStartMs: 19_000,
              rangeEndMs: 21_000,
            )
            .map((item) => item.threadId),
        ['thread-c'],
      );
      expect(manager.filter(rangeStartMs: 0, rangeEndMs: 9_999), isEmpty);
    });

    test('computes unresolved counts and per-author summaries', () {
      final summary = manager.stats();
      expect(summary.total, 4);
      expect(summary.openCount, 1);
      expect(summary.inProgressCount, 1);
      expect(summary.resolvedCount, 1);
      expect(summary.wontFixCount, 1);
      expect(summary.unresolvedCount, 2);
      expect(summary.closedCount, 2);
      expect(summary.countsByStatus['open'], 1);
      final alice = summary.authors.singleWhere(
        (item) => item.authorId == 'alice',
      );
      expect(alice.threadCount, 2);
      expect(alice.unresolvedCount, 2);
      expect(alice.commentCount, 2);
      final cara = summary.authors.singleWhere(
        (item) => item.authorId == 'cara',
      );
      expect(cara.threadCount, 0);
      expect(cara.commentCount, 1);
    });
  });

  group('deterministic exports', () {
    late ReviewChecklistManager manager;

    setUp(() {
      manager = checklist(
        fps: 24,
        threads: [
          thread(
            threadId: 'thread-open',
            rootComment: comment(
              commentId: 'c-open',
              authorId: 'alice',
              authorName: 'Alice',
              body: 'Hello, "World"\nPlease fix.',
              startMs: 10_000,
              createdAtMs: 1,
              annotationPoint: NormalizedAnnotationPoint(
                x: 0.0,
                y: 1.0,
                label: 'bug',
              ),
              tags: const ['color'],
            ),
            replies: [
              comment(
                commentId: 'c-open-reply',
                authorId: 'bob',
                authorName: 'Bob',
                body: 'On it.',
                startMs: 10_000,
                createdAtMs: 2,
              ),
            ],
          ),
          thread(
            threadId: 'thread-range',
            rootComment: comment(
              commentId: 'c-range',
              authorId: 'cara',
              authorName: 'Cara',
              body: 'Hold this beat.',
              startMs: 1_500,
              endMs: 2_000,
              createdAtMs: 3,
            ),
            status: ReviewCommentStatus.resolved,
          ),
        ],
      );
    });

    test(
      'Markdown checklist uses checkboxes, timecodes and indented replies',
      () {
        final markdown = manager.exportMarkdown();
        expect(markdown, contains('# Review Checklist: Feature Cut v3'));
        expect(markdown, contains('- projectId: `proj-main`'));
        expect(markdown, contains('- fps: 24'));
        expect(markdown, contains('- threads: 2'));
        expect(markdown, contains('- unresolved: 1'));
        expect(markdown, contains('- resolved: 1'));
        expect(
          markdown,
          contains(
            '- [ ] `thread-open`  00:00:10:00  **open**  Alice (`alice`)',
          ),
        );
        expect(markdown, contains('  - annotation: (0.0, 1.0) label=bug'));
        expect(markdown, contains('  - tags: color'));
        expect(markdown, contains('  Hello, "World"'));
        expect(markdown, contains('  Please fix.'));
        expect(markdown, contains('  - reply `c-open-reply`  Bob (`bob`)'));
        expect(markdown, contains('    On it.'));
        expect(
          markdown,
          contains(
            '- [x] `thread-range`  00:00:01:12-00:00:02:00  **resolved**  Cara (`cara`)',
          ),
        );
      },
    );

    test('CSV follows RFC 4180 and escapes commas, quotes and newlines', () {
      const expected =
          'thread_id,status,start_ms,end_ms,timecode_in,timecode_out,'
          'author_id,author_name,annotation_x,annotation_y,body,reply_count,created_at_ms\n'
          'thread-range,resolved,1500,2000,00:00:01:12,00:00:02:00,'
          'cara,Cara,,,Hold this beat.,0,3\n'
          'thread-open,open,10000,,00:00:10:00,,alice,Alice,0.0,1.0,'
          '"Hello, ""World""\nPlease fix.",1,1\n';
      expect(manager.exportCsv(), expected);
    });

    test('EDL is CMX 3600 style with point and range timecodes', () {
      final edl24 = manager.exportEdl();
      expect(
        edl24,
        startsWith('TITLE: Feature Cut v3\nFCM: NON-DROP FRAME\n\n'),
      );
      expect(
        edl24,
        contains(
          '001  AX       V     C        '
          '00:00:01:12 00:00:02:00 00:00:01:12 00:00:02:00',
        ),
      );
      expect(edl24, contains('* FROM CLIP NAME: thread-range'));
      expect(
        edl24,
        contains(
          '* COMMENT: [resolved] 00:00:01:12-00:00:02:00 Cara (cara): Hold this beat.',
        ),
      );
      expect(edl24, contains('* LOC: 00:00:01:12 RESOLVED  Cara'));
      // Point comments emit a one-frame event.
      expect(
        edl24,
        contains(
          '002  AX       V     C        '
          '00:00:10:00 00:00:10:01 00:00:10:00 00:00:10:01',
        ),
      );
      expect(edl24, contains('* FROM CLIP NAME: thread-open'));
      expect(edl24, contains('* LOC: 00:00:10:00 OPEN  Alice'));
      expect(
        edl24,
        contains('* COMMENT: reply c-open-reply Bob (bob): On it.'),
      );
      expect(edl24, isNot(contains('\n\n\n')));

      final edl30 = manager.exportEdl(fps: 30);
      // 1500 ms @ 30 fps = 45 frames = 00:00:01:15; 2000 ms = 00:00:02:00.
      expect(
        edl30,
        contains(
          '001  AX       V     C        '
          '00:00:01:15 00:00:02:00 00:00:01:15 00:00:02:00',
        ),
      );
      final edl25 = manager.exportEdl(fps: 25);
      // 1500 ms @ 25 fps = 37 frames = 00:00:01:12; 2000 ms = 00:00:02:00.
      expect(
        edl25,
        contains(
          '001  AX       V     C        '
          '00:00:01:12 00:00:02:00 00:00:01:12 00:00:02:00',
        ),
      );
    });

    test(
      'formatReviewTimecode converts integer fps without wrapping hours',
      () {
        expect(formatReviewTimecode(0, 24), '00:00:00:00');
        expect(formatReviewTimecode(1000, 24), '00:00:01:00');
        expect(formatReviewTimecode(500, 24), '00:00:00:12');
        expect(formatReviewTimecode(500, 30), '00:00:00:15');
        expect(formatReviewTimecode(3_661_000, 24), '01:01:01:00');
        expect(
          () => formatReviewTimecode(0, 0),
          throwsCode(ReviewCommentsCodes.invalidFps),
        );
      },
    );
  });

  group('canonical JSON and hash', () {
    test(
      'manager round-trip keeps threads, replies, coordinates and history',
      () {
        final original = checklist(
          threads: [
            thread(
                  threadId: 'thread-keep',
                  rootComment: comment(
                    commentId: 'c-keep',
                    endMs: 12_000,
                    annotationPoint: NormalizedAnnotationPoint(
                      x: 0.5,
                      y: 0.0,
                      color: '#fff',
                    ),
                    tags: const ['a'],
                    metadata: const {'k': 1},
                  ),
                )
                .transitionTo(
                  ReviewCommentStatus.inProgress,
                  actorId: 'alice',
                  actorName: 'Alice',
                  atMs: 9,
                  note: 'wip',
                )
                .addReply(
                  comment(
                    commentId: 'c-keep-reply',
                    authorId: 'bob',
                    authorName: 'Bob',
                    body: 'Noted.',
                    startMs: 10_000,
                    createdAtMs: 8,
                  ),
                ),
          ],
        );
        expect(original.canonicalHash, startsWith('sha256:'));
        expectCanonicalRoundtrip(
          original,
          ReviewChecklistManager.fromJson,
          (value) => value.canonicalHash,
          (value) => value.toJson(),
        );
        final viaCanonical = ReviewChecklistManager.fromJson(
          jsonDecode(original.toCanonicalJson()) as Map<String, dynamic>,
        );
        expect(viaCanonical.canonicalHash, original.canonicalHash);
        expect(
          viaCanonical.threads.single.status,
          ReviewCommentStatus.inProgress,
        );
        expect(viaCanonical.threads.single.statusHistory, hasLength(1));
        expect(viaCanonical.threads.single.replies, hasLength(1));
        expect(viaCanonical.threads.single.rootComment.annotationPoint?.x, 0.5);
        expect(viaCanonical.exportMarkdown(), original.exportMarkdown());
        expect(viaCanonical.exportCsv(), original.exportCsv());
        expect(viaCanonical.exportEdl(), original.exportEdl());
      },
    );

    test('empty manager still exports headers and has a stable hash', () {
      final empty = checklist(threads: const []);
      expect(empty.stats().total, 0);
      expect(empty.stats().unresolvedCount, 0);
      expect(empty.exportMarkdown(), contains('_No review comments._'));
      expect(
        empty.exportCsv(),
        startsWith(
          'thread_id,status,start_ms,end_ms,timecode_in,timecode_out,',
        ),
      );
      expect(empty.exportCsv().trimRight().split('\n'), hasLength(1));
      expect(
        empty.exportEdl(),
        'TITLE: Feature Cut v3\nFCM: NON-DROP FRAME\n\n',
      );
      expect(
        ReviewChecklistManager.fromJson(empty.toJson()).canonicalHash,
        empty.canonicalHash,
      );
    });
  });
}
