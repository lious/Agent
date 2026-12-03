import 'package:studio_color_hdr/studio_color_hdr.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:test/test.dart';

void expectRgb(Rgb actual, Rgb expected, {double eps = 1e-12}) {
  expect(actual.r, closeTo(expected.r, eps), reason: 'R');
  expect(actual.g, closeTo(expected.g, eps), reason: 'G');
  expect(actual.b, closeTo(expected.b, eps), reason: 'B');
}

void main() {
  test('default RGB and luma curves are a strict identity', () {
    final node = RgbLumaCurvesNode.identity();
    for (final sample in [
      const Rgb(0, 0, 0),
      const Rgb(1, 1, 1),
      const Rgb(0.25, 0.5, 0.75),
      const Rgb(1, 0, 0),
      const Rgb(0.18, 0.18, 0.18),
    ]) {
      expectRgb(node.evaluate(sample), sample);
    }
  });

  test('Fritsch-Carlson spline is monotone and does not overshoot', () {
    final spline = MonotoneCubicSpline(const [
      CurveControlPoint(0, 0),
      CurveControlPoint(0.2, 0.05),
      CurveControlPoint(0.35, 0.7),
      CurveControlPoint(0.7, 0.8),
      CurveControlPoint(1, 1),
    ]);
    const xs = [0.0, 0.2, 0.35, 0.7, 1.0];
    const ys = [0.0, 0.05, 0.7, 0.8, 1.0];

    var previous = spline.evaluate(0);
    expect(previous, closeTo(0, 1e-12));
    const steps = 400;
    for (var i = 1; i <= steps; i++) {
      final x = i / steps;
      final y = spline.evaluate(x);
      expect(y + 1e-12, greaterThanOrEqualTo(previous), reason: 'x=$x');
      // No overshoot: stay inside the segment's ordinate range.
      var segment = 0;
      while (segment < xs.length - 2 && x > xs[segment + 1]) {
        segment += 1;
      }
      final lo = ys[segment] < ys[segment + 1] ? ys[segment] : ys[segment + 1];
      final hi = ys[segment] < ys[segment + 1] ? ys[segment + 1] : ys[segment];
      expect(y, greaterThanOrEqualTo(lo - 1e-12), reason: 'undershoot x=$x');
      expect(y, lessThanOrEqualTo(hi + 1e-12), reason: 'overshoot x=$x');
      previous = y;
    }
    expect(spline.evaluate(-1), closeTo(0, 1e-12));
    expect(spline.evaluate(2), closeTo(1, 1e-12));
    expect(spline.evaluate(0.2), closeTo(0.05, 1e-12));
    expect(spline.evaluate(0.35), closeTo(0.7, 1e-12));
  });

  test('two-point identity spline is exactly linear', () {
    final spline = MonotoneCubicSpline.identity();
    for (var i = 0; i <= 20; i++) {
      final x = i / 20;
      expect(spline.evaluate(x), closeTo(x, 1e-12));
    }
  });

  test('RGB curves can be adjusted independently of the luma master', () {
    final redOnly = RgbLumaCurvesNode(
      red: MonotoneCubicSpline(const [
        CurveControlPoint(0, 0),
        CurveControlPoint(1, 0.5),
      ]),
    );
    final red = redOnly.evaluate(const Rgb(1, 0.4, 0.2));
    expect(red.r, closeTo(0.5, 1e-12));
    expect(red.g, closeTo(0.4, 1e-12));
    expect(red.b, closeTo(0.2, 1e-12));

    // Luma curve of 0.5 on mid gray halves luma and scales RGB together.
    final lumaHalf = RgbLumaCurvesNode(
      luma: MonotoneCubicSpline(const [
        CurveControlPoint(0, 0),
        CurveControlPoint(1, 0.5),
      ]),
    );
    const gray = Rgb(0.4, 0.4, 0.4);
    final scaled = lumaHalf.evaluate(gray);
    expectRgb(scaled, const Rgb(0.2, 0.2, 0.2));

    // Combined: luma scale then a lifted blue curve.
    final combined = RgbLumaCurvesNode(
      luma: MonotoneCubicSpline(const [
        CurveControlPoint(0, 0),
        CurveControlPoint(1, 0.5),
      ]),
      blue: MonotoneCubicSpline(const [
        CurveControlPoint(0, 0),
        CurveControlPoint(1, 1),
        // identity blue — keep chromaticity after luma scale
      ]),
    );
    // The (0,0)-(1,1) blue curve is identity; result stays the luma-scaled gray.
    expectRgb(combined.evaluate(gray), const Rgb(0.2, 0.2, 0.2));

    final boostBlue = RgbLumaCurvesNode(
      luma: MonotoneCubicSpline(const [
        CurveControlPoint(0, 0),
        CurveControlPoint(1, 0.5),
      ]),
      blue: MonotoneCubicSpline(const [
        CurveControlPoint(0, 0),
        CurveControlPoint(1, 1.5),
      ]),
    );
    final graded = boostBlue.evaluate(const Rgb(0.4, 0.4, 0.4));
    expect(graded.r, closeTo(0.2, 1e-12));
    expect(graded.g, closeTo(0.2, 1e-12));
    expect(graded.b, closeTo(0.3, 1e-12));
  });

  test('duplicate or non-finite control points are refused', () {
    expect(
      () => MonotoneCubicSpline(const [
        CurveControlPoint(0, 0),
        CurveControlPoint(0, 1),
      ]),
      throwsA(
        isA<StudioException>().having((e) => e.code, 'code', colorGradeInvalid),
      ),
    );
    expect(
      () => MonotoneCubicSpline(const [CurveControlPoint(0, 0)]),
      throwsA(
        isA<StudioException>().having((e) => e.code, 'code', colorGradeInvalid),
      ),
    );
    expect(
      () => MonotoneCubicSpline(const [
        CurveControlPoint(0, 0),
        CurveControlPoint(double.nan, 1),
      ]),
      throwsA(
        isA<StudioException>().having((e) => e.code, 'code', colorGradeInvalid),
      ),
    );
  });
}
