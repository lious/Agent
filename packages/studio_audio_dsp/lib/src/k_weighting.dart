/// ITU-R BS.1770-4 K-weighting: high-shelf pre-filter + RLB high-pass.
/// 48 kHz coefficients match the official table to machine precision.
library;

import 'dart:math' as math;

import 'biquad.dart';

final class KWeighting {
  KWeighting._(this.sampleRate, this.pre, this.rlb);

  factory KWeighting.forSampleRate(int sampleRate) {
    return KWeighting._(
      sampleRate,
      highShelf(
        sampleRate: sampleRate.toDouble(),
        f0: 1681.974450955533,
        dbGain: 3.999843853973347,
        q: 0.7071752369554196,
      ),
      rlbHighPass(
        sampleRate: sampleRate.toDouble(),
        f0: 38.13547087602444,
        q: 0.5003270373238773,
      ),
    );
  }

  final int sampleRate;
  final Biquad pre;
  final Biquad rlb;

  static Biquad highShelf({
    required double sampleRate,
    required double f0,
    required double dbGain,
    required double q,
  }) {
    final k = math.tan(math.pi * f0 / sampleRate);
    final vh = math.pow(10, dbGain / 20).toDouble();
    final vb = math.pow(vh, 0.4996667741545416).toDouble();
    final a0 = 1.0 + k / q + k * k;
    return Biquad(
      (vh + vb * k / q + k * k) / a0,
      2.0 * (k * k - vh) / a0,
      (vh - vb * k / q + k * k) / a0,
      2.0 * (k * k - 1.0) / a0,
      (1.0 - k / q + k * k) / a0,
    );
  }

  /// Official ITU RLB numerator is the unnormalized (1 − z⁻¹)² pair.
  static Biquad rlbHighPass({
    required double sampleRate,
    required double f0,
    required double q,
  }) {
    final k = math.tan(math.pi * f0 / sampleRate);
    final a0 = 1.0 + k / q + k * k;
    return Biquad(
      1.0,
      -2.0,
      1.0,
      2.0 * (k * k - 1.0) / a0,
      (1.0 - k / q + k * k) / a0,
    );
  }

  List<double> process(List<double> input) {
    final pre = this.pre.fresh();
    final rlb = this.rlb.fresh();
    return [for (final sample in input) rlb.process(pre.process(sample))];
  }
}
