import 'dart:typed_data';

import 'package:studio_color_hdr/studio_color_hdr.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:test/test.dart';

const _invertCube = '''
TITLE "invert"
LUT_3D_SIZE 2
1 1 1
0 1 1
1 0 1
0 0 1
1 1 0
0 1 0
1 0 0
0 0 0
''';

const _swapRgCube = '''
TITLE "swap-rg"
LUT_3D_SIZE 2
0 0 0
0 1 0
1 0 0
1 1 0
0 0 1
0 1 1
1 0 1
1 1 1
''';

const _boostBlueCube = '''
TITLE "boost-blue"
LUT_3D_SIZE 2
0 0 0.2
1 0 0.2
0 1 0.2
1 1 0.2
0 0 1
1 0 1
0 1 1
1 1 1
''';

const _inputRangeCube = '''
TITLE "with-input-range"
LUT_3D_INPUT_RANGE 0.0 1.0
LUT_3D_SIZE 2
1 1 1
0 1 1
1 0 1
0 0 1
1 1 0
0 1 0
1 0 0
0 0 0
''';

const _mixed1dAnd3dCube = '''
TITLE "mixed-1d-3d"
LUT_1D_SIZE 32
LUT_3D_SIZE 2
1 1 1
0 1 1
1 0 1
0 0 1
1 1 0
0 1 0
1 0 0
0 0 0
''';

const _duplicateKeywordsCube = '''
TITLE "first"
TITLE "second"
LUT_3D_SIZE 3
LUT_3D_SIZE 2
DOMAIN_MIN 0 0 0
DOMAIN_MIN 0 0 0
DOMAIN_MAX 1 1 1
DOMAIN_MAX 1 1 1
1 1 1
0 1 1
1 0 1
0 0 1
1 1 0
0 1 0
1 0 0
0 0 0
''';

const _only1dCube = '''
TITLE "only-1d"
LUT_1D_SIZE 2
0 0 0
1 1 1
''';

Uint8List _manualD4Order(
  Uint8List rgba, {
  required ColorLut inputLut,
  required ColorWheelsNode wheels,
  required HslSecondaryQualifier hsl,
  required RgbLumaCurvesNode curves,
  required ColorLut creativeLut,
  required ColorLut outputLut,
}) {
  final out = Uint8List(rgba.length);
  for (var i = 0; i < rgba.length; i += 4) {
    var rgb = Rgb(rgba[i] / 255.0, rgba[i + 1] / 255.0, rgba[i + 2] / 255.0);
    rgb = inputLut.transform(rgb);
    rgb = wheels.evaluate(rgb);
    rgb = hsl.evaluate(rgb);
    rgb = curves.evaluate(rgb);
    rgb = creativeLut.transform(rgb);
    rgb = outputLut.transform(rgb);
    out[i] = toByte(rgb.r);
    out[i + 1] = toByte(rgb.g);
    out[i + 2] = toByte(rgb.b);
    out[i + 3] = rgba[i + 3];
  }
  return out;
}

Uint8List _manualOldOrder(
  Uint8List rgba, {
  required ColorLut inputLut,
  required ColorWheelsNode wheels,
  required HslSecondaryQualifier hsl,
  required RgbLumaCurvesNode curves,
  required ColorLut creativeLut,
  required ColorLut outputLut,
}) {
  final out = Uint8List(rgba.length);
  for (var i = 0; i < rgba.length; i += 4) {
    var rgb = Rgb(rgba[i] / 255.0, rgba[i + 1] / 255.0, rgba[i + 2] / 255.0);
    rgb = inputLut.transform(rgb);
    rgb = creativeLut.transform(rgb);
    rgb = outputLut.transform(rgb);
    rgb = curves.evaluate(hsl.evaluate(wheels.evaluate(rgb)));
    out[i] = toByte(rgb.r);
    out[i + 1] = toByte(rgb.g);
    out[i + 2] = toByte(rgb.b);
    out[i + 3] = rgba[i + 3];
  }
  return out;
}

void main() {
  test('T1: pipeline order is Input LUT -> Wheels -> HSL -> Curves -> Creative LUT -> Output LUT and preserves alpha', () {
    final src = Uint8List.fromList([
      40, 120, 210, 0,
      180, 90, 30, 64,
      90, 200, 110, 128,
      220, 50, 160, 255,
    ]);
    final config = <String, dynamic>{
      'inputLutData': {'cubeText': _swapRgCube},
      'creativeLutData': {'cubeText': _invertCube},
      'outputLutData': {'cubeText': _boostBlueCube},
      'lift': 0.08,
      'liftR': 0.05,
      'gamma': 1.2,
      'gain': 0.95,
      'hue': 25.0,
      'saturation': 1.25,
      'lightness': 1.05,
      'lumaCurvePoints': [
        {'x': 0.0, 'y': 0.0},
        {'x': 0.5, 'y': 0.65},
        {'x': 1.0, 'y': 1.0},
      ],
    };

    final spec = ClipColorGradeSpec.fromProfessionalClipConfig(config);
    expect(spec.isIdentity, isFalse);

    final actual = applyClipColorGradeToRgba8(src, spec);

    final inputLut = ColorLut3d(
      size: 2,
      table: Float64List.fromList([
        0, 0, 0, 0, 1, 0, 1, 0, 0, 1, 1, 0,
        0, 0, 1, 0, 1, 1, 1, 0, 1, 1, 1, 1,
      ]),
    );
    final creativeLut = ColorLut3d(
      size: 2,
      table: Float64List.fromList([
        1, 1, 1, 0, 1, 1, 1, 0, 1, 0, 0, 1,
        1, 1, 0, 0, 1, 0, 1, 0, 0, 0, 0, 0,
      ]),
    );
    final outputLut = ColorLut3d(
      size: 2,
      table: Float64List.fromList([
        0, 0, 0.2, 1, 0, 0.2, 0, 1, 0.2, 1, 1, 0.2,
        0, 0, 1, 1, 0, 1, 0, 1, 1, 1, 1, 1,
      ]),
    );
    const wheels = ColorWheelsNode(
      lift: Rgb(0.13, 0.08, 0.08),
      gamma: Rgb(1.2, 1.2, 1.2),
      gain: Rgb(0.95, 0.95, 0.95),
    );
    const hsl = HslSecondaryQualifier(
      hueShift: 25.0,
      saturationGain: 1.25,
      luminanceGain: 1.05,
    );
    final curves = RgbLumaCurvesNode(
      luma: MonotoneCubicSpline(const [
        CurveControlPoint(0, 0),
        CurveControlPoint(0.5, 0.65),
        CurveControlPoint(1, 1),
      ]),
    );

    final expectedD4 = _manualD4Order(
      src,
      inputLut: inputLut,
      wheels: wheels,
      hsl: hsl,
      curves: curves,
      creativeLut: creativeLut,
      outputLut: outputLut,
    );
    final oldOrder = _manualOldOrder(
      src,
      inputLut: inputLut,
      wheels: wheels,
      hsl: hsl,
      curves: curves,
      creativeLut: creativeLut,
      outputLut: outputLut,
    );

    expect(actual, orderedEquals(expectedD4));
    expect(actual, isNot(orderedEquals(oldOrder)));
    expect([actual[3], actual[7], actual[11], actual[15]], [0, 64, 128, 255]);
  });

  test('T1/T8: rgbCurve=contrast fallback is non-identity and applies [(0,0),(0.5,0.6),(1,1)]', () {
    final spec = ClipColorGradeSpec.fromProfessionalClipConfig(const {
      'rgbCurve': 'contrast',
    });
    expect(spec.isIdentity, isFalse);

    final src = Uint8List.fromList([128, 128, 128, 200]);
    final out = applyClipColorGradeToRgba8(src, spec);
    expect(identical(out, src), isFalse);
    expect(out[0], greaterThan(128));
    expect(out[1], greaterThan(128));
    expect(out[2], greaterThan(128));
    expect(out[3], 200);
  });

  test('T1: warm preset without cubeText is non-identity and uses r*1.08, g, b*0.9', () {
    final warmSpec = ClipColorGradeSpec.fromProfessionalClipConfig(const {
      'creativeLut': 'warm',
    });
    expect(warmSpec.isIdentity, isFalse);

    final src = Uint8List.fromList([100, 120, 150, 255]);
    final out = applyClipColorGradeToRgba8(src, warmSpec);
    expect(out[0], (100 * 1.08).round());
    expect(out[1], 120);
    expect(out[2], (150 * 0.9).round());
    expect(out[3], 255);

    final identitySpec = ClipColorGradeSpec.fromProfessionalClipConfig(const {
      'creativeLut': 'identity',
    });
    expect(identitySpec.isIdentity, isTrue);
    expect(identical(applyClipColorGradeToRgba8(src, identitySpec), src), isTrue);
  });

  test('T7: accepts prefab-compatible .cube variants and rejects invalid .cube with CLIP_COLOR_GRADE_LUT_INVALID', () {
    final src = Uint8List.fromList([40, 120, 210, 255]);
    final ref = applyClipColorGradeToRgba8(
      src,
      ClipColorGradeSpec.fromProfessionalClipConfig({
        'inputLutData': {'cubeText': _invertCube},
      }),
    );

    for (final variant in [
      _inputRangeCube,
      _mixed1dAnd3dCube,
      _duplicateKeywordsCube,
    ]) {
      final spec = ClipColorGradeSpec.fromProfessionalClipConfig({
        'inputLutData': {'cubeText': variant},
      });
      expect(spec.isIdentity, isFalse);
      expect(applyClipColorGradeToRgba8(src, spec), orderedEquals(ref));
    }

    for (final bad in ['not a cube', _only1dCube, '']) {
      final badSpec = ClipColorGradeSpec.fromProfessionalClipConfig({
        'creativeLutData': {'cubeText': bad},
      });
      expect(badSpec.isIdentity, isFalse);
      expect(
        () => applyClipColorGradeToRgba8(src, badSpec),
        throwsA(
          isA<StudioException>()
              .having((e) => e.code, 'code', 'CLIP_COLOR_GRADE_LUT_INVALID')
              .having((e) => e.path, 'path', 'creativeLut'),
        ),
      );
    }

    final bypassed = ClipColorGradeSpec.fromProfessionalClipConfig({
      'outputLutData': {'cubeText': 'not a cube'},
      'outputLutBypass': true,
    });
    expect(bypassed.isIdentity, isTrue);
    expect(identical(applyClipColorGradeToRgba8(src, bypassed), src), isTrue);

    final zeroStrength = ClipColorGradeSpec.fromProfessionalClipConfig({
      'outputLutData': {'cubeText': 'not a cube'},
      'outputLutStrength': 0.0,
    });
    expect(zeroStrength.isIdentity, isTrue);
    expect(identical(applyClipColorGradeToRgba8(src, zeroStrength), src), isTrue);
  });

  test('T8: identity fast path returns input buffer unchanged and whitelist drops unrelated keys', () {
    final src = Uint8List.fromList([10, 20, 30, 255]);
    final spec = ClipColorGradeSpec.fromProfessionalClipConfig(const {});
    expect(spec.isIdentity, isTrue);
    expect(identical(applyClipColorGradeToRgba8(src, spec), src), isTrue);

    final extracted = extractClipColorGradesByClipId(
      {
        'clip-1': {'lift': 0.1, 'unrelatedKey': 'drop-me'},
        'clip-2': {'unrelatedOnly': 42},
      },
      clipIds: {'clip-1', 'clip-2'},
    );
    expect(extracted, isNotNull);
    expect(extracted!.keys, ['clip-1']);
    expect(extracted['clip-1'], {'lift': 0.1});
  });
}
