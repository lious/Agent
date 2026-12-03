import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

BilingualSubtitleCue cue({
  String id = 'c1',
  int start = 0,
  int end = 1000,
  String primary = '你好',
  String secondary = 'Hello',
  String primaryLanguage = 'zh',
  String secondaryLanguage = 'en',
  CaptionDirection primaryDirection = CaptionDirection.auto,
  CaptionDirection secondaryDirection = CaptionDirection.auto,
  WordTimedCaption? primaryWords,
}) => BilingualSubtitleCue(
  id: id,
  startMs: start,
  endMs: end,
  primaryText: primary,
  secondaryText: secondary,
  primaryLanguage: primaryLanguage,
  secondaryLanguage: secondaryLanguage,
  primaryDirection: primaryDirection,
  secondaryDirection: secondaryDirection,
  primaryWords: primaryWords,
);

void main() {
  test('pairs primary and secondary languages on a non-overlapping track', () {
    final track = BilingualSubtitleTrack(
      primaryLanguage: 'zh',
      secondaryLanguage: 'en',
      cues: [
        cue(id: 'c2', start: 1200, end: 2000, primary: '再见', secondary: 'Bye'),
        cue(id: 'c1'),
      ],
    );
    expect(track.cues.map((c) => c.id), ['c1', 'c2']);
    expect(track.primaryLanguage, 'zh');
    expect(track.secondaryLanguage, 'en');
    expect(track.cues.first.resolvedPrimaryDirection, CaptionDirection.ltr);
    expect(track.cues.first.resolvedSecondaryDirection, CaptionDirection.ltr);
  });

  test('refuses overlapping cues, mixed languages, and duplicate ids', () {
    expect(
      () => BilingualSubtitleTrack(
        primaryLanguage: 'zh',
        secondaryLanguage: 'en',
        cues: [cue(id: 'a', start: 0, end: 1000), cue(id: 'b', start: 999, end: 1500)],
      ),
      code('CAPTION_OVERLAP'),
    );
    expect(
      () => BilingualSubtitleTrack(
        primaryLanguage: 'zh',
        secondaryLanguage: 'en',
        cues: [
          cue(id: 'a'),
          cue(id: 'b', start: 1000, end: 2000, primaryLanguage: 'ja'),
        ],
      ),
      code('BILINGUAL_TRACK_INVALID'),
    );
    expect(
      () => BilingualSubtitleTrack(
        primaryLanguage: 'zh',
        secondaryLanguage: 'en',
        cues: [cue(id: 'a'), cue(id: 'a', start: 1000, end: 2000)],
      ),
      code('DUPLICATE_ID'),
    );
  });

  test('can bind word-level timings to the primary line', () {
    final words = WordTimedCaption(
      id: 'c1',
      startMs: 0,
      endMs: 1000,
      language: 'zh',
      words: [
        TimedWord(text: '你', startMs: 0, endMs: 400),
        TimedWord(text: '好', startMs: 400, endMs: 1000),
      ],
    );
    final paired = cue(primary: '你好', primaryWords: words);
    expect(paired.primaryWords!.words, hasLength(2));
    expect(
      () => cue(
        primaryWords: WordTimedCaption(
          id: 'other',
          startMs: 0,
          endMs: 500,
          text: '你好',
        ),
      ),
      code('BILINGUAL_CUE_INVALID'),
    );
  });

  test('resolves Hebrew and Arabic language codes as RTL', () {
    final hebrew = cue(
      primary: 'שלום',
      primaryLanguage: 'he-IL',
      secondary: 'Hello',
      secondaryLanguage: 'en',
    );
    expect(hebrew.resolvedPrimaryDirection, CaptionDirection.rtl);
    expect(hebrew.resolvedSecondaryDirection, CaptionDirection.ltr);
    expect(hebrew.isolatedPrimaryText, contains(BidiIsolates.rli));
    expect(hebrew.isolatedPrimaryText, endsWith(BidiIsolates.pdi));
    expect(hebrew.isolatedSecondaryText, contains(BidiIsolates.lri));
  });

  test('isolates mixed RTL and LTR runs so punctuation does not scramble', () {
    final mixed = BidiIsolates.wrapRuns('Hello, مرحبا!');
    expect(mixed, startsWith(BidiIsolates.lri));
    expect(mixed, contains(BidiIsolates.rli));
    expect(mixed, contains('Hello, '));
    expect(mixed, contains('مرحبا!'));
    expect(BidiIsolates.strip(mixed), 'Hello, مرحبا!');
    final forced = BidiIsolates.wrap('שלום', CaptionDirection.rtl);
    expect(forced, '${BidiIsolates.rli}שלום${BidiIsolates.pdi}');
  });

  test('places primary below secondary inside the vertical safe area', () {
    final result = const BilingualSafeAreaLayout().layout(
      const BilingualLayoutRequest(
        playResX: 1920,
        playResY: 1080,
        safeAreaInsets: [0.1, 0.1, 0.1, 0.1],
        primaryFontSize: 48,
        secondaryToPrimaryRatio: 0.75,
        lineHeight: 1.25,
        gapPx: 12,
      ),
    );
    expect(result.overlaps, isFalse);
    expect(result.withinSafeArea, isTrue);
    expect(result.compressed, isFalse);
    expect(result.primaryFontSize, 48);
    expect(result.secondaryFontSize, closeTo(36, 1e-12));
    expect(result.primaryBox.bottom, closeTo(result.safeArea.bottom, 1e-9));
    expect(result.secondaryBox.bottom, lessThanOrEqualTo(result.primaryBox.top));
    expect(result.primaryBox.height, closeTo(48 * 1.25, 1e-9));
    expect(result.secondaryBox.height, closeTo(36 * 1.25, 1e-9));
    expect(result.primaryBox.left, result.safeArea.left);
    expect(result.primaryBox.right, result.safeArea.right);
  });

  test('compresses typography instead of overflowing or overlapping', () {
    final result = const BilingualSafeAreaLayout().layout(
      const BilingualLayoutRequest(
        playResX: 1920,
        playResY: 1080,
        safeAreaInsets: [0.05, 0.45, 0.05, 0.45],
        primaryFontSize: 80,
        secondaryToPrimaryRatio: 1,
        lineHeight: 1.5,
        gapPx: 40,
        minGapPx: 2,
        primaryLineCount: 2,
        secondaryLineCount: 2,
      ),
    );
    expect(result.compressed, isTrue);
    expect(result.overlaps, isFalse);
    expect(result.withinSafeArea, isTrue);
    expect(result.warnings, contains('BILINGUAL_LAYOUT_COMPRESSED'));
    expect(result.primaryBox.top, greaterThanOrEqualTo(result.safeArea.top - 1e-9));
    expect(result.secondaryFontSize, lessThan(80));
  });

  test('clamps an extreme stack and still stays inside the safe area', () {
    final result = const BilingualSafeAreaLayout().layout(
      const BilingualLayoutRequest(
        playResX: 1000,
        playResY: 1000,
        safeAreaInsets: [0.1, 0.48, 0.1, 0.48],
        primaryFontSize: 200,
        secondaryToPrimaryRatio: 1,
        lineHeight: 2,
        gapPx: 20,
        minGapPx: 1,
        primaryLineCount: 3,
        secondaryLineCount: 3,
      ),
    );
    expect(result.clamped, isTrue);
    expect(result.warnings, contains('BILINGUAL_LAYOUT_CLAMPED'));
    expect(result.overlaps, isFalse);
    expect(result.withinSafeArea, isTrue);
    expect(result.scale, lessThan(0.5));
  });

  test('supports stacking the secondary line below the primary', () {
    final result = const BilingualSafeAreaLayout().layout(
      const BilingualLayoutRequest(
        playResX: 1920,
        playResY: 1080,
        safeAreaInsets: [0.1, 0.1, 0.1, 0.1],
        primaryFontSize: 40,
        stack: BilingualStack.secondaryBelow,
      ),
    );
    expect(result.secondaryBox.bottom, closeTo(result.safeArea.bottom, 1e-9));
    expect(result.primaryBox.bottom, lessThanOrEqualTo(result.secondaryBox.top));
  });

  test('rejects invalid safe-area insets and non-positive typography', () {
    expect(
      () => const BilingualSafeAreaLayout().layout(
        const BilingualLayoutRequest(
          playResX: 1920,
          playResY: 1080,
          safeAreaInsets: [0.6, 0.1, 0.6, 0.1],
          primaryFontSize: 48,
        ),
      ),
      code('BILINGUAL_LAYOUT_INVALID'),
    );
    expect(
      () => const BilingualSafeAreaLayout().layout(
        const BilingualLayoutRequest(
          playResX: 1920,
          playResY: 1080,
          safeAreaInsets: [0.1, 0.1, 0.1, 0.1],
          primaryFontSize: 0,
        ),
      ),
      code('BILINGUAL_LAYOUT_INVALID'),
    );
  });
}
