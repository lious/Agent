import 'package:studio_color_hdr/studio_color_hdr.dart';
import 'package:test/test.dart';

void main() {
  const pq = St2084Pq();
  const hlg = HlgAribB67();
  const mapper = ToneMapEvaluator();
  const gamut = GamutConverter();

  test('ST 2084 PQ EOTF matches published 100/1000/10000 nit anchors', () {
    expect(pq.fromNits(100), closeTo(0.508078421517399, 1e-12));
    expect(pq.fromNits(1000), closeTo(0.751827096247041, 1e-12));
    expect(pq.fromNits(10000), closeTo(1.0, 1e-15));
    expect(pq.toNits(0), 0);
    expect(pq.toNits(1), closeTo(10000, 1e-9));
    for (final nits in [0.1, 1.0, 100.0, 203.0, 1000.0, 4000.0, 10000.0]) {
      expect(pq.toNits(pq.fromNits(nits)), closeTo(nits, 1e-9));
    }
  });

  test('HLG OETF/EOTF is invertible and 1/12 maps to 0.5', () {
    expect(hlg.oetf(0), 0);
    expect(hlg.oetf(1 / 12), closeTo(0.5, 1e-15));
    expect(hlg.eotf(0.5), closeTo(1 / 12, 1e-15));
    for (final e in [0.0, 1 / 12, 0.25, 0.5, 0.8, 1.0]) {
      expect(hlg.eotf(hlg.oetf(e)), closeTo(e, 1e-9));
    }
  });

  test('Rec.2020 white stays D65 in Rec.709; 2020 red is out of gamut', () {
    final white = gamut.rec2020To709(const Rgb(1, 1, 1));
    expect(white.r, closeTo(1.0, 1e-9));
    expect(white.g, closeTo(1.0, 1e-9));
    expect(white.b, closeTo(1.0, 1e-9));
    final red = gamut.diagnose(gamut.rec2020To709(const Rgb(1, 0, 0)));
    expect(red.outOfGamut, isTrue);
    expect(red.converted.r, greaterThan(1));
    expect(red.converted.g, lessThan(0));
    expect(red.clipped.inUnitGamut, isTrue);
  });

  test('Reinhard, Hable, and BT.2390 are monotonic, finite, and bit-identical', () {
    const sourcePeak = 1000.0;
    const target = 100.0;
    final steps = [
      for (var i = 0; i <= 48; i++) sourcePeak * (i / 48),
    ];
    for (final operator in ToneMapOperator.values) {
      double? previous;
      final first = <double>[];
      for (final nits in steps) {
        final mapped = mapper.apply(
          operator,
          nits,
          sourcePeakNits: sourcePeak,
          targetPeakNits: target,
        );
        expect(mapped.isFinite, isTrue, reason: '$operator $nits');
        expect(mapped, greaterThanOrEqualTo(0));
        if (previous != null) {
          expect(
            mapped + 1e-12,
            greaterThanOrEqualTo(previous),
            reason: '$operator $previous -> $mapped at $nits',
          );
        }
        previous = mapped;
        first.add(mapped);
      }
      final second = [
        for (final nits in steps)
          mapper.apply(
            operator,
            nits,
            sourcePeakNits: sourcePeak,
            targetPeakNits: target,
          ),
      ];
      expect(second, first);
      expect(
        mapper.apply(
          operator,
          sourcePeak,
          sourcePeakNits: sourcePeak,
          targetPeakNits: target,
        ),
        closeTo(target, 1e-9),
      );
    }
  });
}
