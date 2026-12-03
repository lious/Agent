import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

Matcher throwsCode(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

TimedWord w(String text, int start, int end) =>
    TimedWord(text: text, startMs: start, endMs: end);

WordTimedCaption cue({
  required String id,
  required int startMs,
  required int endMs,
  List<TimedWord> words = const [],
  String language = 'en',
  String? text,
}) => WordTimedCaption(
  id: id,
  startMs: startMs,
  endMs: endMs,
  language: language,
  text: text,
  words: words,
);

/// "Hello world, this is a test" across two cues.
///
/// cue a: Hello[0,400) world[400,800) ,[800,900)
/// cue b: this[1000,1400) is[1400,1600) a[1600,1800) test[1800,2200)
List<WordTimedCaption> sampleTrack() => [
  cue(
    id: 'a',
    startMs: 0,
    endMs: 900,
    words: [w('Hello ', 0, 400), w('world', 400, 800), w(', ', 800, 900)],
  ),
  cue(
    id: 'b',
    startMs: 1000,
    endMs: 2200,
    words: [
      w('this ', 1000, 1400),
      w('is ', 1400, 1600),
      w('a ', 1600, 1800),
      w('test', 1800, 2200),
    ],
  ),
];

void main() {
  const engine = TextBasedEditEngine();

  test('deletes a single word and ripples later timestamps', () {
    final result = engine.deleteWords(
      captions: sampleTrack(),
      selection: [WordDeletionSpec.index(captionId: 'a', wordIndex: 1)],
    );
    expect(result.status, TextBasedEditStatus.applied);
    expect(result.isDegraded, isFalse);
    expect(result.intervals, [
      const RippleDeleteInterval(startMs: 400, endMs: 800),
    ]);
    expect(result.totalDeletedMs, 400);
    expect(result.deletedWordIds, ['a:1']);
    expect(result.captions, hasLength(2));
    expect(result.captions[0].id, 'a');
    expect(result.captions[0].text, 'Hello , ');
    expect(result.captions[0].words.map((word) => word.text), ['Hello ', ', ']);
    expect(result.captions[0].words[0].startMs, 0);
    expect(result.captions[0].words[0].endMs, 400);
    expect(result.captions[0].words[1].startMs, 400);
    expect(result.captions[0].words[1].endMs, 500);
    expect(result.captions[0].startMs, 0);
    expect(result.captions[0].endMs, 500);
    expect(result.captions[1].startMs, 600);
    expect(result.captions[1].endMs, 1800);
    expect(result.captions[1].words.first.startMs, 600);
    expect(result.captions[1].words.last.endMs, 1800);
    expect(result.canonicalHash, isNot(textEditCanonicalHash(sampleTrack())));
  });

  test('deletes non-contiguous ranges as separate ripple intervals', () {
    final result = engine.deleteWords(
      captions: sampleTrack(),
      selection: [
        WordDeletionSpec.index(captionId: 'a', wordIndex: 0),
        WordDeletionSpec.index(captionId: 'b', wordIndex: 1),
      ],
    );
    expect(result.intervals, [
      const RippleDeleteInterval(startMs: 0, endMs: 400),
      const RippleDeleteInterval(startMs: 1400, endMs: 1600),
    ]);
    expect(result.totalDeletedMs, 600);
    expect(result.captions[0].text, 'world, ');
    expect(result.captions[0].startMs, 0);
    expect(result.captions[0].endMs, 500);
    expect(result.captions[0].words.first.startMs, 0);
    expect(result.captions[0].words.first.endMs, 400);
    expect(result.captions[0].words.last.startMs, 400);
    expect(result.captions[0].words.last.endMs, 500);
    expect(result.captions[1].text, 'this a test');
    expect(result.captions[1].startMs, 600);
    expect(result.captions[1].endMs, 1600);
    expect(
      result.captions[1].words.map((word) => [word.startMs, word.endMs]),
      [
        [600, 1000],
        [1000, 1200],
        [1200, 1600],
      ],
    );
  });

  test('merges adjacent and overlapping selections, including duplicates', () {
    final result = engine.deleteWords(
      captions: sampleTrack(),
      selection: [
        WordDeletionSpec.index(captionId: 'b', wordIndex: 2),
        WordDeletionSpec.range(captionId: 'b', startIndex: 2, endIndex: 1),
        WordDeletionSpec.wordId('b:1'),
        WordDeletionSpec.globalIndex(4), // b:1 again
        WordDeletionSpec.index(captionId: 'b', wordIndex: 1),
      ],
    );
    expect(result.deletedWordIds, ['b:1', 'b:2']);
    expect(result.intervals, [
      const RippleDeleteInterval(startMs: 1400, endMs: 1800),
    ]);
    expect(result.totalDeletedMs, 400);
    expect(result.captions[1].text, 'this test');
    expect(result.captions[1].words.map((word) => [word.startMs, word.endMs]), [
      [1000, 1400],
      [1400, 1800],
    ]);
  });

  test('merges a gapped pair when the adjacent tolerance covers the hole', () {
    final captions = [
      cue(
        id: 'a',
        startMs: 0,
        endMs: 500,
        words: [w('one ', 0, 100), w('two ', 200, 300), w('three', 400, 500)],
      ),
    ];
    final tight = engine.deleteWords(
      captions: captions,
      selection: [
        WordDeletionSpec.index(captionId: 'a', wordIndex: 0),
        WordDeletionSpec.index(captionId: 'a', wordIndex: 2),
      ],
    );
    expect(tight.intervals, [
      const RippleDeleteInterval(startMs: 0, endMs: 100),
      const RippleDeleteInterval(startMs: 400, endMs: 500),
    ]);
    final absorbed = engine.deleteWords(
      captions: captions,
      selection: [
        WordDeletionSpec.index(captionId: 'a', wordIndex: 0),
        WordDeletionSpec.index(captionId: 'a', wordIndex: 2),
      ],
      adjacentMergeToleranceMs: 300,
    );
    expect(absorbed.intervals, [
      const RippleDeleteInterval(startMs: 0, endMs: 500),
    ]);
    expect(absorbed.totalDeletedMs, 500);
    expect(absorbed.captions, isEmpty);
  });

  test('merges consecutive words that cross a cue boundary', () {
    final result = engine.deleteWords(
      captions: sampleTrack(),
      selection: [
        WordDeletionSpec.index(captionId: 'a', wordIndex: 2),
        WordDeletionSpec.index(captionId: 'b', wordIndex: 0),
      ],
      adjacentMergeToleranceMs: 100,
    );
    expect(result.intervals, [
      const RippleDeleteInterval(startMs: 800, endMs: 1400),
    ]);
    expect(result.totalDeletedMs, 600);
    expect(result.captions.map((c) => c.id), ['a', 'b']);
    expect(result.captions[0].text, 'Hello world');
    expect(result.captions[0].endMs, 800);
    expect(result.captions[1].startMs, 800);
    expect(result.captions[1].text, 'is a test');
    expect(result.captions[1].words.first.startMs, 800);
  });

  test('deleting every word drops all cues and reports one merged interval', () {
    final result = engine.deleteWords(
      captions: sampleTrack(),
      selection: [
        WordDeletionSpec.range(captionId: 'a', startIndex: 0, endIndex: 2),
        WordDeletionSpec.range(captionId: 'b', startIndex: 0, endIndex: 3),
      ],
      adjacentMergeToleranceMs: 100,
    );
    expect(result.captions, isEmpty);
    expect(result.intervals, [
      const RippleDeleteInterval(startMs: 0, endMs: 2200),
    ]);
    expect(result.totalDeletedMs, 2200);
  });

  test('an empty selection is a no-op with an unchanged hash', () {
    final original = sampleTrack();
    final result = engine.deleteWords(captions: original, selection: const []);
    expect(result.status, TextBasedEditStatus.noOp);
    expect(result.intervals, isEmpty);
    expect(result.totalDeletedMs, 0);
    expect(result.canonicalHash, textEditCanonicalHash(original));
    expect(result.canonicalJson, textEditCanonicalJson(original));
    expect(result.captions, hasLength(2));
    expect(engine.undo(result).canonicalHash, result.canonicalHash);
  });

  test('undo restores captions, timestamps, and canonical bytes exactly', () {
    final original = sampleTrack();
    final beforeHash = textEditCanonicalHash(original);
    final beforeJson = textEditCanonicalJson(original);
    final edited = engine.deleteWords(
      captions: original,
      selection: [
        WordDeletionSpec.range(captionId: 'a', startIndex: 1, endIndex: 2),
        WordDeletionSpec.globalIndex(4),
      ],
    );
    expect(edited.status, TextBasedEditStatus.applied);
    expect(edited.canonicalHash, isNot(beforeHash));
    expect(edited.canonicalJson, isNot(beforeJson));

    final undone = engine.undo(edited);
    expect(undone.status, TextBasedEditStatus.applied);
    expect(undone.canonicalHash, beforeHash);
    expect(undone.canonicalJson, beforeJson);
    expect(undone.captions, hasLength(original.length));
    for (var i = 0; i < original.length; i++) {
      final restored = undone.captions[i];
      final source = original[i];
      expect(restored.id, source.id);
      expect(restored.text, source.text);
      expect(restored.language, source.language);
      expect(restored.startMs, source.startMs);
      expect(restored.endMs, source.endMs);
      expect(restored.words, hasLength(source.words.length));
      for (var j = 0; j < source.words.length; j++) {
        expect(restored.words[j].text, source.words[j].text);
        expect(restored.words[j].startMs, source.words[j].startMs);
        expect(restored.words[j].endMs, source.words[j].endMs);
        expect(restored.words[j].index, source.words[j].index);
      }
    }

    final redone = engine.undo(undone);
    expect(redone.canonicalHash, edited.canonicalHash);
    expect(redone.canonicalJson, edited.canonicalJson);
    expect(redone.intervals, edited.intervals);
    expect(redone.totalDeletedMs, edited.totalDeletedMs);
  });

  test('null captions degrade without inventing timestamps', () {
    final result = engine.deleteWords(
      captions: null,
      selection: [WordDeletionSpec.globalIndex(0)],
    );
    expect(result.status, TextBasedEditStatus.degraded);
    expect(result.degradeReason, TextBasedEditDegradeReason.missingCaptions);
    expect(result.degradeCode, TextBasedEditCodes.noCaptions);
    expect(result.degradeMessage, contains('will not be invented'));
    expect(result.intervals, isEmpty);
    expect(result.captions, isEmpty);
    expect(result.totalDeletedMs, 0);
    expect(engine.undo(result), same(result));
  });

  test('an empty caption list degrades with a stable code', () {
    final result = engine.deleteWords(
      captions: const [],
      selection: const [],
    );
    expect(result.status, TextBasedEditStatus.degraded);
    expect(result.degradeReason, TextBasedEditDegradeReason.emptyCaptions);
    expect(result.degradeCode, TextBasedEditCodes.emptyCaptions);
    expect(result.intervals, isEmpty);
    expect(result.canonicalHash, textEditCanonicalHash(const []));
  });

  test('plain-text cues without word timings degrade and stay untouched', () {
    final captions = [
      cue(id: 'plain', startMs: 0, endMs: 1000, words: const [], text: 'hello'),
    ];
    final result = engine.deleteWords(
      captions: captions,
      selection: [WordDeletionSpec.index(captionId: 'plain', wordIndex: 0)],
    );
    expect(result.status, TextBasedEditStatus.degraded);
    expect(result.degradeReason, TextBasedEditDegradeReason.noWordTimestamps);
    expect(result.degradeCode, TextBasedEditCodes.noWordTimestamps);
    expect(result.degradeMessage, contains('will not be invented or guessed'));
    expect(result.intervals, isEmpty);
    expect(result.captions.single.text, 'hello');
    expect(result.captions.single.startMs, 0);
    expect(result.captions.single.endMs, 1000);
    expect(result.captions.single.words, isEmpty);
    expect(result.canonicalHash, textEditCanonicalHash(captions));
  });

  test('a mixed worded and wordless track still edits and remaps the wordless cue', () {
    final captions = [
      cue(id: 'spoken', startMs: 0, endMs: 400, words: [w('Hi ', 0, 200), w('there', 200, 400)]),
      cue(id: 'plain', startMs: 500, endMs: 900, words: const [], text: 'title'),
    ];
    final result = engine.deleteWords(
      captions: captions,
      selection: [WordDeletionSpec.wordId('spoken:0')],
    );
    expect(result.status, TextBasedEditStatus.applied);
    expect(result.intervals, [
      const RippleDeleteInterval(startMs: 0, endMs: 200),
    ]);
    expect(result.captions[0].text, 'there');
    expect(result.captions[0].startMs, 0);
    expect(result.captions[0].endMs, 200);
    expect(result.captions[1].id, 'plain');
    expect(result.captions[1].text, 'title');
    expect(result.captions[1].words, isEmpty);
    expect(result.captions[1].startMs, 300);
    expect(result.captions[1].endMs, 700);
  });

  test('a wordless cue fully covered by a cut is dropped', () {
    final captions = [
      cue(id: 'spoken', startMs: 0, endMs: 800, words: [w('keep ', 0, 200), w('cut', 200, 800)]),
      cue(id: 'plain', startMs: 300, endMs: 700, words: const [], text: 'gone'),
    ];
    final result = engine.deleteWords(
      captions: captions,
      selection: [WordDeletionSpec.index(captionId: 'spoken', wordIndex: 1)],
    );
    expect(result.captions.map((c) => c.id), ['spoken']);
    expect(result.captions.single.text, 'keep ');
  });

  test('unknown word ids and out-of-range indexes throw a stable code', () {
    final captions = sampleTrack();
    expect(
      () => engine.deleteWords(
        captions: captions,
        selection: [WordDeletionSpec.index(captionId: 'missing', wordIndex: 0)],
      ),
      throwsCode(TextBasedEditCodes.wordNotFound),
    );
    expect(
      () => engine.deleteWords(
        captions: captions,
        selection: [WordDeletionSpec.index(captionId: 'a', wordIndex: 9)],
      ),
      throwsCode(TextBasedEditCodes.wordNotFound),
    );
    expect(
      () => engine.deleteWords(
        captions: captions,
        selection: [WordDeletionSpec.wordId('not-a-word')],
      ),
      throwsCode(TextBasedEditCodes.wordNotFound),
    );
    expect(
      () => engine.deleteWords(
        captions: captions,
        selection: [WordDeletionSpec.globalIndex(99)],
      ),
      throwsCode(TextBasedEditCodes.wordNotFound),
    );
  });

  test('duplicate caption ids and a negative merge tolerance are rejected', () {
    final captions = [
      cue(id: 'a', startMs: 0, endMs: 100, words: [w('x', 0, 100)]),
      cue(id: 'a', startMs: 100, endMs: 200, words: [w('y', 100, 200)]),
    ];
    expect(
      () => engine.deleteWords(
        captions: captions,
        selection: [WordDeletionSpec.index(captionId: 'a', wordIndex: 0)],
      ),
      throwsCode(TextBasedEditCodes.duplicateCaptionId),
    );
    expect(
      () => engine.deleteWords(
        captions: sampleTrack(),
        selection: const [],
        adjacentMergeToleranceMs: -1,
      ),
      throwsCode(TextBasedEditCodes.toleranceInvalid),
    );
  });

  test('deleting an instant word removes it without emitting a cut', () {
    final captions = [
      cue(
        id: 'a',
        startMs: 0,
        endMs: 300,
        words: [w('tick', 0, 0), w('tock', 100, 300)],
      ),
    ];
    final result = engine.deleteWords(
      captions: captions,
      selection: [WordDeletionSpec.index(captionId: 'a', wordIndex: 0)],
    );
    expect(result.status, TextBasedEditStatus.applied);
    expect(result.intervals, isEmpty);
    expect(result.totalDeletedMs, 0);
    expect(result.captions.single.text, 'tock');
    expect(result.captions.single.words.single.startMs, 100);
  });

  test('accepts a clip-level binding and remaps remaining cue indexes', () {
    final binding = WordLevelCaptionBinding(
      clipId: 'clip-1',
      trackId: 'subs',
      captions: sampleTrack(),
    );
    final result = engine.deleteWords(
      binding: binding,
      selection: [WordDeletionSpec.globalIndex(0)],
    );
    expect(result.isApplied, isTrue);
    expect(result.captions[0].words.first.index, 0);
    expect(result.captions[0].text, 'world, ');
  });

  test('remapTimestamp clamps interior points and shifts completed cuts', () {
    const intervals = [
      RippleDeleteInterval(startMs: 100, endMs: 200),
      RippleDeleteInterval(startMs: 400, endMs: 500),
    ];
    expect(TextBasedEditEngine.remapTimestamp(50, intervals), 50);
    expect(TextBasedEditEngine.remapTimestamp(100, intervals), 100);
    expect(TextBasedEditEngine.remapTimestamp(150, intervals), 100);
    expect(TextBasedEditEngine.remapTimestamp(200, intervals), 100);
    expect(TextBasedEditEngine.remapTimestamp(350, intervals), 250);
    expect(TextBasedEditEngine.remapTimestamp(500, intervals), 300);
    expect(TextBasedEditEngine.remapTimestamp(600, intervals), 400);
  });
}
