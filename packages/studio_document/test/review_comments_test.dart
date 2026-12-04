import 'dart:convert';

import 'package:json_canonicalizer/json_canonicalizer.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

Matcher throwsCode(String code) => throwsA(
  isA<ClientReviewException>().having((error) => error.code, 'code', code),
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
  expect(restored, equals(original));

  final decoded = Map<String, dynamic>.from(
    jsonDecode(canonicalize(toJson(original))) as Map<String, dynamic>,
  );
  final reordered = {
    for (final key in decoded.keys.toList().reversed) key: decoded[key],
  };
  expect(hashOf(fromJson(reordered)), hashOf(original));
  expect(hashOf(original), startsWith('sha256:'));
  expect(hashOf(original).length, 7 + 64);
}

ReviewSession session({
  String id = 'session-r1',
  int round = 1,
  String projectId = 'project-demo',
  String timelineId = 'timeline-main',
  String title = 'Client review round 1',
  int createdAtEpochMs = 1,
  String createdBy = 'producer-ada',
  int? programDurationMs = 120000,
  ReviewSessionStatus status = ReviewSessionStatus.open,
}) => ReviewSession(
  sessionId: id,
  round: round,
  projectId: projectId,
  timelineId: timelineId,
  title: title,
  createdAtEpochMs: createdAtEpochMs,
  createdBy: createdBy,
  programDurationMs: programDurationMs,
  status: status,
);

ReviewComment comment({
  required String id,
  String sessionId = 'session-r1',
  int startMs = 0,
  int? endMs,
  ReviewSeverity severity = ReviewSeverity.nit,
  ReviewStatus status = ReviewStatus.open,
  String authorId = 'reviewer-sam',
  String? authorDisplayName,
  String? assigneeId,
  String body = 'Please take a look.',
  List<ReviewAttachmentRef> attachmentRefs = const [],
  List<ReviewReply> replies = const [],
  int createdAtEpochMs = 10,
  int? updatedAtEpochMs,
}) => ReviewComment(
  commentId: id,
  sessionId: sessionId,
  startMs: startMs,
  endMs: endMs,
  severity: severity,
  status: status,
  authorId: authorId,
  authorDisplayName: authorDisplayName,
  assigneeId: assigneeId,
  body: body,
  attachmentRefs: attachmentRefs,
  replies: replies,
  createdAtEpochMs: createdAtEpochMs,
  updatedAtEpochMs: updatedAtEpochMs ?? createdAtEpochMs,
);

ReviewReply reply({
  required String id,
  String authorId = 'editor-lee',
  String body = 'Working on it.',
  int createdAtEpochMs = 20,
}) => ReviewReply(
  replyId: id,
  authorId: authorId,
  body: body,
  createdAtEpochMs: createdAtEpochMs,
);

void main() {
  group('ReviewTimecodeRange and ReviewComment validation', () {
    test('accepts a point comment with omitted or equal endMs', () {
      final omitted = comment(id: 'c-point', startMs: 1500);
      expect(omitted.isPoint, isTrue);
      expect(omitted.isRange, isFalse);
      expect(omitted.resolvedEndMs, 1500);
      expect(omitted.endMs, isNull);
      expect(omitted.timecode.isPoint, isTrue);

      final explicit = comment(id: 'c-point-eq', startMs: 1500, endMs: 1500);
      expect(explicit.isPoint, isTrue);
      expect(explicit.resolvedEndMs, 1500);
      expect(explicit.endMs, 1500);
    });

    test('accepts a proper range and rejects inverted or negative times', () {
      final range = comment(id: 'c-range', startMs: 1000, endMs: 4000);
      expect(range.isRange, isTrue);
      expect(range.isPoint, isFalse);
      expect(range.resolvedEndMs, 4000);

      expect(
        () => comment(id: 'c-neg', startMs: -1),
        throwsCode(ClientReviewCodes.invalidRange),
      );
      expect(
        () => comment(id: 'c-neg-end', startMs: 10, endMs: -4),
        throwsCode(ClientReviewCodes.invalidRange),
      );
      expect(
        () => comment(id: 'c-inverted', startMs: 4000, endMs: 1000),
        throwsCode(ClientReviewCodes.invalidRange),
      );
      expect(
        () => ReviewTimecodeRange(startMs: 8, endMs: 3),
        throwsCode(ClientReviewCodes.invalidRange),
      );
    });

    test('covers all four severities and statuses with wire aliases', () {
      expect(ReviewSeverity.blocker.toJson(), 'blocker');
      expect(ReviewSeverity.shouldFix.toJson(), 'should_fix');
      expect(ReviewSeverity.nit.toJson(), 'nit');
      expect(ReviewSeverity.praise.toJson(), 'praise');
      expect(ReviewSeverity.fromJson('SHOULD-FIX'), ReviewSeverity.shouldFix);
      expect(ReviewSeverity.fromJson('shouldFix'), ReviewSeverity.shouldFix);

      expect(ReviewStatus.open.toJson(), 'open');
      expect(ReviewStatus.inProgress.toJson(), 'in_progress');
      expect(ReviewStatus.resolved.toJson(), 'resolved');
      expect(ReviewStatus.wontFix.toJson(), 'wontfix');
      expect(ReviewStatus.fromJson('in-progress'), ReviewStatus.inProgress);
      expect(ReviewStatus.fromJson('wont_fix'), ReviewStatus.wontFix);
      expect(ReviewStatus.open.isUnresolved, isTrue);
      expect(ReviewStatus.inProgress.isUnresolved, isTrue);
      expect(ReviewStatus.resolved.isClosed, isTrue);
      expect(ReviewStatus.wontFix.isClosed, isTrue);

      for (final severity in ReviewSeverity.values) {
        for (final status in ReviewStatus.values) {
          final item = comment(
            id: 'c-${severity.name}-${status.name}',
            severity: severity,
            status: status,
          );
          expect(item.severity, severity);
          expect(item.status, status);
          expectCanonicalRoundtrip(
            item,
            ReviewComment.fromJson,
            (value) => value.canonicalHash,
            (value) => value.toJson(),
          );
        }
      }
    });

    test(
      'records author, assignee, body, attachments and threaded replies',
      () {
        final item = comment(
          id: 'c-full',
          startMs: 2000,
          endMs: 5000,
          severity: ReviewSeverity.shouldFix,
          authorId: 'reviewer-sam',
          authorDisplayName: 'Sam Rivera',
          assigneeId: 'editor-lee',
          body: 'The lower third covers the talent.',
          attachmentRefs: [
            ReviewAttachmentRef(
              id: 'att-frame',
              kind: 'image',
              uri: 'https://example.test/frame.png',
            ),
            ReviewAttachmentRef(
              id: 'att-ref',
              kind: 'document',
              logicalPath: 'reviews/notes.pdf',
            ),
          ],
          replies: [
            reply(id: 'r-b', createdAtEpochMs: 40, body: 'Second look.'),
            reply(
              id: 'r-a',
              createdAtEpochMs: 40,
              body: 'Same-time earlier id.',
            ),
            reply(id: 'r-c', createdAtEpochMs: 30, body: 'First reply.'),
          ],
        );
        expect(item.authorDisplayName, 'Sam Rivera');
        expect(item.assigneeId, 'editor-lee');
        expect(item.body, contains('lower third'));
        expect(item.attachmentRefs.map((ref) => ref.id), [
          'att-frame',
          'att-ref',
        ]);
        expect(item.replies.map((entry) => entry.replyId), [
          'r-c',
          'r-a',
          'r-b',
        ]);
        expect(
          () => comment(id: 'c-empty', body: '   '),
          throwsCode(ClientReviewCodes.invalidStructure),
        );
        expect(
          () => ReviewAttachmentRef(id: 'att-x', kind: 'file'),
          throwsCode(ClientReviewCodes.invalidStructure),
        );
        expectCanonicalRoundtrip(
          item,
          ReviewComment.fromJson,
          (value) => value.canonicalHash,
          (value) => value.toJson(),
        );
      },
    );

    test('rejects empty bodies, bad ids, and updated-before-created', () {
      expect(
        () => comment(id: '', body: 'x'),
        throwsCode(ClientReviewCodes.invalidId),
      );
      expect(
        () => comment(id: 'c-late', createdAtEpochMs: 50, updatedAtEpochMs: 10),
        throwsCode(ClientReviewCodes.invalidRange),
      );
    });
  });

  group('ReviewCommentStore query and sorting', () {
    late ReviewCommentStore store;

    setUp(() {
      store = ReviewCommentStore(
        session: session(),
        comments: [
          comment(
            id: 'c-late',
            startMs: 8000,
            endMs: 9000,
            severity: ReviewSeverity.nit,
            status: ReviewStatus.resolved,
            authorId: 'reviewer-sam',
            assigneeId: 'editor-lee',
            body: 'Color is slightly warm.',
          ),
          comment(
            id: 'c-mid-b',
            startMs: 4000,
            endMs: 4500,
            severity: ReviewSeverity.blocker,
            status: ReviewStatus.open,
            authorId: 'reviewer-kai',
            assigneeId: 'editor-lee',
            body: 'Audio dropout on the interview.',
          ),
          comment(
            id: 'c-mid-a',
            startMs: 4000,
            endMs: 4200,
            severity: ReviewSeverity.shouldFix,
            status: ReviewStatus.inProgress,
            authorId: 'reviewer-sam',
            assigneeId: 'editor-mo',
            body: 'Need a tighter cut here.',
            replies: [reply(id: 'r-1', body: 'Already trimmed in v2.')],
          ),
          comment(
            id: 'c-early',
            startMs: 500,
            severity: ReviewSeverity.praise,
            status: ReviewStatus.open,
            authorId: 'reviewer-kai',
            body: 'Love the opening shot.',
          ),
        ],
      );
    });

    test('returns comments sorted by startMs, endMs, commentId', () {
      final results = store.query();
      expect(results.map((item) => item.commentId), [
        'c-early',
        'c-mid-a',
        'c-mid-b',
        'c-late',
      ]);
    });

    test('filters by status, severity, assignee, author and time range', () {
      expect(
        store
            .query(const ReviewCommentQuery(statuses: {ReviewStatus.open}))
            .map((item) => item.commentId),
        ['c-early', 'c-mid-b'],
      );
      expect(
        store
            .query(
              const ReviewCommentQuery(
                severities: {ReviewSeverity.blocker, ReviewSeverity.shouldFix},
              ),
            )
            .map((item) => item.commentId),
        ['c-mid-a', 'c-mid-b'],
      );
      expect(
        store
            .query(const ReviewCommentQuery(assigneeId: 'editor-lee'))
            .map((item) => item.commentId),
        ['c-mid-b', 'c-late'],
      );
      expect(
        store
            .query(const ReviewCommentQuery(authorId: 'reviewer-kai'))
            .map((item) => item.commentId),
        ['c-early', 'c-mid-b'],
      );
      expect(
        store
            .query(const ReviewCommentQuery(fromMs: 4000, toMs: 4500))
            .map((item) => item.commentId),
        ['c-mid-a', 'c-mid-b'],
      );
      expect(
        store
            .query(const ReviewCommentQuery(sessionId: 'session-other'))
            .map((item) => item.commentId),
        isEmpty,
      );
    });

    test('matches keywords in the body or in replies, case-insensitively', () {
      expect(
        store
            .query(const ReviewCommentQuery(keyword: 'DROPOUT'))
            .map((item) => item.commentId),
        ['c-mid-b'],
      );
      expect(
        store
            .query(const ReviewCommentQuery(keyword: 'trimmed'))
            .map((item) => item.commentId),
        ['c-mid-a'],
      );
    });

    test(
      'addComment, addReply and assign return new stores without mutation',
      () {
        final originalHash = store.canonicalHash;
        final originalCount = store.comments.length;
        final next = store.addComment(
          comment(id: 'c-new', startMs: 100, body: 'New note.'),
        );
        expect(store.comments, hasLength(originalCount));
        expect(store.canonicalHash, originalHash);
        expect(next.comments.map((item) => item.commentId), [
          'c-new',
          'c-early',
          'c-mid-a',
          'c-mid-b',
          'c-late',
        ]);

        final withReply = next.addReply(
          commentId: 'c-new',
          reply: reply(id: 'r-new', createdAtEpochMs: 99, body: 'Noted.'),
          updatedAtEpochMs: 99,
        );
        expect(next.findComment('c-new')!.replies, isEmpty);
        expect(withReply.findComment('c-new')!.replies, hasLength(1));

        final assigned = withReply.assign(
          commentId: 'c-new',
          assigneeId: 'editor-mo',
          updatedAtEpochMs: 120,
        );
        expect(withReply.findComment('c-new')!.assigneeId, isNull);
        expect(assigned.findComment('c-new')!.assigneeId, 'editor-mo');
        expect(
          () => store.addComment(comment(id: 'c-early', body: 'dup')),
          throwsCode(ClientReviewCodes.duplicateId),
        );
        expect(
          () => store.addComment(
            comment(id: 'c-other', sessionId: 'session-other', body: 'nope'),
          ),
          throwsCode(ClientReviewCodes.sessionMismatch),
        );
      },
    );
  });

  group('ReviewCommentStore conflict detection', () {
    test('clusters dense point comments within the default window', () {
      final store = ReviewCommentStore(
        session: session(),
        comments: [
          comment(id: 'p-a', startMs: 1000, severity: ReviewSeverity.blocker),
          comment(id: 'p-b', startMs: 1800, severity: ReviewSeverity.nit),
          comment(id: 'p-c', startMs: 2600, severity: ReviewSeverity.shouldFix),
          comment(id: 'p-far', startMs: 8000, severity: ReviewSeverity.praise),
        ],
      );
      final clusters = store.detectConflicts();
      expect(clusters, hasLength(1));
      expect(clusters.single.commentIds, ['p-a', 'p-b', 'p-c']);
      expect(clusters.single.blockerCount, 1);
      expect(clusters.single.startMs, 1000);
      expect(clusters.single.endMs, 2600);
      expect(clusters.single.description, contains('3 unresolved comments'));
    });

    test('clusters overlapping ranges and mixed point/range neighbors', () {
      final store = ReviewCommentStore(
        session: session(),
        comments: [
          comment(
            id: 'r-a',
            startMs: 10000,
            endMs: 14000,
            severity: ReviewSeverity.shouldFix,
          ),
          comment(
            id: 'r-b',
            startMs: 13000,
            endMs: 17000,
            severity: ReviewSeverity.blocker,
          ),
          comment(id: 'p-near', startMs: 17500, severity: ReviewSeverity.nit),
          comment(
            id: 'r-apart',
            startMs: 30000,
            endMs: 32000,
            severity: ReviewSeverity.nit,
          ),
          comment(
            id: 'r-apart-2',
            startMs: 40000,
            endMs: 42000,
            severity: ReviewSeverity.nit,
          ),
        ],
      );
      final clusters = store.detectConflicts();
      expect(clusters, hasLength(1));
      expect(clusters.single.commentIds, ['r-a', 'r-b', 'p-near']);
      expect(clusters.single.blockerCount, 1);
      expect(clusters.single.endMs, 17500);
    });

    test(
      'does not put resolved or wontfix comments into unresolved clusters',
      () {
        final store = ReviewCommentStore(
          session: session(),
          comments: [
            comment(
              id: 'open-a',
              startMs: 1000,
              severity: ReviewSeverity.blocker,
              status: ReviewStatus.open,
            ),
            comment(
              id: 'resolved-b',
              startMs: 1100,
              severity: ReviewSeverity.blocker,
              status: ReviewStatus.resolved,
            ),
            comment(
              id: 'wontfix-c',
              startMs: 1200,
              severity: ReviewSeverity.shouldFix,
              status: ReviewStatus.wontFix,
            ),
            comment(
              id: 'open-d',
              startMs: 5000,
              severity: ReviewSeverity.nit,
              status: ReviewStatus.inProgress,
            ),
          ],
        );
        expect(store.detectConflicts(), isEmpty);
      },
    );

    test('never drops members of a conflict cluster', () {
      final store = ReviewCommentStore(
        session: session(),
        comments: [
          comment(id: 'z', startMs: 2000),
          comment(id: 'a', startMs: 2500),
          comment(id: 'm', startMs: 3000),
        ],
      );
      final ids = store.detectConflicts().single.commentIds;
      expect(ids.toSet(), {'z', 'a', 'm'});
      expect(ids, ['z', 'a', 'm']);
    });
  });

  group('ReviewCommentStore resolution actions', () {
    ReviewCommentStore seed() => ReviewCommentStore(
      session: session(),
      comments: [
        comment(id: 'c-open', startMs: 1000, status: ReviewStatus.open),
        comment(
          id: 'c-progress',
          startMs: 2000,
          status: ReviewStatus.inProgress,
        ),
        comment(id: 'c-resolved', startMs: 3000, status: ReviewStatus.resolved),
      ],
    );

    test('resolve, reopen and wontFix record actor, time and audit events', () {
      var store = seed();
      store = store.resolve(
        commentId: 'c-open',
        actorId: 'editor-lee',
        actedAtEpochMs: 200,
        reason: 'Fixed in v3.',
        eventId: 'evt-resolve-open',
      );
      expect(store.requireComment('c-open').status, ReviewStatus.resolved);
      expect(store.requireComment('c-open').updatedAtEpochMs, 200);
      expect(store.events, hasLength(1));
      expect(store.events.single.actorId, 'editor-lee');
      expect(store.events.single.actedAtEpochMs, 200);
      expect(store.events.single.fromStatus, ReviewStatus.open);
      expect(store.events.single.toStatus, ReviewStatus.resolved);
      expect(store.events.single.reason, 'Fixed in v3.');

      store = store.reopen(
        commentId: 'c-open',
        actorId: 'reviewer-sam',
        actedAtEpochMs: 250,
        reason: 'Still visible on the left.',
      );
      expect(store.requireComment('c-open').status, ReviewStatus.open);

      store = store.wontFix(
        commentId: 'c-open',
        actorId: 'producer-ada',
        actedAtEpochMs: 300,
        reason: 'Out of scope.',
      );
      expect(store.requireComment('c-open').status, ReviewStatus.wontFix);
      expect(store.events, hasLength(3));
      expect(store.events.map((event) => event.action), [
        ReviewResolutionAction.resolve,
        ReviewResolutionAction.reopen,
        ReviewResolutionAction.wontFix,
      ]);
    });

    test('startProgress is allowed from open and rejected otherwise', () {
      final advanced = seed().startProgress(
        commentId: 'c-open',
        actorId: 'editor-lee',
        actedAtEpochMs: 150,
      );
      expect(advanced.requireComment('c-open').status, ReviewStatus.inProgress);
      expect(
        () => seed().startProgress(
          commentId: 'c-progress',
          actorId: 'editor-lee',
          actedAtEpochMs: 150,
        ),
        throwsCode(ClientReviewCodes.illegalTransition),
      );
    });

    test('illegal transitions and unknown ids fail loudly', () {
      final store = seed();
      expect(
        () => store.resolve(
          commentId: 'c-resolved',
          actorId: 'editor-lee',
          actedAtEpochMs: 400,
        ),
        throwsCode(ClientReviewCodes.illegalTransition),
      );
      expect(
        () => store.wontFix(
          commentId: 'c-resolved',
          actorId: 'editor-lee',
          actedAtEpochMs: 400,
        ),
        throwsCode(ClientReviewCodes.illegalTransition),
      );
      expect(
        () => store.reopen(
          commentId: 'c-open',
          actorId: 'editor-lee',
          actedAtEpochMs: 400,
        ),
        throwsCode(ClientReviewCodes.illegalTransition),
      );
      expect(
        () => store.resolve(
          commentId: 'c-missing',
          actorId: 'editor-lee',
          actedAtEpochMs: 400,
        ),
        throwsCode(ClientReviewCodes.notFound),
      );
      expect(
        () => store.addReply(
          commentId: 'c-missing',
          reply: reply(id: 'r-x'),
        ),
        throwsCode(ClientReviewCodes.notFound),
      );
    });
  });

  group('ReviewPacketExporter', () {
    ReviewCommentStore populatedStore() {
      var store = ReviewCommentStore(
        session: session(title: 'Acme cutdown r2', programDurationMs: 90000),
        comments: [
          comment(
            id: 'c-intro',
            startMs: 0,
            severity: ReviewSeverity.praise,
            status: ReviewStatus.open,
            authorId: 'reviewer-kai',
            authorDisplayName: 'Kai Chen',
            body: 'Great cold open.',
          ),
          comment(
            id: 'c-lower-third',
            startMs: 12500,
            endMs: 18250,
            severity: ReviewSeverity.blocker,
            status: ReviewStatus.open,
            authorId: 'reviewer-sam',
            authorDisplayName: 'Sam Rivera',
            assigneeId: 'editor-lee',
            body: 'Lower third typo in the title.',
            attachmentRefs: [
              ReviewAttachmentRef(
                id: 'att-1',
                kind: 'image',
                logicalPath: 'review/frame-0125.png',
              ),
            ],
          ),
          comment(
            id: 'c-music',
            startMs: 13000,
            severity: ReviewSeverity.shouldFix,
            status: ReviewStatus.inProgress,
            authorId: 'reviewer-sam',
            assigneeId: 'editor-mo',
            body: 'Music sting is too loud.',
            replies: [
              reply(
                id: 'r-ack',
                authorId: 'editor-mo',
                createdAtEpochMs: 80,
                body: 'Will dip it by 3 dB.',
              ),
            ],
          ),
          comment(
            id: 'c-endcard',
            startMs: 80000,
            endMs: 85000,
            severity: ReviewSeverity.nit,
            status: ReviewStatus.open,
            authorId: 'reviewer-kai',
            body: 'End card holds a beat too long.',
          ),
        ],
      );
      store = store.resolve(
        commentId: 'c-endcard',
        actorId: 'editor-lee',
        actedAtEpochMs: 900,
        reason: 'Trimmed to 3 seconds.',
        eventId: 'evt-endcard-resolve',
      );
      return store;
    }

    test(
      'packet JSON is key-order-stable, round-trips and hashes consistently',
      () {
        const exporter = ReviewPacketExporter();
        final store = populatedStore();
        final packet = exporter.exportPacket(store);

        expect(packet.stats.openCount, 2);
        expect(packet.stats.inProgressCount, 1);
        expect(packet.stats.blockerOpenCount, 1);
        expect(packet.stats.resolvedCount, 1);
        expect(packet.stats.wontFixCount, 0);
        expect(packet.stats.unresolvedCount, 3);
        expect(packet.comments.map((item) => item.commentId), [
          'c-intro',
          'c-lower-third',
          'c-music',
          'c-endcard',
        ]);
        expect(packet.conflicts, hasLength(1));
        expect(packet.conflicts.single.commentIds, [
          'c-lower-third',
          'c-music',
        ]);
        expect(packet.canonicalHash, startsWith('sha256:'));
        expect(packet.canonicalHash.length, 7 + 64);

        expectCanonicalRoundtrip(
          packet,
          ReviewPacket.fromJson,
          (value) => value.canonicalHash,
          (value) => value.toJson(),
        );
        expectCanonicalRoundtrip(
          packet.session,
          ReviewSession.fromJson,
          (value) => value.canonicalHash,
          (value) => value.toJson(),
        );

        final again = exporter.exportPacket(store);
        expect(again.canonicalHash, packet.canonicalHash);
        expect(again.canonicalJson, packet.canonicalJson);
      },
    );

    test('Markdown is timecode-sorted, includes unresolved stats and is byte-deterministic', () {
      const exporter = ReviewPacketExporter();
      final store = populatedStore();
      final first = exporter.exportMarkdown(store);
      final second = exporter.exportMarkdown(store);
      expect(first, second);
      expect(utf8.encode(first), utf8.encode(second));
      expect(first.endsWith('\n'), isTrue);
      expect(first.contains('\r'), isFalse);

      expect(first, contains('# Acme cutdown r2'));
      expect(first, contains('- Round: 1'));
      expect(first, contains('- Open: 2'));
      expect(first, contains('- In progress: 1'));
      expect(first, contains('- Open blockers: 1'));
      expect(first, contains('- Resolved: 1'));
      expect(first, contains("- Won't fix: 0"));
      expect(first, contains('- Unresolved total: 3'));

      final introAt = first.indexOf(
        '### 1. 00:00.000 · PRAISE · OPEN · `c-intro`',
      );
      final lowerAt = first.indexOf(
        '### 2. 00:12.500-00:18.250 · BLOCKER · OPEN · `c-lower-third`',
      );
      final musicAt = first.indexOf(
        '### 3. 00:13.000 · SHOULD_FIX · IN_PROGRESS · `c-music`',
      );
      final endAt = first.indexOf(
        '### 4. 01:20.000-01:25.000 · NIT · RESOLVED · `c-endcard`',
      );
      expect(introAt, greaterThan(0));
      expect(lowerAt, greaterThan(introAt));
      expect(musicAt, greaterThan(lowerAt));
      expect(endAt, greaterThan(musicAt));
      expect(first, contains('- Unresolved.'));
      expect(
        first,
        contains(
          '- resolve by `editor-lee` at epoch 900: open -> resolved: Trimmed to 3 seconds.',
        ),
      );
      expect(first, contains('2 unresolved comments clustered'));

      final reconstructed = ReviewCommentStore.fromJson(store.toJson());
      expect(exporter.exportMarkdown(reconstructed), first);
    });

    test('switches to HH:MM:SS.mmm when program duration reaches one hour', () {
      final store = ReviewCommentStore(
        session: session(programDurationMs: 3600000),
        comments: [
          comment(id: 'c-hour', startMs: 3600000, body: 'Final hold.'),
        ],
      );
      final markdown = const ReviewPacketExporter().exportMarkdown(store);
      expect(markdown, contains('### 1. 01:00:00.000 · NIT · OPEN · `c-hour`'));
      expect(markdown, contains('- Program duration: 01:00:00.000'));
      expect(
        formatClientReviewTimecode(3661001, useHours: true),
        '01:01:01.001',
      );
      expect(formatClientReviewTimecode(61001, useHours: false), '01:01.001');
    });
  });
}
