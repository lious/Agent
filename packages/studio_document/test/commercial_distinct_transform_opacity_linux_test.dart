import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

/// ADR 0599 — distinct Linux transform/opacity validation refuse paths.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

Map<String, dynamic> identity() => Map<String, dynamic>.from(identityTransform2d);

void main() {
  test('L0599 EXC.OPACITY_KEYFRAME_LIMIT over 256 points', () {
    final points = [
      for (var i = 0; i < 257; i++)
        {
          'param': 'value',
          'value': 0.5,
          'localTime': Q.of(0).toJson(),
          'interpolation': 'linear',
        },
    ];
    expect(
      () => validatedOpacityPoints({
        'parameters': {'value': 1.0},
        'keyframes': points,
        'enabled': true,
      }, {
        'timelineRange': {
          'start': Q.of(0).toJson(),
          'duration': Q.of(10).toJson(),
        },
      }),
      code('OPACITY_KEYFRAME_LIMIT'),
    );
  });

  test('L0599 EXC.TRANSFORM_PARAMETERS_UNSUPPORTED missing keys', () {
    expect(
      () => validateTransform2d({'scaleX': 1.0}),
      code('TRANSFORM_PARAMETERS_UNSUPPORTED'),
    );
  });

  test('L0599 EXC.TRANSFORM_PARAMETERS_UNSUPPORTED non-finite', () {
    final p = identity();
    p['scaleX'] = double.nan;
    expect(() => validateTransform2d(p), code('TRANSFORM_PARAMETERS_UNSUPPORTED'));
  });

  test('L0599 EXC.TRANSFORM_SCALE_RANGE scaleX zero', () {
    final p = identity();
    p['scaleX'] = 0.0;
    expect(() => validateTransform2d(p), code('TRANSFORM_SCALE_RANGE'));
  });

  test('L0599 EXC.TRANSFORM_SCALE_RANGE scaleY over 100', () {
    final p = identity();
    p['scaleY'] = 101.0;
    expect(() => validateTransform2d(p), code('TRANSFORM_SCALE_RANGE'));
  });

  test('L0599 EXC.TRANSFORM_ANCHOR_RANGE anchorX negative', () {
    final p = identity();
    p['anchorX'] = -0.1;
    expect(() => validateTransform2d(p), code('TRANSFORM_ANCHOR_RANGE'));
  });

  test('L0599 EXC.TRANSFORM_ANCHOR_RANGE anchorY over one', () {
    final p = identity();
    p['anchorY'] = 1.1;
    expect(() => validateTransform2d(p), code('TRANSFORM_ANCHOR_RANGE'));
  });

  test('L0599 EXC.TRANSFORM_CPU_PROFILE_RANGE translate too large', () {
    final p = identity();
    p['translateX'] = 2000000.0;
    expect(() => validateTransform2d(p), code('TRANSFORM_CPU_PROFILE_RANGE'));
  });

  test('L0599 EXC.TRANSFORM_CPU_PROFILE_RANGE rotation too large', () {
    final p = identity();
    p['rotationDeg'] = 2000000.0;
    expect(() => validateTransform2d(p), code('TRANSFORM_CPU_PROFILE_RANGE'));
  });

  test('L0599 EXC.UNSUPPORTED_EDIT_TECHNIQUE opacity easing', () {
    expect(
      () => validatedOpacityPoints({
        'parameters': {'value': 1.0},
        'keyframes': [
          {
            'param': 'value',
            'value': 0.5,
            'localTime': Q.of(0).toJson(),
            'interpolation': 'linear',
            'easing': 'easeIn',
          },
        ],
        'enabled': true,
      }, {
        'timelineRange': {
          'start': Q.of(0).toJson(),
          'duration': Q.of(1).toJson(),
        },
      }),
      code('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
  });
}
