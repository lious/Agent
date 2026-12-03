import 'dart:typed_data';

import 'package:studio_color_hdr/studio_color_hdr.dart';
import 'package:test/test.dart';

void expectRgb(Rgb actual, Rgb expected, {double eps = 1e-12}) {
  expect(actual.r, closeTo(expected.r, eps), reason: 'R $actual vs $expected');
  expect(actual.g, closeTo(expected.g, eps), reason: 'G');
  expect(actual.b, closeTo(expected.b, eps), reason: 'B');
}

void main() {
  const red = Rgb(1, 0, 0);
  const green = Rgb(0, 1, 0);
  const blue = Rgb(0, 0, 1);
  const black = Rgb(0, 0, 0);
  const white = Rgb(1, 1, 1);

  test('pure-red hue window wraps 0° and leaves green and blue untouched', () {
    const qualifier = HslSecondaryQualifier(
      hue: HslBand(min: 330, max: 30, wrapHue: true),
      gain: 0.5,
    );
    expect(rgbToHsl(red).$1, closeTo(0, 1e-12));
    expect(qualifier.matte(red), closeTo(1, 1e-12));
    expect(qualifier.matte(green), closeTo(0, 1e-12));
    expect(qualifier.matte(blue), closeTo(0, 1e-12));
    expectRgb(qualifier.evaluate(green), green);
    expectRgb(qualifier.evaluate(blue), blue);
    final gradedRed = qualifier.evaluate(red);
    expect(gradedRed.r, closeTo(0.5, 1e-9));
    expect(gradedRed.g, closeTo(0, 1e-9));
    expect(gradedRed.b, closeTo(0, 1e-9));
  });

  test('hue feather ramps between the hard window and its exterior', () {
    const qualifier = HslSecondaryQualifier(
      hue: HslBand(min: 330, max: 30, feather: 20, wrapHue: true),
    );
    expect(qualifier.matte(red), closeTo(1, 1e-12));
    expect(qualifier.matte(green), closeTo(0, 1e-12));
    // 40° is 10° past the hard edge at 30°, halfway through a 20° feather.
    final edge = hslToRgb(40, 1, 0.5);
    expect(qualifier.matte(edge), closeTo(0.5, 1e-9));
    final inside = hslToRgb(20, 1, 0.5);
    expect(qualifier.matte(inside), closeTo(1, 1e-12));
  });

  test('local hue, saturation, and gain adjustments mix by matte only', () {
    const qualifier = HslSecondaryQualifier(
      hue: HslBand(min: 350, max: 10, wrapHue: true),
      hueShift: 120,
      saturationGain: 1,
      gain: 1,
    );
    final shifted = qualifier.evaluate(red);
    expect(qualifier.matte(red), closeTo(1, 1e-12));
    // Red rotated 120° becomes green.
    expect(shifted.r, closeTo(0, 1e-9));
    expect(shifted.g, closeTo(1, 1e-9));
    expect(shifted.b, closeTo(0, 1e-9));
    expectRgb(qualifier.evaluate(green), green);
    expectRgb(qualifier.evaluate(blue), blue);
  });

  test('invert flips the matte so the complementary colors are graded', () {
    const qualifier = HslSecondaryQualifier(
      hue: HslBand(min: 330, max: 30, wrapHue: true),
      invert: true,
      gain: 0.25,
    );
    expect(qualifier.matte(red), closeTo(0, 1e-12));
    expect(qualifier.matte(green), closeTo(1, 1e-12));
    expectRgb(qualifier.evaluate(red), red);
    expect(qualifier.evaluate(green).g, closeTo(0.25, 1e-9));
  });

  test(
    'saturation and luma bands isolate a key, and the matte can be written out',
    () {
      const qualifier = HslSecondaryQualifier(
        hue: HslBand.fullHue,
        saturation: HslBand(min: 0.5, max: 1, feather: 0.1),
        luminance: HslBand(min: 0.2, max: 0.8),
      );
      expect(qualifier.matte(red), closeTo(1, 1e-12));
      expect(qualifier.matte(white), closeTo(0, 1e-12));
      expect(qualifier.matte(black), closeTo(0, 1e-12));
      // Mid gray is unsaturated.
      expect(qualifier.matte(const Rgb(0.5, 0.5, 0.5)), closeTo(0, 1e-12));

      final rgba = Uint8List.fromList([
        255,
        0,
        0,
        255,
        0,
        0,
        0,
        128,
        255,
        255,
        255,
        64,
      ]);
      qualifier.writeMatteRgba8(rgba, width: 3, height: 1);
      expect(rgba[0], 255);
      expect(rgba[1], 255);
      expect(rgba[2], 255);
      expect(rgba[3], 255);
      expect(rgba[4], 0);
      expect(rgba[7], 128);
      expect(rgba[8], 0);
      expect(rgba[11], 64);
    },
  );
}
