import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

/// ADR 0599 — distinct Linux gain/caption/contrast refuse paths.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

Map clipRange() => {
      'timelineRange': {
        'start': Q.of(0).toJson(),
        'duration': Q.of(10).toJson(),
      },
      'lockedFields': <String>[],
      'id': 'c1',
    };

Map gainEffect({required List<Map> keys, double base = 0.0}) => {
      'id': 'e1',
      'type': 'gain',
      'pluginVersion': '1.0.0',
      'owner': {'kind': 'clip', 'id': 'c1'},
      'extensions': <String, dynamic>{},
      'parameters': {'gainDb': base},
      'keyframes': keys,
      'enabled': true,
    };

void main() {
  test('L0599 EXC.GAIN_KEYFRAME_LIMIT over 256', () {
    final keys = [
      for (var i = 0; i < 257; i++)
        {
          'param': 'gainDb',
          'value': 0.0,
          'localTime': Q.of(0).toJson(),
          'interpolation': 'linear',
        },
    ];
    expect(
      () => validatedGainPoints(gainEffect(keys: keys), clipRange()),
      code('GAIN_KEYFRAME_LIMIT'),
    );
  });

  test('L0599 EXC.AUDIO_PARAMETER_RANGE gainDb too high', () {
    expect(
      () => validatedGainPoints(gainEffect(keys: [], base: 13.0), clipRange()),
      code('AUDIO_PARAMETER_RANGE'),
    );
  });

  test('L0599 EXC.AUDIO_PARAMETER_RANGE gainDb too low', () {
    expect(
      () => validatedGainPoints(gainEffect(keys: [], base: -97.0), clipRange()),
      code('AUDIO_PARAMETER_RANGE'),
    );
  });

  test('L0599 EXC.UNSUPPORTED_EDIT_TECHNIQUE gain easing', () {
    expect(
      () => validatedGainPoints(
        gainEffect(keys: [
          {
            'param': 'gainDb',
            'value': 0.0,
            'localTime': Q.of(0).toJson(),
            'interpolation': 'linear',
            'easing': 'easeIn',
          },
        ]),
        clipRange(),
      ),
      code('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
  });

  test('L0599 EXC.KEYFRAME_OUT_OF_RANGE gain past duration', () {
    expect(
      () => validatedGainPoints(
        gainEffect(keys: [
          {
            'param': 'gainDb',
            'value': 0.0,
            'localTime': Q.of(11).toJson(),
            'interpolation': 'hold',
          },
        ]),
        clipRange(),
      ),
      code('KEYFRAME_OUT_OF_RANGE'),
    );
  });

  test('L0599 EXC.DUPLICATE_KEYFRAME same localTime', () {
    final t = Q.of(0).toJson();
    expect(
      () => validatedGainPoints(
        gainEffect(keys: [
          {
            'param': 'gainDb',
            'value': 0.0,
            'localTime': t,
            'interpolation': 'hold',
          },
          {
            'param': 'gainDb',
            'value': 1.0,
            'localTime': t,
            'interpolation': 'hold',
          },
        ]),
        clipRange(),
      ),
      anyOf(code('DUPLICATE_KEYFRAME'), code('KEYFRAME_NOT_ON_SAMPLE')),
    );
  });

  test('L0599 EXC.EMPTY_GAIN_ENVELOPE', () {
    expect(() => GainEnvelope(const []), code('EMPTY_GAIN_ENVELOPE'));
  });

  test('L0599 EXC.CAPTION_COLOR_INVALID short hex', () {
    expect(() => CaptionRgb.fromHex('#fff'), code('CAPTION_COLOR_INVALID'));
  });

  test('L0599 EXC.CAPTION_COLOR_INVALID non-hex', () {
    expect(() => CaptionRgb.fromHex('gggggg'), code('CAPTION_COLOR_INVALID'));
  });

  test('L0599 EXC.HIGHLIGHT_STYLE_INVALID contrast minimum', () {
    expect(
      () => CaptionContrast.evaluate(
        const CaptionRgb.white(),
        const CaptionRgb.black(),
        minimum: 0,
      ),
      code('HIGHLIGHT_STYLE_INVALID'),
    );
  });

  test('L0599 EXC.CAPTION_COLOR_INVALID empty', () {
    expect(() => CaptionRgb.fromHex(''), code('CAPTION_COLOR_INVALID'));
  });


  test('L0599 EXC.GAIN_TIME_ORDER decreasing times', () {
    expect(
      () => GainEnvelope([
        GainPoint(Q.of(2), 0.0),
        GainPoint(Q.of(1), -3.0),
      ]),
      code('GAIN_TIME_ORDER'),
    );
  });

  test('L0599 CaptionRgb.fromHex accepts valid RRGGBB', () {
    final c = CaptionRgb.fromHex('ff00aa');
    expect(c.r, 255);
    expect(c.g, 0);
    expect(c.b, 0xaa);
  });
}
