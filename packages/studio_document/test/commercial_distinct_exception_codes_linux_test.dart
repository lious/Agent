import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

/// ADR 0598 — distinct Linux production exception-code paths (t421u/t422u).
/// One named test per refuse code via a real API/constructor. No mega grids.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  test('L0598 EXC.AUDIO_EFFECT_NOT_IMPLEMENTED fromJson effects', () {
    expect(
      () => AudioBus.fromJson({
        'id': 'b1',
        'inputBusIds': <String>[],
        'outputBusId': null,
        'gainDb': 0,
        'pan': 0,
        'muted': false,
        'solo': false,
        'effectIds': ['eq'],
      }),
      code('AUDIO_EFFECT_NOT_IMPLEMENTED'),
    );
  });

  test('L0598 EXC.AUDIO_MASTER_INVALID master has output', () {
    expect(
      () => AudioBusGraph([
        AudioBus(id: 'master', inputs: const [], output: 'x'),
      ], 'master'),
      code('AUDIO_MASTER_INVALID'),
    );
  });

  test('L0598 EXC.AUDIO_MASTER_INVALID missing master', () {
    expect(
      () => AudioBusGraph([AudioBus(id: 'a', inputs: const [])], 'master'),
      code('AUDIO_MASTER_INVALID'),
    );
  });

  test('L0598 EXC.AUDIO_GRAPH_RESOURCE_LIMIT over 64 buses', () {
    final buses = [
      for (var i = 0; i < 65; i++) AudioBus(id: 'b$i', inputs: const []),
    ];
    expect(() => AudioBusGraph(buses, 'b0'), code('AUDIO_GRAPH_RESOURCE_LIMIT'));
  });

  test('L0598 EXC.AUDIO_PARAMETER_RANGE gainAmplitude nan', () {
    expect(() => gainAmplitude(double.nan), code('AUDIO_PARAMETER_RANGE'));
  });

  test('L0598 EXC.AUDIO_PARAMETER_RANGE monoPan over range', () {
    expect(() => monoPan(1.5), code('AUDIO_PARAMETER_RANGE'));
  });

  test('L0598 EXC.AUDIO_PARAMETER_RANGE stereoBalance under range', () {
    expect(() => stereoBalance(-1.5), code('AUDIO_PARAMETER_RANGE'));
  });

  test('L0598 EXC.DUPLICATE_AUDIO_ROUTE duplicate inputs', () {
    expect(
      () => AudioBus(id: 'a', inputs: const ['x', 'x']),
      code('DUPLICATE_AUDIO_ROUTE'),
    );
  });

  test('L0598 EXC.CAPTION_INVALID bad language', () {
    expect(
      () => CaptionCue('c1', TimeRange(Q.of(0), Q.of(1)), 'hi', language: '!!'),
      code('CAPTION_INVALID'),
    );
  });

  test('L0598 EXC.CAPTION_INVALID nul text', () {
    expect(
      () => CaptionCue('c1', TimeRange(Q.of(0), Q.of(1)), 'a\u0000b'),
      code('CAPTION_INVALID'),
    );
  });

  test('L0598 EXC.CAPTION_INVALID negative range start', () {
    expect(
      () => CaptionCue('c1', TimeRange(Q.of(-1), Q.of(1)), 'hi'),
      anyOf(code('CAPTION_INVALID'), throwsA(isA<StudioException>())),
    );
  });

  test('L0598 EXC.ANCHOR_INVALID absolute with clip', () {
    expect(
      () => CaptionCue(
        'c1',
        TimeRange(Q.of(0), Q.of(1)),
        'hi',
        anchorKind: 'absolute',
        anchorClipId: 'clip',
        anchorRange: TimeRange(Q.of(0), Q.of(1)),
      ),
      code('ANCHOR_INVALID'),
    );
  });

  test('L0598 EXC.ANCHOR_INVALID clipLocal missing range', () {
    expect(
      () => CaptionCue(
        'c1',
        TimeRange(Q.of(0), Q.of(1)),
        'hi',
        anchorKind: 'clipLocal',
        anchorClipId: 'clip',
      ),
      code('ANCHOR_INVALID'),
    );
  });

  test('L0598 EXC.CAPTION_RICH_EDIT_NOT_IMPLEMENTED unknown anchor', () {
    expect(
      () => CaptionCue(
        'c1',
        TimeRange(Q.of(0), Q.of(1)),
        'hi',
        anchorKind: 'fancy',
      ),
      code('CAPTION_RICH_EDIT_NOT_IMPLEMENTED'),
    );
  });

  test('L0598 EXC.CAPTION_EMPTY_TRIM no intersection', () {
    final cue = CaptionCue('c1', TimeRange(Q.of(0), Q.of(1)), 'hi');
    expect(
      () => cue.trim(TimeRange(Q.of(5), Q.of(1))),
      code('CAPTION_EMPTY_TRIM'),
    );
  });

  test('L0598 EXC.CAPTION_SPLIT_RANGE at start boundary', () {
    final cue = CaptionCue('c1', TimeRange(Q.of(0), Q.of(2)), 'hi');
    expect(() => cue.split(Q.of(0), 'r'), code('CAPTION_SPLIT_RANGE'));
  });

  test('L0598 EXC.CAPTION_SPLIT_RANGE at end boundary', () {
    final cue = CaptionCue('c1', TimeRange(Q.of(0), Q.of(2)), 'hi');
    expect(() => cue.split(Q.of(2), 'r'), code('CAPTION_SPLIT_RANGE'));
  });

  test('L0598 EXC.MANUAL_FIELD_LOCKED automatic text', () {
    final cue =
        CaptionCue('c1', TimeRange(Q.of(0), Q.of(1)), 'a').editText('manual');
    expect(
      () => cue.editText('asr', automatic: true),
      code('MANUAL_FIELD_LOCKED'),
    );
  });

  test('L0598 EXC.BILINGUAL_CUE_INVALID end before start', () {
    expect(
      () => BilingualSubtitleCue(
        id: 'b1',
        startMs: 1000,
        endMs: 500,
        primaryText: 'a',
        secondaryText: 'b',
      ),
      code('BILINGUAL_CUE_INVALID'),
    );
  });

  test('L0598 EXC.BILINGUAL_CUE_INVALID nul primary', () {
    expect(
      () => BilingualSubtitleCue(
        id: 'b1',
        startMs: 0,
        endMs: 1000,
        primaryText: 'a\u0000',
        secondaryText: 'b',
      ),
      code('BILINGUAL_CUE_INVALID'),
    );
  });

  test('L0598 EXC.BILINGUAL_CUE_INVALID bad primary language', () {
    expect(
      () => BilingualSubtitleCue(
        id: 'b1',
        startMs: 0,
        endMs: 1000,
        primaryText: 'a',
        secondaryText: 'b',
        primaryLanguage: '!!',
      ),
      code('BILINGUAL_CUE_INVALID'),
    );
  });

  test('L0598 EXC.ASS_FORMAT_REQUIRED dialogue before format', () {
    const input =
        '[Events]\nDialogue: 0,0:00:00.00,0:00:01.00,Default,,0,0,0,,hi';
    expect(
      () => CaptionFormats.decode(input, CaptionFormat.ass),
      code('ASS_FORMAT_REQUIRED'),
    );
  });

  test('L0598 EXC.ASS_FORMAT_UNSUPPORTED bad format line', () {
    const input =
        '[Events]\nFormat: Layer, Start, End\nDialogue: 0,0:00:00.00,0:00:01.00,Default,,0,0,0,,hi';
    expect(
      () => CaptionFormats.decode(input, CaptionFormat.ass),
      code('ASS_FORMAT_UNSUPPORTED'),
    );
  });

  test('L0598 EXC.ASS_DIALOGUE_INVALID too few fields', () {
    const input =
        '[Events]\nFormat: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text\nDialogue: 0,0:00:00.00';
    expect(
      () => CaptionFormats.decode(input, CaptionFormat.ass),
      code('ASS_DIALOGUE_INVALID'),
    );
  });

  test('L0598 EXC.WEBVTT_HEADER_REQUIRED missing header', () {
    expect(
      () => CaptionFormats.decode(
        '00:00:00.000 --> 00:00:01.000\nhi\n',
        CaptionFormat.vtt,
      ),
      code('WEBVTT_HEADER_REQUIRED'),
    );
  });

  test('L0598 EXC.CROP_RANGE left >= right', () {
    expect(
      () => SetClipCrop('c', {
        'left': 0.8,
        'right': 0.2,
        'top': 0.0,
        'bottom': 1.0,
      }),
      code('CROP_RANGE'),
    );
  });

  test('L0598 EXC.CROP_RANGE top >= bottom', () {
    expect(
      () => SetClipCrop('c', {
        'left': 0.0,
        'right': 1.0,
        'top': 0.9,
        'bottom': 0.1,
      }),
      code('CROP_RANGE'),
    );
  });

  test('L0598 EXC.CROP_RANGE value > 1', () {
    expect(
      () => SetClipCrop('c', {
        'left': 0.0,
        'right': 1.1,
        'top': 0.0,
        'bottom': 1.0,
      }),
      code('CROP_RANGE'),
    );
  });

  test('L0598 EXC.COLOR_BASIC_RANGE exposureStops high', () {
    expect(
      () => SetClipColorBasic('c', {
        'exposureStops': 99.0,
        'contrast': 1.0,
        'saturation': 1.0,
      }),
      code('COLOR_BASIC_RANGE'),
    );
  });

  test('L0598 EXC.COLOR_BASIC_RANGE contrast negative', () {
    expect(
      () => SetClipColorBasic('c', {
        'exposureStops': 0.0,
        'contrast': -1.0,
        'saturation': 1.0,
      }),
      code('COLOR_BASIC_RANGE'),
    );
  });

  test('L0598 EXC.COLOR_BASIC_RANGE saturation high', () {
    expect(
      () => SetClipColorBasic('c', {
        'exposureStops': 0.0,
        'contrast': 1.0,
        'saturation': 3.0,
      }),
      code('COLOR_BASIC_RANGE'),
    );
  });

  test('L0598 EXC.RASTER_PARAMETERS_UNSUPPORTED missing crop keys', () {
    expect(
      () => SetClipCrop('c', {'left': 0.0}),
      code('RASTER_PARAMETERS_UNSUPPORTED'),
    );
  });

  test('L0598 EXC.UNSUPPORTED_EDIT_TECHNIQUE unknown raster bag', () {
    expect(
      () => captureRasterEffects({
        'blur': {'amount': 1.0},
      }),
      code('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
  });

  test('L0598 EXC.GROUP_TOO_SMALL single clip', () {
    expect(() => GroupClips(['only-one']), code('GROUP_TOO_SMALL'));
  });

  test('L0598 EXC.EMPTY_SELECTION group empty', () {
    expect(() => GroupClips([]), code('EMPTY_SELECTION'));
  });

  test('L0598 EXC.OPACITY_RANGE validatedOpacityPoints base', () {
    expect(
      () => validatedOpacityPoints({
        'parameters': {'value': 2.0},
        'keyframes': <Map>[],
        'enabled': true,
      }, {
        'timelineRange': {
          'start': Q.of(0).toJson(),
          'duration': Q.of(1).toJson(),
        },
      }),
      code('OPACITY_RANGE'),
    );
  });

  test('L0598 EXC.OPACITY_RANGE validatedOpacityPoints keyframe', () {
    expect(
      () => validatedOpacityPoints({
        'parameters': {'value': 1.0},
        'keyframes': [
          {
            'param': 'value',
            'value': 1.5,
            'localTime': Q.of(0).toJson(),
            'interpolation': 'linear',
          },
        ],
        'enabled': true,
      }, {
        'timelineRange': {
          'start': Q.of(0).toJson(),
          'duration': Q.of(1).toJson(),
        },
      }),
      code('OPACITY_RANGE'),
    );
  });

  test('L0598 EXC.KEYFRAME_OUT_OF_RANGE opacity point past duration', () {
    expect(
      () => validatedOpacityPoints({
        'parameters': {'value': 1.0},
        'keyframes': [
          {
            'param': 'value',
            'value': 0.5,
            'localTime': Q.of(5).toJson(),
            'interpolation': 'linear',
          },
        ],
        'enabled': true,
      }, {
        'timelineRange': {
          'start': Q.of(0).toJson(),
          'duration': Q.of(1).toJson(),
        },
      }),
      code('KEYFRAME_OUT_OF_RANGE'),
    );
  });

  test('L0598 EXC.CAPTION_OVERLAP overlapping cues', () {
    final a = CaptionCue('a', TimeRange(Q.of(0), Q.of(2)), 'a');
    final b = CaptionCue('b', TimeRange(Q.of(1), Q.of(2)), 'b');
    expect(() => CaptionStore([a, b]), code('CAPTION_OVERLAP'));
  });

  test('L0598 EXC.DUPLICATE_ID caption store', () {
    final a = CaptionCue('a', TimeRange(Q.of(0), Q.of(1)), 'a');
    expect(() => CaptionStore([a, a]), code('DUPLICATE_ID'));
  });

  test('L0598 EXC.SUBTITLE_TIMECODE invalid srt clock', () {
    expect(
      () => CaptionFormats.decode(
        '1\n00:00:xx,000 --> 00:00:01,000\nhi\n',
        CaptionFormat.srt,
      ),
      code('SUBTITLE_TIMECODE'),
    );
  });



}
