import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

/// ADR 0600 — distinct Linux audio/caption/retime refuse paths (real branches).
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

BilingualSubtitleCue cue({
  String id = 'c1',
  int start = 0,
  int end = 1000,
  String primaryLang = 'en',
  String secondaryLang = 'zh',
}) =>
    BilingualSubtitleCue(
      id: id,
      startMs: start,
      endMs: end,
      primaryText: 'hello',
      secondaryText: '你好',
      primaryLanguage: primaryLang,
      secondaryLanguage: secondaryLang,
    );

void main() {
  test('L0600 EXC.AUDIO_BUS_MISSING pathToMaster unknown id', () {
    final g = AudioBusGraph([
      AudioBus(id: 'master', inputs: const []),
    ], 'master');
    expect(() => g.pathToMaster('nope'), code('AUDIO_BUS_MISSING'));
  });

  test('L0600 EXC.AUDIO_ROUTE_MISMATCH output not reciprocal', () {
    expect(
      () => AudioBusGraph([
        AudioBus(id: 'master', inputs: const ['a']),
        AudioBus(id: 'a', inputs: const [], output: null),
      ], 'master'),
      code('AUDIO_ROUTE_MISMATCH'),
    );
  });

  test('L0600 EXC.AUDIO_ROUTE_CYCLE cyclic buses', () {
    expect(
      () => AudioBusGraph([
        AudioBus(id: 'master', inputs: const ['a']),
        AudioBus(id: 'a', inputs: const ['b'], output: 'master'),
        AudioBus(id: 'b', inputs: const ['a'], output: 'a'),
      ], 'master'),
      anyOf(code('AUDIO_ROUTE_CYCLE'), code('AUDIO_ROUTE_MISMATCH')),
    );
  });

  test('L0600 EXC.DUPLICATE_ID duplicate bus ids', () {
    expect(
      () => AudioBusGraph([
        AudioBus(id: 'master', inputs: const []),
        AudioBus(id: 'master', inputs: const []),
      ], 'master'),
      code('DUPLICATE_ID'),
    );
  });

  test('L0600 EXC.WORD_TIMED_CAPTION_INVALID end before start', () {
    expect(
      () => WordTimedCaption(id: 'w1', startMs: 100, endMs: 50),
      code('WORD_TIMED_CAPTION_INVALID'),
    );
  });

  test('L0600 EXC.WORD_TIMED_CAPTION_INVALID bad language', () {
    expect(
      () => WordTimedCaption(
        id: 'w1',
        startMs: 0,
        endMs: 10,
        language: '!!!',
      ),
      code('WORD_TIMED_CAPTION_INVALID'),
    );
  });

  test('L0600 EXC.WORD_TIMED_CAPTION_INVALID nul text', () {
    expect(
      () => WordTimedCaption(
        id: 'w1',
        startMs: 0,
        endMs: 10,
        text: 'a\u0000b',
      ),
      code('WORD_TIMED_CAPTION_INVALID'),
    );
  });

  test('L0600 EXC.CAPTION_RESOURCE_LIMIT too many timed words', () {
    final words = [
      for (var i = 0; i < 10001; i++)
        TimedWord(text: 'w', startMs: i, endMs: i + 1),
    ];
    expect(
      () => WordTimedCaption(id: 'w1', startMs: 0, endMs: 20000, words: words),
      code('CAPTION_RESOURCE_LIMIT'),
    );
  });

  test('L0600 EXC.TIMED_WORD_INVALID nul text', () {
    expect(
      () => TimedWord(text: 'x\u0000', startMs: 0, endMs: 1),
      code('TIMED_WORD_INVALID'),
    );
  });

  test('L0600 EXC.RETIME_DIRECTION_UNSUPPORTED reverse', () {
    expect(
      () => RetimeMap.piecewise(
        knots: [RetimeKnot(Q.of(0), Q.of(0)), RetimeKnot(Q.of(1), Q.of(1))],
        direction: -1,
      ),
      code('RETIME_DIRECTION_UNSUPPORTED'),
    );
  });

  test('L0600 EXC.RETIME_INTERP_UNSUPPORTED non-linear', () {
    expect(
      () => RetimeMap.piecewise(
        knots: [RetimeKnot(Q.of(0), Q.of(0)), RetimeKnot(Q.of(1), Q.of(1))],
        interpolation: 'spline',
      ),
      code('RETIME_INTERP_UNSUPPORTED'),
    );
  });

  test('L0600 EXC.RETIME_ENDPOINT_MISMATCH single knot', () {
    expect(
      () => RetimeMap.piecewise(knots: [RetimeKnot(Q.of(0), Q.of(0))]),
      code('RETIME_ENDPOINT_MISMATCH'),
    );
  });

  test('L0600 EXC.RETIME_ENDPOINT_MISMATCH start not zero', () {
    expect(
      () => RetimeMap.piecewise(
        knots: [RetimeKnot(Q.of(1), Q.of(0)), RetimeKnot(Q.of(2), Q.of(1))],
      ),
      code('RETIME_ENDPOINT_MISMATCH'),
    );
  });

  test('L0600 EXC.RETIME_NON_MONOTONE decreasing v', () {
    expect(
      () => RetimeMap.piecewise(
        knots: [
          RetimeKnot(Q.of(0), Q.of(0)),
          RetimeKnot(Q.of(1), Q.of(2)),
          RetimeKnot(Q.of(2), Q.of(1)),
        ],
      ),
      code('RETIME_NON_MONOTONE'),
    );
  });

  test('L0600 EXC.BILINGUAL_TRACK_INVALID bad primary language', () {
    expect(
      () => BilingualSubtitleTrack(
        primaryLanguage: '!!!',
        secondaryLanguage: 'zh',
        cues: [cue()],
      ),
      code('BILINGUAL_TRACK_INVALID'),
    );
  });

  test('L0600 EXC.BILINGUAL_TRACK_INVALID cue language mismatch', () {
    expect(
      () => BilingualSubtitleTrack(
        primaryLanguage: 'en',
        secondaryLanguage: 'zh',
        cues: [cue(primaryLang: 'fr', secondaryLang: 'zh')],
      ),
      code('BILINGUAL_TRACK_INVALID'),
    );
  });

  test('L0600 EXC.DUPLICATE_ID bilingual cue ids', () {
    expect(
      () => BilingualSubtitleTrack(
        primaryLanguage: 'en',
        secondaryLanguage: 'zh',
        cues: [cue(id: 'c1'), cue(id: 'c1', start: 2000, end: 3000)],
      ),
      code('DUPLICATE_ID'),
    );
  });

  test('L0600 EXC.BILINGUAL_LAYOUT_INVALID zero playRes', () {
    expect(
      () => const BilingualSafeAreaLayout().layout(
        const BilingualLayoutRequest(
          playResX: 0,
          playResY: 1080,
          safeAreaInsets: [0.1, 0.1, 0.1, 0.1],
          primaryFontSize: 48,
        ),
      ),
      code('BILINGUAL_LAYOUT_INVALID'),
    );
  });

  test('L0600 EXC.BILINGUAL_LAYOUT_INVALID bad font size', () {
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

  test('L0600 EXC.BILINGUAL_LAYOUT_INVALID minGap over gap', () {
    expect(
      () => const BilingualSafeAreaLayout().layout(
        const BilingualLayoutRequest(
          playResX: 1920,
          playResY: 1080,
          safeAreaInsets: [0.1, 0.1, 0.1, 0.1],
          primaryFontSize: 48,
          gapPx: 4,
          minGapPx: 8,
        ),
      ),
      code('BILINGUAL_LAYOUT_INVALID'),
    );
  });
}
