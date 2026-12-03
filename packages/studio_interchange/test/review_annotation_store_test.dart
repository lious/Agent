import 'package:studio_interchange/studio_interchange.dart';
import 'package:test/test.dart';

const emptySha =
    'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855';
const testSha =
    '9f86d081884c7d659a2feaa0c55ad015a3bf4f1b2b0b822cd15d6c15b0f00a08';
const abcSha =
    'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad';

void main() {
  final rate = FrameRate.film24;
  InterchangeTime f(int frames) => InterchangeTime.fromFrames(frames, rate);

  ReviewAnnotationStore seeded() {
    final store = ReviewAnnotationStore(defaultFrameRate: rate);
    store.add(
      id: 'ann-late',
      frames: 48,
      author: 'Bob',
      body: 'Music is too loud at the cut.',
      attachmentHashes: const [testSha],
      createdAt: '2026-12-03T08:00:00+08:00',
      updatedAt: '2026-12-03T08:00:00+08:00',
    );
    store.add(
      id: 'ann-early',
      timecode: '00:00:00:12',
      author: 'Alice',
      body: 'Fix the color grade on the interview.',
      attachmentHash: emptySha,
      createdAt: '2026-12-03T07:00:00.000Z',
    );
    store.add(
      id: 'ann-mid',
      time: f(24),
      author: 'Alice',
      status: ReviewAnnotationStatus.resolved,
      body: 'Title card typo is fixed.',
    );
    return store;
  }

  test('list sorts by frame-accurate timecode then stable id', () {
    final store = seeded();
    expect(store.list().map((a) => a.id).toList(), [
      'ann-early',
      'ann-mid',
      'ann-late',
    ]);
    expect(store.list().first.timecode, '00:00:00:12');
    expect(store.list().first.frameNumber, 12);
    expect(store.get('ann-late')!.timecode, '00:00:02:00');
  });

  test('filters by status, author, time range, keyword, and attachment', () {
    final store = seeded();
    expect(
      store.list(status: ReviewAnnotationStatus.open).map((a) => a.id),
      ['ann-early', 'ann-late'],
    );
    expect(
      store.list(author: 'Alice').map((a) => a.id),
      ['ann-early', 'ann-mid'],
    );
    expect(
      store.list(from: f(24), to: f(48)).map((a) => a.id),
      ['ann-mid', 'ann-late'],
    );
    expect(
      store.list(keyword: 'color grade').single.id,
      'ann-early',
    );
    expect(
      store.list(attachmentHash: 'SHA256:$testSha').single.id,
      'ann-late',
    );
  });

  test('add, update, resolve, reopen, and remove maintain store state', () {
    final store = ReviewAnnotationStore(defaultFrameRate: rate);
    final created = store.add(
      frames: 10,
      author: 'Ada',
      body: 'Check framing',
    );
    expect(created.id, 'ann-1');
    expect(store.setStatus(created.id, ReviewAnnotationStatus.resolved).status,
        ReviewAnnotationStatus.resolved);
    expect(store.reopen(created.id).status, ReviewAnnotationStatus.open);
    final updated = store.update(
      created.id,
      timecode: '00:00:01:00',
      body: 'Check framing and eyeline',
      attachmentHashes: const [abcSha],
      updatedAt: '2026-12-03T01:00:00Z',
    );
    expect(updated.frameNumber, 24);
    expect(updated.body, 'Check framing and eyeline');
    expect(updated.attachmentHashes, [abcSha]);
    expect(updated.updatedAt, '2026-12-03T01:00:00.000Z');
    expect(store.remove(created.id), isTrue);
    expect(store.get(created.id), isNull);
    expect(store.remove(created.id), isFalse);
    expect(() => store.update('missing', body: 'x'), throwsArgumentError);
  });

  test('canonical JSON export is deterministic and round-trips losslessly', () {
    final store = seeded();
    final first = store.exportJson();
    final second = store.exportJson();
    expect(second, first);
    expect(first.contains('"schema": "studio.review_annotations.v1"'), isTrue);
    expect(first.indexOf('ann-early'), lessThan(first.indexOf('ann-late')));

    final fresh = ReviewAnnotationStore(defaultFrameRate: rate);
    final imported = fresh.importJson(first);
    expect(imported.ok, isTrue);
    expect(imported.warnings, isEmpty);
    expect(fresh.list(), store.list());
    expect(fresh.exportJson(), first);
    expect(
      fresh.get('ann-late')!.createdAt,
      '2026-12-03T00:00:00.000Z',
    );
  });

  test('Markdown checklist export and import is a lossless round-trip', () {
    final store = seeded();
    store.update(
      'ann-early',
      body: 'Fix the color grade.\nHold on the smile.',
    );
    final markdown = store.exportMarkdown();
    expect(markdown.contains('# Studio Review Annotations'), isTrue);
    expect(markdown.contains('## [open] ann-early @ 00:00:00:12'), isTrue);
    expect(markdown.contains('- body: |'), isTrue);
    expect(markdown.contains('  Hold on the smile.'), isTrue);

    final fresh = ReviewAnnotationStore(defaultFrameRate: rate);
    final imported = fresh.importMarkdown(markdown);
    expect(imported.ok, isTrue, reason: imported.warnings.toString());
    expect(imported.warnings, isEmpty);
    expect(fresh.list(), store.list());
    expect(fresh.exportMarkdown(), markdown);
    expect(fresh.exportJson(), store.exportJson());
  });

  test('JSON and Markdown reject corrupt or illegal input', () {
    final store = ReviewAnnotationStore();
    final badJson = store.importJson('{"annotations": []}');
    expect(badJson.ok, isFalse);
    expect(
      badJson.warnings.single.code,
      InterchangeWarningCode.reviewInvalidDocument,
    );

    final notObject = store.importJson('[]');
    expect(notObject.ok, isFalse);

    final junk = store.importJson('{not json');
    expect(junk.ok, isFalse);

    final badHash = store.importJson('''
{
  "schema": "studio.review_annotations.v1",
  "defaultFrameRate": {"numerator": 24, "denominator": 1, "dropFrame": false},
  "annotations": [
    {
      "id": "ann-bad",
      "frames": 1,
      "author": "Ada",
      "status": "open",
      "body": "x",
      "attachmentHashes": ["not-a-hash"]
    }
  ]
}
''');
    expect(badHash.ok, isFalse);
    expect(store.isEmpty, isTrue);

    final badMarkdown = store.importMarkdown('# Notes\n\nJust a paragraph.');
    expect(badMarkdown.ok, isFalse);
  });

  test('invalid attachment hashes, empty authors, and conflicting anchors fail',
      () {
    final store = ReviewAnnotationStore(defaultFrameRate: rate);
    expect(
      () => store.add(frames: 1, author: 'Ada', attachmentHash: 'deadbeef'),
      throwsArgumentError,
    );
    expect(() => store.add(frames: 1, author: '  '), throwsArgumentError);
    expect(
      () => store.add(
        time: f(12),
        frames: 13,
        author: 'Ada',
      ),
      throwsArgumentError,
    );
    expect(
      () => store.add(
        frames: 12,
        timecode: '00:00:00:00',
        author: 'Ada',
      ),
      throwsArgumentError,
    );
    store.add(id: 'dup', frames: 0, author: 'Ada');
    expect(
      () => store.add(id: 'dup', frames: 1, author: 'Ada'),
      throwsArgumentError,
    );
  });

  test('stored annotations are immutable and ignore later caller mutations', () {
    final store = ReviewAnnotationStore(defaultFrameRate: rate);
    final hashes = [emptySha, testSha];
    final added = store.add(
      id: 'ann-imm',
      frames: 5,
      author: 'Ada',
      body: 'Hold',
      attachmentHashes: hashes,
    );
    hashes[0] = abcSha;
    expect(store.get('ann-imm')!.attachmentHashes, [emptySha, testSha]);
    expect(
      () => added.attachmentHashes.add(abcSha),
      throwsUnsupportedError,
    );
    expect(
      () => store.list().add(
            ReviewAnnotation(
              id: 'x',
              time: InterchangeTime.zero,
              frameRate: rate,
              author: 'Ada',
              body: '',
            ),
          ),
      throwsUnsupportedError,
    );
    store.update('ann-imm', body: 'Hold longer');
    expect(added.body, 'Hold');
    expect(store.get('ann-imm')!.body, 'Hold longer');
  });

  test('SMPTE drop-frame anchors parse and format consistently', () {
    final store = ReviewAnnotationStore(defaultFrameRate: FrameRate.ntsc2997Drop);
    final annotation = store.add(
      timecode: '00:01:00;02',
      author: 'Carol',
      body: 'Drop-frame check',
    );
    expect(annotation.frameRate.dropFrame, isTrue);
    expect(annotation.timecode, '00:01:00;02');
    expect(
      annotation.frameNumber,
      FrameRate.ntsc2997Drop.parseTimecode('00:01:00;02'),
    );
    final again = ReviewAnnotationStore(
      defaultFrameRate: FrameRate.ntsc2997Drop,
    );
    expect(again.importMarkdown(store.exportMarkdown()).ok, isTrue);
    expect(again.list().single.timecode, '00:01:00;02');
  });

  test('auto ids skip collisions and merge import can keep existing notes', () {
    final store = ReviewAnnotationStore(defaultFrameRate: rate);
    store.add(id: 'ann-1', frames: 0, author: 'Ada', body: 'first');
    expect(store.add(frames: 1, author: 'Ada', body: 'second').id, 'ann-2');
    final other = ReviewAnnotationStore(defaultFrameRate: rate);
    other.add(id: 'ann-3', frames: 3, author: 'Bea', body: 'third');
    final merged = store.importJson(other.exportJson(), replace: false);
    expect(merged.ok, isTrue);
    expect(store.list().map((a) => a.id), ['ann-1', 'ann-2', 'ann-3']);
  });
}
