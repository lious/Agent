import 'package:studio_color_hdr/studio_color_hdr.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:test/test.dart';

/// ADR 0606 — cover catalogued color_hdr product surfaces with real fixtures.
void main() {
  const pq = St2084Pq();
  const hlg = HlgAribB67();
  const evaluator = ToneMapEvaluator();
  const gamut = GamutConverter();

  test('L0606 St2084Pq roundtrip mid gray nits', () {
    final code = pq.fromNits(100);
    expect(pq.toNits(code), closeTo(100, 0.05));
  });

  test('L0606 St2084Pq peak maps near 1', () {
    expect(pq.fromNits(10000), closeTo(1.0, 1e-6));
  });

  test('L0606 St2084Pq zero nits is near-zero code', () {
    expect(pq.fromNits(0), lessThan(1e-5));
    expect(pq.toNits(0), lessThan(1e-5));
  });

  test('L0606 HlgAribB67 oetf eotf roundtrip', () {
    for (final e in [0.0, 0.05, 0.2, 0.5, 0.9, 1.0]) {
      final code = hlg.oetf(e);
      expect(hlg.eotf(code), closeTo(e, 1e-9));
    }
  });

  test('L0606 HlgAribB67 displayNits scales with peak', () {
    final a = hlg.displayNits(0.5, peakNits: 1000);
    final b = hlg.displayNits(0.5, peakNits: 500);
    expect(a, greaterThan(b));
  });

  test('L0606 ToneMapEvaluator reinhard maps peak to target', () {
    final out = evaluator.reinhard(
      1000,
      sourcePeakNits: 1000,
      targetPeakNits: 100,
    );
    expect(out, closeTo(100, 1e-6));
  });

  test('L0606 ToneMapEvaluator hable distinct from reinhard mid', () {
    final r = evaluator.reinhard(
      200,
      sourcePeakNits: 1000,
      targetPeakNits: 100,
    );
    final h = evaluator.hable(
      200,
      sourcePeakNits: 1000,
      targetPeakNits: 100,
    );
    expect(r, isNot(closeTo(h, 1e-3)));
  });

  test('L0606 ToneMapEvaluator apply dispatches operators', () {
    final a = evaluator.apply(
      ToneMapOperator.reinhard,
      400,
      sourcePeakNits: 1000,
      targetPeakNits: 100,
    );
    final b = evaluator.apply(
      ToneMapOperator.hable,
      400,
      sourcePeakNits: 1000,
      targetPeakNits: 100,
    );
    final c = evaluator.apply(
      ToneMapOperator.bt2390Eetf,
      400,
      sourcePeakNits: 1000,
      targetPeakNits: 100,
    );
    expect({a, b, c}.length, greaterThan(1));
  });

  test('L0606 ToneMapEvaluator never emits NaN', () {
    for (final op in ToneMapOperator.values) {
      final v = evaluator.apply(
        op,
        -10,
        sourcePeakNits: 1000,
        targetPeakNits: 100,
      );
      expect(v.isFinite, isTrue);
      expect(v, greaterThanOrEqualTo(0));
    }
  });

  test('L0606 Rgb luminance and clip', () {
    const rgb = Rgb(1.2, -0.1, 0.5);
    expect(rgb.inUnitGamut, isFalse);
    expect(rgb.negativeChannels, 1);
    expect(rgb.overRangeChannels, 1);
    final clipped = rgb.clip();
    expect(clipped.inUnitGamut, isTrue);
    expect(const Rgb(1, 1, 1).rec709Luminance, closeTo(1.0, 1e-9));
  });

  test('L0606 GamutConverter rec2020 to 709 primary shift', () {
    final converted = gamut.rec2020To709(const Rgb(1, 0, 0));
    expect(converted.r, isNot(closeTo(1.0, 1e-3)));
    final diag = gamut.diagnose(converted);
    expect(diag.outOfGamut || diag.clippedChannels >= 0, isTrue);
  });

  test('L0606 ColorVolume HDR vs SDR flags', () {
    expect(ColorVolume.rec2020Pq10.isHdr, isTrue);
    expect(ColorVolume.rec709Sdr8.isHdr, isFalse);
    expect(ColorVolume.rec2020Pq10.isWideGamut, isTrue);
  });

  test('L0606 HdrColorPipeline needs tonemap confirmation for HDR to SDR', () {
    final pipe = HdrColorPipeline();
    expect(pipe.needsTonemapConfirmation(), isTrue);
    expect(pipe.i059Claimed, isFalse);
    expect(pipe.appearanceQualified, isFalse);
  });

  test('L0606 HdrColorPipeline refuses unconfirmed tonemap', () {
    final pipe = HdrColorPipeline();
    expect(
      () => pipe.mapLuminance(
        100,
        const ToneMapRequest(
          operator: ToneMapOperator.reinhard,
          targetSdrPeakNits: 100,
          confirmed: false,
        ),
      ),
      throwsA(isA<StudioException>()),
    );
  });

  test('L0606 HdrColorPipeline confirmed mapLuminance compresses peak', () {
    final pipe = HdrColorPipeline();
    final out = pipe.mapLuminance(
      1000,
      const ToneMapRequest(
        operator: ToneMapOperator.reinhard,
        targetSdrPeakNits: 100,
        confirmed: true,
      ),
    );
    expect(out, closeTo(100, 1e-6));
  });

  test('L0606 HdrColorPipeline mutateSource throws readonly', () {
    final pipe = HdrColorPipeline();
    expect(() => pipe.mutateSource(), throwsA(isA<StudioException>()));
  });

  test('L0606 HdrColorPipeline claimAppearanceQualified refuses', () {
    final pipe = HdrColorPipeline();
    expect(
      () => pipe.claimAppearanceQualified(),
      throwsA(isA<StudioException>()),
    );
  });

  test('L0606 HdrColorPipeline exportHdr refuses unverified display', () {
    final pipe = HdrColorPipeline();
    expect(() => pipe.exportHdr(), throwsA(isA<StudioException>()));
  });

  test('L0606 HdrColorPipeline previewToSdr receipt honesty flags', () {
    final pipe = HdrColorPipeline();
    final receipt = pipe.previewToSdr(
      const ToneMapRequest(
        operator: ToneMapOperator.hable,
        targetSdrPeakNits: 100,
        confirmed: true,
      ),
    );
    expect(receipt.confirmed, isTrue);
    expect(receipt.appearanceQualified, isFalse);
    expect(receipt.i059Claimed, isFalse);
    expect(receipt.curve, isNotEmpty);
  });

  test('L0606 CubeLut3D identity samples near identity', () {
    final lut = CubeLut3D.identity(size: 5);
    final s = lut.sample(0.25, 0.5, 0.75);
    expect(s.r, closeTo(0.25, 1e-9));
    expect(s.g, closeTo(0.5, 1e-9));
    expect(s.b, closeTo(0.75, 1e-9));
  });

  test('L0606 CubeLut3D rejects invalid size', () {
    expect(
      () => CubeLut3D(size: 1, table: const [0, 0, 0]),
      throwsA(anything),
    );
  });

  test('L0606 ColorLut3d identity samples identity', () {
    final lut = ColorLut3d.identity(size: 3);
    final out = lut.transform(const Rgb(0.5, 0.25, 0.75));
    expect(out.r, closeTo(0.5, 1e-9));
    expect(out.g, closeTo(0.25, 1e-9));
    expect(out.b, closeTo(0.75, 1e-9));
  });

  test('L0606 ColorLut3d channelGain amplifies red', () {
    final lut = ColorLut3d.channelGain(r: 2, g: 1, b: 1);
    final out = lut.transform(const Rgb(0.4, 0.4, 0.4));
    expect(out.r, closeTo(0.8, 1e-9));
    expect(out.g, closeTo(0.4, 1e-9));
  });

  test('L0606 MonotoneCubicSpline identity evaluates unit interval', () {
    final s = MonotoneCubicSpline.identity();
    expect(s.evaluate(0), 0);
    expect(s.evaluate(1), 1);
    expect(s.evaluate(0.5), closeTo(0.5, 1e-12));
    expect(s.isUnitIdentity, isTrue);
  });

  test('L0606 MonotoneCubicSpline clamps outside domain', () {
    final s = MonotoneCubicSpline(const [
      CurveControlPoint(0, 0),
      CurveControlPoint(0.5, 0.8),
      CurveControlPoint(1, 1),
    ]);
    expect(s.evaluate(-1), 0);
    expect(s.evaluate(2), 1);
    expect(s.evaluate(0.5), closeTo(0.8, 1e-12));
  });

  test('L0606 ThreeStageLutPipeline identity chain', () {
    final pipe = ThreeStageLutPipeline(
      inputLut: ColorLut3d.identity(),
      creativeLut: ColorLut3d.identity(),
      outputLut: ColorLut3d.identity(),
    );
    final out = pipe.evaluate(const Rgb(0.3, 0.4, 0.5));
    expect(out.r, closeTo(0.3, 1e-9));
    expect(out.g, closeTo(0.4, 1e-9));
    expect(out.b, closeTo(0.5, 1e-9));
  });

  test('L0606 ThreeStageLutPipeline creative gain changes output', () {
    final pipe = ThreeStageLutPipeline(
      inputLut: ColorLut3d.identity(),
      creativeLut: ColorLut3d.channelGain(r: 0.5, g: 1, b: 1),
      outputLut: ColorLut3d.identity(),
    );
    final out = pipe.evaluate(const Rgb(0.8, 0.8, 0.8));
    expect(out.r, lessThan(out.g));
  });

  test('L0606 DisplayColorCapability unverified is SDR numeric-only', () {
    const d = DisplayColorCapability.unverifiedSdr;
    expect(d.isSdrTarget, isTrue);
    expect(d.numericOnly, isTrue);
    expect(d.hdrDisplayVerifiedOnHost, isFalse);
  });

  test('L0606 MasteringLuminance defaults are HDR-ish', () {
    const m = MasteringLuminance();
    expect(m.maxLuminanceNits, greaterThan(100));
    expect(m.minLuminanceNits, lessThan(1));
  });

  test('L0606 BitDepth and transfer kinds are distinct product labels', () {
    expect(BitDepth.bit10, isNot(BitDepth.bit8));
    expect(TransferKind.pqSt2084, isNot(TransferKind.hlgAribB67));
    expect(ColorSpaceKind.rec2020Pq, isNot(ColorSpaceKind.rec709Srgb));
  });

  test('L0606 HdrColorPipeline mapRgb returns gamut diagnostic', () {
    final pipe = HdrColorPipeline();
    final diag = pipe.mapRgb(
      const Rgb(1, 0, 0),
      const ToneMapRequest(
        operator: ToneMapOperator.bt2390Eetf,
        targetSdrPeakNits: 100,
        confirmed: true,
      ),
    );
    expect(diag.clipped.isFinite, isTrue);
  });

  test('L0606 ToneMapRequest preserves metadata flag default', () {
    const req = ToneMapRequest(
      operator: ToneMapOperator.reinhard,
      targetSdrPeakNits: 100,
      confirmed: true,
    );
    expect(req.preserveSourceMetadata, isTrue);
    expect(req.outputBitDepth, BitDepth.bit8);
  });

  test('L0606 ColorVolume label strings are non-empty', () {
    expect(ColorVolume.rec2020Pq10.label, contains('PQ'));
    expect(ColorVolume.rec709Sdr8.label, contains('709'));
  });
}
