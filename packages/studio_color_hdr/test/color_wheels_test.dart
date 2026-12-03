import 'package:studio_color_hdr/studio_color_hdr.dart';
import 'package:test/test.dart';

void expectRgb(Rgb actual, Rgb expected, {double eps = 1e-12}) {
  expect(actual.r, closeTo(expected.r, eps), reason: 'R');
  expect(actual.g, closeTo(expected.g, eps), reason: 'G');
  expect(actual.b, closeTo(expected.b, eps), reason: 'B');
}

void main() {
  const shadows = Rgb(0.1, 0.1, 0.1);
  const mid = Rgb(0.5, 0.5, 0.5);
  const highlights = Rgb(0.9, 0.9, 0.9);
  const black = Rgb(0, 0, 0);
  const white = Rgb(1, 1, 1);

  test('neutral wheels are a strict identity, including endpoints', () {
    const wheels = ColorWheelsNode.identity;
    expect(wheels.isNeutral, isTrue);
    for (final sample in [
      black,
      shadows,
      mid,
      highlights,
      white,
      const Rgb(0.2, 0.5, 0.9),
      const Rgb(1, 0, 0),
    ]) {
      expectRgb(wheels.evaluate(sample), sample);
    }
  });

  test('lift raises shadows more than highlights and leaves white still', () {
    const wheels = ColorWheelsNode(lift: Rgb(0.2, 0.2, 0.2));
    final low = wheels.evaluate(shadows);
    final high = wheels.evaluate(highlights);
    final peak = wheels.evaluate(white);
    expect(low.r - shadows.r, greaterThan(high.r - highlights.r));
    expect(low.r, closeTo(0.1 * 1 + 0.2 * 0.9, 1e-12));
    expect(peak.r, closeTo(1.0, 1e-12));
    expect(wheels.evaluate(black).r, closeTo(0.2, 1e-12));
  });

  test('gain scales the white point and leaves black at zero', () {
    const wheels = ColorWheelsNode(gain: Rgb(1.25, 1.25, 1.25));
    expectRgb(wheels.evaluate(black), black);
    expectRgb(wheels.evaluate(white), const Rgb(1.25, 1.25, 1.25));
    final lowDelta = wheels.evaluate(shadows).r - shadows.r;
    final highDelta = wheels.evaluate(highlights).r - highlights.r;
    expect(highDelta, greaterThan(lowDelta));
  });

  test('gamma > 1 brightens midtones and keeps 0 and 1 fixed', () {
    const wheels = ColorWheelsNode(gamma: Rgb(2, 2, 2));
    expectRgb(wheels.evaluate(black), black);
    expectRgb(wheels.evaluate(white), white);
    final lifted = wheels.evaluate(mid);
    expect(lifted.r, closeTo(0.7071067811865476, 1e-12));
    expect(lifted.r, greaterThan(mid.r));
    const darken = ColorWheelsNode(gamma: Rgb(0.5, 0.5, 0.5));
    expect(darken.evaluate(mid).r, closeTo(0.25, 1e-12));
    expect(darken.evaluate(mid).r, lessThan(mid.r));
  });

  test('saturation 0 collapses to luma; saturation > 1 increases chroma', () {
    const red = Rgb(1, 0, 0);
    final luma = rec709Luma(1, 0, 0);
    const desat = ColorWheelsNode(saturation: 0);
    expectRgb(desat.evaluate(red), Rgb(luma, luma, luma));
    const punch = ColorWheelsNode(saturation: 2);
    final boosted = punch.evaluate(red);
    expect(boosted.r - luma, closeTo(2 * (1 - luma), 1e-12));
    expect(boosted.g, lessThan(0));
    expect(boosted.b, lessThan(0));
    expectRgb(const ColorWheelsNode(saturation: 1).evaluate(red), red);
  });

  test('temperature and tint have the documented warm/cool and green/magenta directions', () {
    final warm = const ColorWheelsNode(temperature: 0.25).evaluate(mid);
    expect(warm.r, greaterThan(mid.r));
    expect(warm.b, lessThan(mid.b));
    expect(warm.r, greaterThan(warm.b));

    final cool = const ColorWheelsNode(temperature: -0.25).evaluate(mid);
    expect(cool.b, greaterThan(mid.b));
    expect(cool.r, lessThan(mid.r));
    expect(cool.b, greaterThan(cool.r));

    final green = const ColorWheelsNode(tint: 0.25).evaluate(mid);
    expect(green.g, greaterThan(mid.g));
    expect(green.g, greaterThan(green.r));
    expect(green.g, greaterThan(green.b));

    final magenta = const ColorWheelsNode(tint: -0.25).evaluate(mid);
    expect(magenta.g, lessThan(mid.g));
    expect(magenta.r, greaterThan(magenta.g));
    expect(magenta.b, greaterThan(magenta.g));
  });
}
