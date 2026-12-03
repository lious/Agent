import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

WordTimedCaption sample({
  List<TimedWord>? words,
  int startMs = 0,
  int endMs = 1000,
  String? text,
}) => WordTimedCaption(
  id: 'c1',
  startMs: startMs,
  endMs: endMs,
  text: text,
  words: words ??
      [
        TimedWord(text: 'Hello ', startMs: 0, endMs: 400),
        TimedWord(text: 'world', startMs: 400, endMs: 1000),
      ],
);

void main() {
  const evaluator = DynamicCaptionEvaluator();

  test('sorts unsorted words and clamps a negative duration to instant', () {
    final caption = WordTimedCaption(
      id: 'c1',
      startMs: 0,
      endMs: 1000,
      words: [
        TimedWord(text: 'two', startMs: 400, endMs: 800),
        TimedWord(text: 'one', startMs: 0, endMs: -20),
        TimedWord(text: 'three', startMs: 800, endMs: 1000),
      ],
    );
    expect(caption.words.map((w) => w.text), ['one', 'two', 'three']);
    expect(caption.words.first.durationMs, 0);
    expect(caption.words.first.isInstant, isTrue);
    expect(caption.text, 'twoonethree');
  });

  test('empty word list has no active word and uses sentence progress', () {
    final caption = sample(words: const [], text: 'plain');
    final before = evaluator.evaluate(caption, -10);
    final mid = evaluator.evaluate(caption, 250);
    final after = evaluator.evaluate(caption, 1000);
    expect(before.region, PlayheadRegion.beforeCue);
    expect(before.activeWordIndex, isNull);
    expect(before.sentenceProgress, 0);
    expect(before.karaokeProgress, 0);
    expect(mid.region, PlayheadRegion.inGap);
    expect(mid.sentenceProgress, 0.25);
    expect(mid.karaokeProgress, 0.25);
    expect(after.region, PlayheadRegion.afterCue);
    expect(after.sentenceProgress, 1);
    expect(after.completedWords, isEmpty);
    expect(after.upcomingWords, isEmpty);
  });

  test('locates the active word, gaps, and completed/upcoming sets', () {
    final caption = sample();
    expect(evaluator.evaluate(caption, -1).region, PlayheadRegion.beforeCue);
    expect(evaluator.evaluate(caption, -1).upcomingWords, hasLength(2));

    final first = evaluator.evaluate(caption, 0);
    expect(first.region, PlayheadRegion.inWord);
    expect(first.activeWordIndex, 0);
    expect(first.activeWord?.text, 'Hello ');
    expect(first.activeWordProgress, 0);
    expect(first.wordStates, [
      WordPlaybackState.active,
      WordPlaybackState.upcoming,
    ]);

    final midFirst = evaluator.evaluate(caption, 200);
    expect(midFirst.activeWordIndex, 0);
    expect(midFirst.activeWordProgress, closeTo(0.5, 1e-12));
    expect(midFirst.sentenceProgress, closeTo(0.2, 1e-12));

    final second = evaluator.evaluate(caption, 400);
    expect(second.activeWordIndex, 1);
    expect(second.activeWord?.text, 'world');
    expect(second.activeWordProgress, 0);
    expect(second.completedWords.map((w) => w.text), ['Hello ']);

    final end = evaluator.evaluate(caption, 1000);
    expect(end.region, PlayheadRegion.afterCue);
    expect(end.activeWordIndex, isNull);
    expect(end.sentenceProgress, 1);
    expect(end.karaokeProgress, 1);
    expect(end.completedWords, hasLength(2));
  });

  test('a mid-cue gap has no active word and keeps sentence progress', () {
    final caption = WordTimedCaption(
      id: 'c1',
      startMs: 0,
      endMs: 1000,
      words: [
        TimedWord(text: 'A', startMs: 0, endMs: 200),
        TimedWord(text: 'B', startMs: 800, endMs: 1000),
      ],
    );
    final gap = evaluator.evaluate(caption, 500);
    expect(gap.region, PlayheadRegion.inGap);
    expect(gap.activeWordIndex, isNull);
    expect(gap.activeWordProgress, 0);
    expect(gap.sentenceProgress, 0.5);
    expect(gap.completedWords.map((w) => w.text), ['A']);
    expect(gap.upcomingWords.map((w) => w.text), ['B']);
  });

  test('zero-duration words are active only at their start instant', () {
    final caption = WordTimedCaption(
      id: 'c1',
      startMs: 0,
      endMs: 500,
      words: [
        TimedWord(text: 'tick', startMs: 200, endMs: 200),
        TimedWord(text: 'tock', startMs: 400, endMs: 500),
      ],
    );
    expect(evaluator.evaluate(caption, 199).activeWordIndex, isNull);
    final at = evaluator.evaluate(caption, 200);
    expect(at.activeWordIndex, 0);
    expect(at.activeWordProgress, 1);
    expect(evaluator.evaluate(caption, 201).wordStates.first, WordPlaybackState.completed);
  });

  test('later-starting word wins a slight overlap', () {
    final caption = WordTimedCaption(
      id: 'c1',
      startMs: 0,
      endMs: 1000,
      words: [
        TimedWord(text: 'left', startMs: 0, endMs: 400),
        TimedWord(text: 'right', startMs: 350, endMs: 800),
      ],
    );
    expect(evaluator.evaluate(caption, 349).activeWord?.text, 'left');
    expect(evaluator.evaluate(caption, 350).activeWord?.text, 'right');
    expect(evaluator.evaluate(caption, 399).activeWord?.text, 'right');
  });

  test('karaoke progress is duration-weighted across words', () {
    final caption = WordTimedCaption(
      id: 'c1',
      startMs: 0,
      endMs: 1000,
      words: [
        TimedWord(text: 'A', startMs: 0, endMs: 250),
        TimedWord(text: 'B', startMs: 250, endMs: 1000),
      ],
    );
    // Halfway through the first (shorter) word: 125 / (250+750) = 0.125
    expect(evaluator.evaluate(caption, 125).karaokeProgress, closeTo(0.125, 1e-12));
    // Start of second word: 250/1000 = 0.25
    expect(evaluator.evaluate(caption, 250).karaokeProgress, closeTo(0.25, 1e-12));
    // Mid second word: (250 + 375) / 1000 = 0.625
    expect(evaluator.evaluate(caption, 625).karaokeProgress, closeTo(0.625, 1e-12));
    expect(evaluator.evaluate(caption, 0).karaokeProgress, 0);
    expect(evaluator.evaluate(caption, 1000).karaokeProgress, 1);
    expect(evaluator.evaluate(caption, 2000).karaokeProgress, 1);
  });

  test('WCAG contrast 4.5:1 passes and fails with standard relative luminance', () {
    final pass = CaptionContrast.evaluate(
      CaptionRgb.fromHex('#767676'),
      const CaptionRgb.white(),
    );
    final fail = CaptionContrast.evaluate(
      CaptionRgb.fromHex('#777777'),
      const CaptionRgb.white(),
    );
    final blackOnWhite = CaptionContrast.evaluate(
      const CaptionRgb.black(),
      const CaptionRgb.white(),
    );
    expect(blackOnWhite.ratio, closeTo(21.0, 1e-12));
    expect(blackOnWhite.passes, isTrue);
    expect(pass.ratio, closeTo(4.542224959605253, 1e-12));
    expect(pass.passes, isTrue);
    expect(fail.ratio, closeTo(4.478089453577214, 1e-12));
    expect(fail.passes, isFalse);
  });

  test('highlight template binding reports structured contrast results', () {
    final ok = CaptionHighlightStyle.karaoke.bind();
    expect(ok.meetsContrast45, isTrue);
    expect(ok.contrast.ratio, closeTo(21.0, 1e-12));
    expect(ok.style.scale, 1.15);
    expect(ok.style.strokeWidth, 2);
    expect(ok.style.backgroundBox, isTrue);

    final pale = const CaptionHighlightStyle(
      foregroundColor: CaptionRgb(0x77, 0x77, 0x77),
      backgroundColor: CaptionRgb.white(),
      backgroundBox: true,
    ).bind();
    expect(pale.meetsContrast45, isFalse);

    final plate = const CaptionHighlightStyle(
      foregroundColor: CaptionRgb.white(),
      backgroundBox: false,
      plateColor: CaptionRgb.black(),
    ).bind();
    expect(plate.meetsContrast45, isTrue);

    expect(
      () => const CaptionHighlightStyle(scale: 0).bind(),
      code('HIGHLIGHT_STYLE_INVALID'),
    );
  });

  test('evaluator attaches the bound highlight style to every playhead frame', () {
    final frame = const DynamicCaptionEvaluator(
      style: CaptionHighlightStyle.karaoke,
    ).evaluate(sample(), 100);
    expect(frame.highlight.meetsContrast45, isTrue);
    expect(frame.highlight.style.foregroundColor, const CaptionRgb.white());
  });

  test('rejects empty-duration cues, bad language, and null bytes', () {
    expect(
      () => WordTimedCaption(id: 'c1', startMs: 10, endMs: 10, text: 'x'),
      code('WORD_TIMED_CAPTION_INVALID'),
    );
    expect(
      () => WordTimedCaption(id: 'c1', startMs: 0, endMs: 10, text: 'x', language: '1'),
      code('WORD_TIMED_CAPTION_INVALID'),
    );
    expect(
      () => TimedWord(text: 'bad\u0000', startMs: 0, endMs: 10),
      code('TIMED_WORD_INVALID'),
    );
  });
}
