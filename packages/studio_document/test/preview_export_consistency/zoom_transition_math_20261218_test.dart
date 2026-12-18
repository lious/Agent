import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:test/test.dart';

Matcher throwsCode(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

List<double> _solidBuffer(int w, int h, double r, double g, double b) {
  final out = List<double>.filled(w * h * 3, 0.0);
  for (var i = 0; i < w * h; i++) {
    out[i * 3] = r;
    out[i * 3 + 1] = g;
    out[i * 3 + 2] = b;
  }
  return out;
}

/// Center-bright square (inner half = [1,0,0]) surrounded by dark ring ([0,0,1]).
List<double> _centerSquareBuffer(int w, int h) {
  final out = List<double>.filled(w * h * 3, 0.0);
  final x0 = w ~/ 4;
  final x1 = (w * 3) ~/ 4;
  final y0 = h ~/ 4;
  final y1 = (h * 3) ~/ 4;
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final at = (y * w + x) * 3;
      final inside = x >= x0 && x < x1 && y >= y0 && y < y1;
      out[at] = inside ? 1.0 : 0.0;
      out[at + 1] = 0.0;
      out[at + 2] = inside ? 0.0 : 1.0;
    }
  }
  return out;
}

void main() {
  test('endpoints, quarters, midpoint, and out-of-bounds clamping are exact', () {
    final cut = Q.of(1);
    final before = Q.of(1, 2);
    final after = Q.of(1, 2);
    expect(zoomTransitionProgress(Q.of(0), cut, before, after), Q.of(0));
    expect(zoomTransitionProgress(Q.of(1, 2), cut, before, after), Q.of(0));
    expect(zoomTransitionProgress(Q.of(3, 4), cut, before, after), Q.of(1, 4));
    expect(zoomTransitionProgress(Q.of(1), cut, before, after), Q.of(1, 2));
    expect(zoomTransitionProgress(Q.of(5, 4), cut, before, after), Q.of(3, 4));
    expect(zoomTransitionProgress(Q.of(3, 2), cut, before, after), Q.of(1));
    expect(zoomTransitionProgress(Q.of(2), cut, before, after), Q.of(1));
  });

  test('non-integer NTSC frame rate 30000/1001 stays exact rational', () {
    final fps = FrameRate(30000, 1001);
    final cut = fps.frameTime(BigInt.from(30));
    final before = fps.frameTime(BigInt.from(15));
    final after = fps.frameTime(BigInt.from(15));
    expect(
      zoomTransitionProgress(fps.frameTime(BigInt.from(15)), cut, before, after),
      Q.of(0),
    );
    expect(
      zoomTransitionProgress(fps.frameTime(BigInt.from(30)), cut, before, after),
      Q.of(1, 2),
    );
    expect(
      zoomTransitionProgress(fps.frameTime(BigInt.from(45)), cut, before, after),
      Q.of(1),
    );
  });

  test('zoomIn and zoomOut scale factors sA(p) and sB(p) are exact at 0/0.25/0.5/0.75/1', () {
    // zoomIn: sA(p) = 1 + (2 - 1) * p, sB(p) = 2 - (2 - 1) * p
    final inCases = <double, (double, double)>{
      0.0: (1.0, 2.0),
      0.25: (1.25, 1.75),
      0.5: (1.5, 1.5),
      0.75: (1.75, 1.25),
      1.0: (2.0, 1.0),
    };
    for (final entry in inCases.entries) {
      final s = zoomTransitionScales(entry.key, 'zoomIn');
      expect(s.scaleA, closeTo(entry.value.$1, 1e-12));
      expect(s.scaleB, closeTo(entry.value.$2, 1e-12));
    }
    // zoomOut: sA(p) = 1 - 0.5 * p, sB(p) = 0.5 + 0.5 * p
    final outCases = <double, (double, double)>{
      0.0: (1.0, 0.5),
      0.25: (0.875, 0.625),
      0.5: (0.75, 0.75),
      0.75: (0.625, 0.875),
      1.0: (0.5, 1.0),
    };
    for (final entry in outCases.entries) {
      final s = zoomTransitionScales(entry.key, 'zoomOut');
      expect(s.scaleA, closeTo(entry.value.$1, 1e-12));
      expect(s.scaleB, closeTo(entry.value.$2, 1e-12));
    }
  });

  test('sample coordinates: canvas center is fixed; zoomIn pulls edge inward; zoomOut pushes edge outside buffer -> black', () {
    // Odd canvas center pixel (5, 5) on 11x11 has pixel center (5.5, 5.5) == (cx, cy).
    final cIn = zoomTransitionSampleCoords(5, 5, 11, 11, 1.5);
    expect(cIn.u, closeTo(5.0, 1e-12));
    expect(cIn.v, closeTo(5.0, 1e-12));
    final cOut = zoomTransitionSampleCoords(5, 5, 11, 11, 0.75);
    expect(cOut.u, closeTo(5.0, 1e-12));
    expect(cOut.v, closeTo(5.0, 1e-12));

    // Even canvas 16x16: edge pixel (0, 0) under zoomIn (s=1.5) moves closer to center (u>0, v>0).
    final edgeIn = zoomTransitionSampleCoords(0, 0, 16, 16, 1.5);
    expect(edgeIn.u, greaterThan(0.0));
    expect(edgeIn.v, greaterThan(0.0));
    expect(edgeIn.u, lessThan(8.0));

    // Under zoomOut (s=0.75) on 16x16: edge pixel (0, 0) maps outside source buffer (u <= -1, v <= -1) -> black.
    final edgeOut = zoomTransitionSampleCoords(0, 0, 16, 16, 0.75);
    expect(edgeOut.u, lessThanOrEqualTo(-1.0));
    expect(edgeOut.v, lessThanOrEqualTo(-1.0));

    final white = _solidBuffer(16, 16, 1.0, 1.0, 1.0);
    final sampledOut = zoomTransitionSampleLinearBilinear(
      white,
      16,
      16,
      edgeOut.u,
      edgeOut.v,
    );
    expect(sampledOut, [0.0, 0.0, 0.0]);
  });

  test('endpoints p<=0 and p>=1 match source A and B pixels with 0 drift', () {
    const w = 8, h = 8;
    final a = _centerSquareBuffer(w, h);
    final b = _solidBuffer(w, h, 0.0, 1.0, 0.0);
    for (final mode in zoomTransitionModes) {
      for (var y = 0; y < h; y++) {
        for (var x = 0; x < w; x++) {
          final at = (y * w + x) * 3;
          final at0 = zoomTransitionBlendPixelLinear(a, b, x, y, w, h, 0.0, mode);
          expect(at0, [a[at], a[at + 1], a[at + 2]]);
          final at1 = zoomTransitionBlendPixelLinear(a, b, x, y, w, h, 1.0, mode);
          expect(at1, [b[at], b[at + 1], b[at + 2]]);
        }
      }
    }
  });

  test('zoomIn midpoint magnifies inner square toward edge; zoomOut midpoint yields black corners', () {
    const w = 16, h = 16;
    final a = _centerSquareBuffer(w, h);
    final b = _solidBuffer(w, h, 0.0, 1.0, 0.0);

    // zoomIn at p=0.5: corner (0,0) samples inside A (not black) and blends 50/50 with B.
    final inCorner = zoomTransitionBlendPixelLinear(a, b, 0, 0, w, h, 0.5, 'zoomIn');
    expect(inCorner[1], closeTo(0.5, 1e-6));
    expect(inCorner[2], greaterThan(0.0));

    // zoomOut at p=0.5: corner (0,0) falls outside both A and B (s=0.75) -> pure black [0,0,0].
    final outCorner = zoomTransitionBlendPixelLinear(a, b, 0, 0, w, h, 0.5, 'zoomOut');
    expect(outCorner, [0.0, 0.0, 0.0]);

    // zoomOut at p=0.5: center (8,8) is inside both A and B -> non-black blend.
    final outCenter = zoomTransitionBlendPixelLinear(a, b, 8, 8, w, h, 0.5, 'zoomOut');
    expect(outCenter[0], greaterThan(0.4));
    expect(outCenter[1], greaterThan(0.4));
  });

  test('illegal mode, out-of-range p, extra/missing parameter keys, and empty ids refuse UNSUPPORTED_EDIT_TECHNIQUE', () {
    for (final bad in [null, '', 'zoom', 'crossZoom', 'in', 'out', 123, true]) {
      expect(() => requireValidZoomMode(bad), throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'));
    }
    expect(() => zoomTransitionScales(-0.01, 'zoomIn'), throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'));
    expect(() => zoomTransitionScales(1.01, 'zoomIn'), throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'));
    expect(() => zoomTransitionScales(double.nan, 'zoomIn'), throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'));
    expect(() => zoomTransitionScales(0.5, 'bad'), throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'));

    Map<String, dynamic> validParams() => {
      'sequenceId': 'seq-1',
      'trackId': 't-1',
      'leftClipId': 'c-1',
      'rightClipId': 'c-2',
      'cut': Q.of(1).toJson(),
      'before': Q.of(1, 2).toJson(),
      'after': Q.of(1, 2).toJson(),
      'mode': 'zoomIn',
    };
    requireClosedZoomParameters(validParams());
    requireClosedZoomParameters({...validParams(), 'mode': 'zoomOut'});

    expect(
      () => requireClosedZoomParameters({...validParams(), 'motionBlur': 0.5}),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
    expect(
      () => requireClosedZoomParameters({...validParams(), 'maxScale': 3.0}),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
    final missing = validParams()..remove('mode');
    expect(
      () => requireClosedZoomParameters(missing),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
    expect(
      () => requireClosedZoomParameters({...validParams(), 'leftClipId': ''}),
      throwsCode('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
  });

  test('ZoomTransitionSample.toRecipe emits p and mode', () {
    final s = ZoomTransitionSample(progress: Q.of(3, 4), mode: 'zoomOut');
    expect(s.toRecipe(), {
      'p': Q.of(3, 4).toJson(),
      'mode': 'zoomOut',
    });
  });
}
