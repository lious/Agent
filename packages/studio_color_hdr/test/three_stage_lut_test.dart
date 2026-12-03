import 'dart:typed_data';

import 'package:studio_color_hdr/studio_color_hdr.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:test/test.dart';

Matcher closeRgb(Rgb expected, {double eps = 1e-12}) => predicate<Rgb>((rgb) {
  return (rgb.r - expected.r).abs() <= eps &&
      (rgb.g - expected.g).abs() <= eps &&
      (rgb.b - expected.b).abs() <= eps;
}, 'RGB $expected ± $eps');

void main() {
  test('identity stages and strength 0 leave in-gamut pixels unchanged', () {
    final pipeline = ThreeStageLutPipeline(
      inputLut: ColorLut3d.identity(),
      creativeLut: ColorLut3d.channelGain(r: 0.25, g: 0.25, b: 0.25),
      creativeStrength: 0,
      outputLut: ColorLut1d.identity(),
    );
    const mid = Rgb(0.25, 0.5, 0.75);
    expect(pipeline.evaluate(mid), closeRgb(mid));
    expect(pipeline.evaluate(const Rgb(0, 0, 0)), closeRgb(const Rgb(0, 0, 0)));
    expect(pipeline.evaluate(const Rgb(1, 1, 1)), closeRgb(const Rgb(1, 1, 1)));
  });

  test('stages run in Input → Creative → Output order', () {
    // Non-commutative channel swaps so a reordering is observable.
    final input = ColorLut3d.fromMapper((r, g, b) => Rgb(g, r, b));
    final creative = ColorLut3d.fromMapper((r, g, b) => Rgb(r, b, g));
    final output = ColorLut3d.fromMapper((r, g, b) => Rgb(r + 0.1, g, b));
    final pipeline = ThreeStageLutPipeline(
      inputLut: input,
      creativeLut: creative,
      creativeStrength: 1,
      outputLut: output,
      gamutGuard: const GamutGuard(mode: GamutGuardMode.clamp),
    );
    // (1, 0, 0) → swap R/G → (0, 1, 0) → swap G/B → (0, 0, 1) → +0.1 R
    expect(
      pipeline.evaluate(const Rgb(1, 0, 0)),
      closeRgb(const Rgb(0.1, 0, 1)),
    );
    // Creative first would yield (0.1, 1, 0) instead.
    final reversed = ThreeStageLutPipeline(
      inputLut: creative,
      creativeLut: input,
      creativeStrength: 1,
      outputLut: output,
    );
    expect(
      reversed.evaluate(const Rgb(1, 0, 0)),
      closeRgb(const Rgb(0.1, 1, 0)),
    );
  });

  test('creative strength 0 / 0.5 / 1 mixes the creative LUT', () {
    final creative = ColorLut3d.channelGain(r: 0, g: 1, b: 1);
    const src = Rgb(1, 0.4, 0.2);
    Rgb run(double strength) => ThreeStageLutPipeline(
      creativeLut: creative,
      creativeStrength: strength,
      gamutGuard: const GamutGuard(mode: GamutGuardMode.clamp),
    ).evaluate(src);

    expect(run(0), closeRgb(src));
    expect(run(1), closeRgb(const Rgb(0, 0.4, 0.2)));
    final half = run(0.5);
    expect(half.r, closeTo(0.5, 1e-12));
    expect(half.g, closeTo(0.4, 1e-12));
    expect(half.b, closeTo(0.2, 1e-12));
  });

  test(
    'gamut guard clamps out-of-range values and rejects non-finite samples',
    () {
      final gain = ColorLut3d.channelGain(r: 4, g: 4, b: 4);
      final clamped = ThreeStageLutPipeline(
        inputLut: gain,
        gamutGuard: const GamutGuard(mode: GamutGuardMode.clamp),
      );
      expect(
        clamped.evaluate(const Rgb(1, 1, 1)),
        closeRgb(const Rgb(1, 1, 1)),
      );
      expect(
        clamped.evaluate(const Rgb(-2, 0.3, 8)),
        closeRgb(const Rgb(0, 1, 1)),
      );

      final soft = ThreeStageLutPipeline(
        inputLut: gain,
        gamutGuard: const GamutGuard(mode: GamutGuardMode.softClip, knee: 0.2),
      );
      final high = soft.evaluate(const Rgb(1, 1, 1));
      expect(high.r, lessThanOrEqualTo(1));
      expect(high.r, greaterThan(0.8));
      expect(high.isFinite, isTrue);
      expect(high.inUnitGamut, isTrue);

      final nan = clamped.evaluate(
        const Rgb(double.nan, double.infinity, double.negativeInfinity),
      );
      expect(nan.isFinite, isTrue);
      expect(nan.inUnitGamut, isTrue);
    },
  );

  test('batch RGBA8 and RGB float buffers match single-pixel evaluation', () {
    final pipeline = ThreeStageLutPipeline(
      inputLut: ColorLut3d.channelGain(r: 0.5, g: 1, b: 1),
      creativeLut: ColorLut3d.fromMapper((r, g, b) => Rgb(r, g * 0.5, b)),
      creativeStrength: 1,
      outputLut: ColorLut1d.channelGain(r: 1, g: 1, b: 0.5),
    );
    const src = Rgb(1, 1, 1);
    final expected = pipeline.evaluate(src);

    final rgb = Float64List.fromList([1, 1, 1, 0.2, 0.4, 0.8]);
    pipeline.applyRgbFloat(rgb);
    expect(rgb[0], closeTo(expected.r, 1e-12));
    expect(rgb[1], closeTo(expected.g, 1e-12));
    expect(rgb[2], closeTo(expected.b, 1e-12));
    final second = pipeline.evaluate(const Rgb(0.2, 0.4, 0.8));
    expect(rgb[3], closeTo(second.r, 1e-12));
    expect(rgb[4], closeTo(second.g, 1e-12));
    expect(rgb[5], closeTo(second.b, 1e-12));

    final rgba = Uint8List.fromList([255, 255, 255, 128, 0, 0, 0, 255]);
    pipeline.applyRgba8(rgba, width: 2, height: 1);
    expect(rgba[0], toByte(expected.r));
    expect(rgba[1], toByte(expected.g));
    expect(rgba[2], toByte(expected.b));
    expect(rgba[3], 128);
    expect(rgba[7], 255);

    expect(
      () => pipeline.applyRgbFloat(Float64List.fromList([1, 2])),
      throwsA(
        isA<StudioException>().having((e) => e.code, 'code', lutTableInvalid),
      ),
    );
  });
}
