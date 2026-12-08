/// ADR 0608 — v4 1:1 BEHAVIOR coverage (named test title = catalog id).
import 'package:studio_color_hdr/studio_color_hdr.dart';
import 'package:test/test.dart';

void main() {
  test('BEHAVIOR.type.studio_color_hdr.St2084Pq distinct product assert', () {
    const pq = St2084Pq();
    expect(pq.fromNits(10000), closeTo(1, 1e-6));
  });

  test('BEHAVIOR.type.studio_color_hdr.HlgAribB67 distinct product assert', () {
    const h = HlgAribB67();
    expect(h.eotf(h.oetf(0.25)), closeTo(0.25, 1e-9));
  });

  test('BEHAVIOR.type.studio_color_hdr.ToneMapEvaluator distinct product assert', () {
    const e = ToneMapEvaluator();
    expect(e.reinhard(1000, sourcePeakNits: 1000, targetPeakNits: 100), closeTo(100, 1e-6));
  });

  test('BEHAVIOR.type.studio_color_hdr.HdrColorPipeline distinct product assert', () {
    final p = HdrColorPipeline();
    expect(p.needsTonemapConfirmation(), isTrue);
  });

  test('BEHAVIOR.surface.studio_color_hdr.ToneMapRequest distinct product assert', () {
    const r = ToneMapRequest(operator: ToneMapOperator.reinhard, targetSdrPeakNits: 100, confirmed: true);
    expect(r.confirmed, isTrue);
  });

  test('BEHAVIOR.type.studio_color_hdr.Rgb distinct product assert', () {
    expect(const Rgb(1,0,0).clip().inUnitGamut, isTrue);
  });

  test('BEHAVIOR.type.studio_color_hdr.GamutConverter distinct product assert', () {
    const g = GamutConverter();
    expect(g.rec2020To709(const Rgb(1,0,0)).isFinite, isTrue);
  });

  test('BEHAVIOR.type.studio_color_hdr.ColorVolume distinct product assert', () {
    expect(ColorVolume.rec2020Pq10.isHdr, isTrue);
  });

  test('BEHAVIOR.type.studio_color_hdr.CubeLut3D distinct product assert', () {
    final lut = CubeLut3D.identity(size: 3);
    expect(lut.sample(0.5, 0.5, 0.5).r, closeTo(0.5, 1e-9));
  });

  test('BEHAVIOR.type.studio_color_hdr.ColorLut3d distinct product assert', () {
    final lut = ColorLut3d.identity(size: 3);
    expect(lut.transform(const Rgb(0.2,0.3,0.4)).r, closeTo(0.2, 1e-9));
  });

  test('BEHAVIOR.type.studio_color_hdr.MonotoneCubicSpline distinct product assert', () {
    final s = MonotoneCubicSpline.identity();
    expect(s.evaluate(0.5), closeTo(0.5, 1e-12));
  });

  test('BEHAVIOR.type.studio_color_hdr.ThreeStageLutPipeline distinct product assert', () {
    final p = ThreeStageLutPipeline(inputLut: ColorLut3d.identity(), creativeLut: ColorLut3d.identity(), outputLut: ColorLut3d.identity());
    expect(p.evaluate(const Rgb(0.1,0.2,0.3)).g, closeTo(0.2, 1e-9));
  });

  test('BEHAVIOR.type.studio_color_hdr.DisplayColorCapability distinct product assert', () {
    expect(DisplayColorCapability.unverifiedSdr.numericOnly, isTrue);
  });

  test('BEHAVIOR.type.studio_color_hdr.MasteringLuminance distinct product assert', () {
    expect(const MasteringLuminance().maxLuminanceNits, greaterThan(100));
  });

}
