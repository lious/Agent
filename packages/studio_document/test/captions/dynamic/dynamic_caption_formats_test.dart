import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

AssFontLayoutPolicy policy() => AssFontLayoutPolicy(
  requestedFontFamily: 'StudioTestSans',
  availableFontFamilies: const {'StudioTestSans', 'StudioTestNoto'},
  fallbackFontFamilies: const ['StudioTestNoto'],
);

WordTimedCaption helloWords() => WordTimedCaption(
  id: 'c1',
  startMs: 0,
  endMs: 1000,
  language: 'en',
  words: [
    TimedWord(text: 'Hello ', startMs: 0, endMs: 400),
    TimedWord(text: 'world', startMs: 400, endMs: 1000),
  ],
);

BilingualSubtitleTrack bilingual({WordTimedCaption? words}) =>
    BilingualSubtitleTrack(
      primaryLanguage: 'zh',
      secondaryLanguage: 'en',
      cues: [
        BilingualSubtitleCue(
          id: 'c1',
          startMs: 0,
          endMs: 1000,
          primaryText: '你好',
          secondaryText: 'Hello',
          primaryLanguage: 'zh',
          secondaryLanguage: 'en',
          primaryWords:
              words ??
              WordTimedCaption(
                id: 'c1',
                startMs: 0,
                endMs: 1000,
                language: 'zh',
                words: [
                  TimedWord(text: '你', startMs: 0, endMs: 400),
                  TimedWord(text: '好', startMs: 400, endMs: 1000),
                ],
              ),
        ),
        BilingualSubtitleCue(
          id: 'c2',
          startMs: 1200,
          endMs: 2000,
          primaryText: '再见',
          secondaryText: 'Goodbye',
          primaryLanguage: 'zh',
          secondaryLanguage: 'en',
        ),
      ],
    );

void main() {
  test('exports bilingual SRT and VTT with two-line structure and roundtrips', () {
    final track = bilingual();
    final srt = DynamicCaptionFormats.exportBilingual(track, CaptionFormat.srt);
    final vtt = DynamicCaptionFormats.exportBilingual(track, CaptionFormat.vtt);
    expect(srt.text, contains('00:00:00,000 --> 00:00:01,000'));
    expect(srt.text, contains('你好\nHello'));
    expect(srt.text, contains('00:00:01,200 --> 00:00:02,000'));
    expect(srt.text, contains('再见\nGoodbye'));
    expect(vtt.text, startsWith('WEBVTT\n'));
    expect(vtt.text, contains('NOTE studio-bilingual primary=zh secondary=en'));
    expect(vtt.text, contains('00:00:00.000 --> 00:00:01.000'));
    expect(vtt.text, contains('你好\nHello'));

    final decodedSrt = DynamicCaptionFormats.decodeBilingual(
      srt.text,
      CaptionFormat.srt,
      primaryLanguage: 'zh',
      secondaryLanguage: 'en',
    );
    final decodedVtt = DynamicCaptionFormats.decodeBilingual(
      vtt.text,
      CaptionFormat.vtt,
    );
    expect(decodedSrt.cues, hasLength(2));
    expect(decodedSrt.cues.first.primaryText, '你好');
    expect(decodedSrt.cues.first.secondaryText, 'Hello');
    expect(decodedSrt.cues.first.startMs, 0);
    expect(decodedSrt.cues.first.endMs, 1000);
    expect(decodedSrt.cues.last.secondaryText, 'Goodbye');
    expect(decodedVtt.primaryLanguage, 'zh');
    expect(decodedVtt.secondaryLanguage, 'en');
    expect(decodedVtt.cues.first.primaryText, '你好');
    expect(decodedVtt.cues.last.startMs, 1200);
    expect(decodedVtt.cues.last.endMs, 2000);
  });

  test('existing SRT/VTT subset encode stays identical for word-timed plain text', () {
    final caption = helloWords();
    final store = CaptionStore([
      CaptionCue(
        caption.id,
        TimeRange(Q.of(caption.startMs, 1000), Q.of(caption.durationMs, 1000)),
        caption.text,
        language: caption.language,
      ),
    ]);
    final expectedSrt = CaptionFormats.encode(store, CaptionFormat.srt);
    final expectedVtt = CaptionFormats.encode(store, CaptionFormat.vtt);
    expect(
      DynamicCaptionFormats.exportWordTimed([caption], CaptionFormat.srt).text,
      expectedSrt,
    );
    expect(
      DynamicCaptionFormats.exportWordTimed([caption], CaptionFormat.vtt).text,
      expectedVtt,
    );
  });

  test('ASS karaoke writes \\k / \\kf tags in centiseconds and aligned totals', () {
    final caption = helloWords();
    final k = DynamicCaptionFormats.exportWordTimed(
      [caption],
      CaptionFormat.ass,
      fontPolicy: policy(),
      karaoke: AssKaraokeMode.k,
    );
    final kf = DynamicCaptionFormats.exportWordTimed(
      [caption],
      CaptionFormat.ass,
      fontPolicy: policy(),
      karaoke: AssKaraokeMode.kf,
    );
    expect(k.text, contains(r'{\k40}Hello {\k60}world'));
    expect(kf.text, contains(r'{\kf40}Hello {\kf60}world'));
    expect(k.text, contains('Dialogue: 0,0:00:00.00,0:00:01.00,Default,,0,0,0,,'));
    // 40cs + 60cs == 100cs cue duration.
    expect(RegExp(r'\\k(\d+)').allMatches(k.text).map((m) => int.parse(m[1]!)).reduce((a, b) => a + b), 100);

    final decoded = DynamicCaptionFormats.decodeWordTimed(k.text, CaptionFormat.ass, language: 'en');
    expect(decoded, hasLength(1));
    expect(decoded.single.text, 'Hello world');
    expect(decoded.single.words.map((w) => w.text), ['Hello ', 'world']);
    expect(decoded.single.words.first.startMs, 0);
    expect(decoded.single.words.first.endMs, 400);
    expect(decoded.single.words.last.startMs, 400);
    expect(decoded.single.words.last.endMs, 1000);

    final decodedKf = DynamicCaptionFormats.decodeWordTimed(kf.text, CaptionFormat.ass);
    expect(decodedKf.single.words.map((w) => w.text), ['Hello ', 'world']);
  });

  test('ASS karaoke falls back to plain text when word timings are missing', () {
    final caption = WordTimedCaption(
      id: 'c1',
      startMs: 0,
      endMs: 1000,
      text: 'plain {text}',
    );
    final exported = DynamicCaptionFormats.exportWordTimed(
      [caption],
      CaptionFormat.ass,
      fontPolicy: policy(),
      karaoke: AssKaraokeMode.kf,
    );
    expect(exported.warnings, contains('CAPTION_KARAOKE_FALLBACK'));
    expect(exported.text, isNot(contains(r'\kf')));
    expect(exported.text, isNot(contains(r'\k')));
    expect(exported.text, contains(r'plain \{text\}'));
  });

  test('existing CaptionFormats.decode still accepts karaoke ASS as the I-010 subset', () {
    final exported = DynamicCaptionFormats.exportWordTimed(
      [helloWords()],
      CaptionFormat.ass,
      fontPolicy: policy(),
      karaoke: AssKaraokeMode.k,
    );
    final decoded = CaptionFormats.decode(
      exported.text,
      CaptionFormat.ass,
      fontPolicy: policy(),
    );
    expect(decoded.warnings, contains('ASS_OVERRIDE_DROPPED'));
    expect(decoded.warnings, isNot(contains('CAPTION_KARAOKE_FALLBACK')));
    expect(decoded.captions.cues.single.text, 'Hello world');
    expect(decoded.captions.cues.single.range.start, Q.of(0));
    expect(decoded.captions.cues.single.range.end, Q.of(1));
  });

  test('bilingual ASS uses two styles and roundtrips with the extended decoder', () {
    final layout = const BilingualSafeAreaLayout().layout(
      const BilingualLayoutRequest(
        playResX: 1920,
        playResY: 1080,
        safeAreaInsets: [0.1, 0.1, 0.1, 0.1],
        primaryFontSize: 48,
        secondaryToPrimaryRatio: 0.75,
      ),
    );
    final exported = DynamicCaptionFormats.exportBilingual(
      bilingual(),
      CaptionFormat.ass,
      fontPolicy: policy(),
      karaoke: AssKaraokeMode.kf,
      layout: layout,
    );
    expect(exported.text, contains('Style: Default,'));
    expect(exported.text, contains('Style: Default-Secondary,'));
    expect(exported.text, contains(r'{\kf40}你{\kf60}好'));
    expect(exported.text, contains('Name, MarginL, MarginR, MarginV, Effect, Text'));
    expect(exported.text, contains(',primary,0,0,0,,'));
    expect(exported.text, contains(',secondary,0,0,0,,'));
    expect(exported.text, contains('Dialogue: 1,'));

    final decoded = DynamicCaptionFormats.decodeBilingual(
      exported.text,
      CaptionFormat.ass,
      primaryLanguage: 'zh',
      secondaryLanguage: 'en',
    );
    expect(decoded.cues, hasLength(2));
    expect(decoded.cues.first.primaryText, '你好');
    expect(decoded.cues.first.secondaryText, 'Hello');
    expect(decoded.cues.first.primaryWords!.words.map((w) => w.text), ['你', '好']);
    expect(decoded.cues.first.primaryWords!.words.first.endMs, 400);
    expect(decoded.cues.last.primaryText, '再见');
    expect(decoded.cues.last.secondaryText, 'Goodbye');
    expect(decoded.cues.last.primaryWords, isNull);
  });

  test('bilingual ASS without word timings does not invent karaoke tags', () {
    final track = BilingualSubtitleTrack(
      primaryLanguage: 'ar',
      secondaryLanguage: 'en',
      cues: [
        BilingualSubtitleCue(
          id: 'c1',
          startMs: 500,
          endMs: 2000,
          primaryText: 'مرحبا',
          secondaryText: 'Hello',
          primaryLanguage: 'ar',
          secondaryLanguage: 'en',
          primaryDirection: CaptionDirection.rtl,
          secondaryDirection: CaptionDirection.ltr,
        ),
      ],
    );
    final exported = DynamicCaptionFormats.exportBilingual(
      track,
      CaptionFormat.ass,
      fontPolicy: policy(),
      karaoke: AssKaraokeMode.k,
    );
    expect(exported.warnings, contains('CAPTION_KARAOKE_FALLBACK'));
    expect(exported.text, isNot(contains(r'{\k')));
    expect(exported.text, contains('مرحبا'));
    expect(exported.text, contains('Hello'));
    expect(exported.text, contains('0:00:00.50,0:00:02.00'));
  });

  test('embedBidiIsolates wraps RTL/LTR lines and decode strips them', () {
    final track = BilingualSubtitleTrack(
      primaryLanguage: 'he',
      secondaryLanguage: 'en',
      cues: [
        BilingualSubtitleCue(
          id: 'c1',
          startMs: 0,
          endMs: 800,
          primaryText: 'שלום',
          secondaryText: 'Peace',
          primaryLanguage: 'he',
          secondaryLanguage: 'en',
        ),
      ],
    );
    final vtt = DynamicCaptionFormats.exportBilingual(
      track,
      CaptionFormat.vtt,
      embedBidiIsolates: true,
    );
    expect(vtt.text, contains(BidiIsolates.rli));
    expect(vtt.text, contains(BidiIsolates.lri));
    final decoded = DynamicCaptionFormats.decodeBilingual(vtt.text, CaptionFormat.vtt);
    expect(decoded.cues.single.primaryText, 'שלום');
    expect(decoded.cues.single.secondaryText, 'Peace');
  });

  test('ASS export still requires a font policy and keeps official warning codes', () {
    expect(
      () => DynamicCaptionFormats.exportWordTimed(
        [helloWords()],
        CaptionFormat.ass,
        karaoke: AssKaraokeMode.k,
      ),
      code('ASS_EXPORT_FONT_POLICY_REQUIRED'),
    );
    final missing = AssFontLayoutPolicy(
      requestedFontFamily: 'MissingFont',
      availableFontFamilies: const {'StudioTestSans'},
    );
    expect(
      () => DynamicCaptionFormats.exportWordTimed(
        [helloWords()],
        CaptionFormat.ass,
        fontPolicy: missing,
        karaoke: AssKaraokeMode.none,
      ),
      code('ASS_FONT_UNAVAILABLE'),
    );
  });

  test('non-karaoke word-timed ASS matches CaptionFormats subset text for one cue', () {
    final caption = WordTimedCaption(
      id: 'c1',
      startMs: 10,
      endMs: 1230,
      text: '你好🙂 {hand}\\edit\nשלום',
    );
    final store = CaptionStore([
      CaptionCue(
        'c1',
        TimeRange(Q.of(10, 1000), Q.of(1220, 1000)),
        '你好🙂 {hand}\\edit\nשלום',
      ),
    ]);
    final official = CaptionFormats.export(
      store,
      CaptionFormat.ass,
      fontPolicy: policy(),
    );
    final extended = DynamicCaptionFormats.exportWordTimed(
      [caption],
      CaptionFormat.ass,
      fontPolicy: policy(),
    );
    expect(extended.warnings, official.warnings);
    expect(extended.text, official.text);
  });
}
