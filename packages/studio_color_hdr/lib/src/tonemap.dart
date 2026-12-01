import 'pq.dart';

enum ToneMapOperator { reinhard, hable, bt2390Eetf }

/// Deterministic numerical tone-map operators. Input and output are
/// linear luminance in nits. Operators are bit-identical across runs
/// on the same VM and never emit NaN or Inf.
final class ToneMapEvaluator {
  const ToneMapEvaluator({this.pq = const St2084Pq()});

  final St2084Pq pq;

  /// Extended Reinhard: source peak maps to [targetPeakNits].
  double reinhard(
    double nits, {
    required double sourcePeakNits,
    required double targetPeakNits,
  }) {
    final peak = sourcePeakNits <= 0 ? 1.0 : sourcePeakNits;
    final x = (nits < 0 ? 0.0 : nits) / peak;
    final compressed = x / (1 + x);
    // x = 1 → compressed = 0.5, so 2*compressed maps the peak to 1.
    return targetPeakNits * (2 * compressed);
  }

  /// Uncharted 2 / Hable filmic curve. Source peak maps to
  /// [targetPeakNits].
  double hable(
    double nits, {
    required double sourcePeakNits,
    required double targetPeakNits,
  }) {
    const white = 11.2;
    final peak = sourcePeakNits <= 0 ? 1.0 : sourcePeakNits;
    final x = (nits < 0 ? 0.0 : nits) / peak;
    return targetPeakNits * (_hablePartial(x * white) / _hablePartial(white));
  }

  double _hablePartial(double x) {
    const a = 0.15;
    const b = 0.50;
    const c = 0.10;
    const d = 0.20;
    const e = 0.02;
    const f = 0.30;
    return ((x * (a * x + c * b) + d * e) / (x * (a * x + b) + d * f)) - e / f;
  }

  /// ITU-R BT.2390-10 EETF (PQ domain, Hermite roll-off, optional
  /// black lift). Mid tones below the knee stay on the PQ identity;
  /// the source peak maps to [targetPeakNits].
  double bt2390Eetf(
    double nits, {
    required double sourcePeakNits,
    required double targetPeakNits,
    double targetMinNits = 0.0,
  }) {
    final srcPeak = sourcePeakNits <= 0 ? 10000.0 : sourcePeakNits;
    final tgtPeak = targetPeakNits <= 0 ? 100.0 : targetPeakNits;
    final e = pq.fromNits(nits < 0 ? 0.0 : nits);
    final eSrcMax = pq.fromNits(srcPeak);
    final eTgtMax = pq.fromNits(tgtPeak);
    final eTgtMin = targetMinNits <= 0 ? 0.0 : pq.fromNits(targetMinNits);
    if (eSrcMax <= 0) return 0;
    final e1 = (e / eSrcMax).clamp(0.0, 1.0);
    final e2Max = (eTgtMax / eSrcMax).clamp(0.0, 1.0);
    final ks = 1.5 * e2Max - 0.5;
    double e2;
    if (ks >= 1 || e1 < ks) {
      e2 = e1;
    } else {
      final t = (e1 - ks) / (1 - ks);
      final t2 = t * t;
      final t3 = t2 * t;
      e2 =
          (2 * t3 - 3 * t2 + 1) * ks +
          (t3 - 2 * t2 + t) * (1 - ks) +
          (-2 * t3 + 3 * t2) * e2Max;
    }
    final b = eSrcMax == 0 ? 0.0 : (eTgtMin / eSrcMax).clamp(0.0, 1.0);
    final e3 = e2 + b * (1 - e2) * (1 - e2);
    return pq.toNits((e3 * eSrcMax).clamp(0.0, 1.0));
  }

  double apply(
    ToneMapOperator operator,
    double nits, {
    required double sourcePeakNits,
    required double targetPeakNits,
    double targetMinNits = 0.0,
  }) {
    final mapped = switch (operator) {
      ToneMapOperator.reinhard => reinhard(
        nits,
        sourcePeakNits: sourcePeakNits,
        targetPeakNits: targetPeakNits,
      ),
      ToneMapOperator.hable => hable(
        nits,
        sourcePeakNits: sourcePeakNits,
        targetPeakNits: targetPeakNits,
      ),
      ToneMapOperator.bt2390Eetf => bt2390Eetf(
        nits,
        sourcePeakNits: sourcePeakNits,
        targetPeakNits: targetPeakNits,
        targetMinNits: targetMinNits,
      ),
    };
    if (!mapped.isFinite) return 0;
    return mapped < 0 ? 0.0 : mapped;
  }
}

final class ToneMapSample {
  const ToneMapSample({required this.inputNits, required this.outputNits});
  final double inputNits;
  final double outputNits;
}
