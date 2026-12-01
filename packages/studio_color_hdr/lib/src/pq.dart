import 'dart:math' as math;

/// ITU-T ST 2084 / Rec.2100 PQ EOTF and inverse EOTF.
/// Luminance is in nits (cd/m²). Encoded values are in [0, 1].
final class St2084Pq {
  const St2084Pq();

  static const m1 = 2610 / 16384;
  static const m2 = 2523 / 32;
  static const c1 = 3424 / 4096;
  static const c2 = 2413 / 128;
  static const c3 = 2392 / 128;
  static const peakNits = 10000.0;

  /// Inverse EOTF: linear nits → PQ code.
  double fromNits(double nits) {
    final y = (nits / peakNits).clamp(0.0, 1.0);
    final ym = math.pow(y, m1).toDouble();
    return math.pow((c1 + c2 * ym) / (1 + c3 * ym), m2).toDouble();
  }

  /// EOTF: PQ code → linear nits.
  double toNits(double code) {
    final n = code.clamp(0.0, 1.0);
    final np = math.pow(n, 1 / m2).toDouble();
    final denom = c2 - c3 * np;
    if (denom <= 0) return 0;
    final num = np - c1;
    if (num <= 0) return 0;
    return peakNits * math.pow(num / denom, 1 / m1).toDouble();
  }
}
