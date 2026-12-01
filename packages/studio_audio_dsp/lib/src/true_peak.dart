/// 4× oversampled true-peak estimator (ITU-R BS.1770-4 Annex 2 style).
/// A 48-tap Hamming-windowed sinc is applied as four polyphase filters
/// with per-phase unity DC gain so sample-accurate tones keep their peak.
library;

import 'dart:math' as math;

final class TruePeakEstimator {
  TruePeakEstimator() : phases = _design();

  static const oversample = 4;
  static const tapsPerPhase = 12;

  final List<List<double>> phases;

  static List<List<double>> _design() {
    const nTaps = oversample * tapsPerPhase;
    const center = (nTaps - 1) / 2.0;
    final h = List<double>.filled(nTaps, 0);
    for (var n = 0; n < nTaps; n++) {
      final t = (n - center) / oversample;
      final sinc = t.abs() < 1e-18
          ? 1.0
          : math.sin(math.pi * t) / (math.pi * t);
      final window = 0.54 - 0.46 * math.cos(2 * math.pi * n / (nTaps - 1));
      h[n] = 0.25 * sinc * window;
    }
    return [
      for (var phase = 0; phase < oversample; phase++)
        _normalize([
          for (var tap = 0; tap < tapsPerPhase; tap++)
            h[phase + oversample * tap],
        ]),
    ];
  }

  static List<double> _normalize(List<double> taps) {
    final sum = taps.fold<double>(0, (a, b) => a + b);
    final scale = sum.abs() < 1e-18 ? 1.0 : 1.0 / sum;
    return [for (final tap in taps) tap * scale];
  }

  /// Maximum absolute 4× interpolated value of a mono plane, linear units.
  double peakLinear(List<double> plane) {
    var maxAbs = 0.0;
    final history = tapsPerPhase;
    for (var n = 0; n < plane.length; n++) {
      final sample = plane[n].abs();
      if (sample > maxAbs) maxAbs = sample;
      for (final phase in phases) {
        var acc = 0.0;
        for (var tap = 0; tap < tapsPerPhase; tap++) {
          final index = n - tap;
          final x = index >= 0 ? plane[index] : 0.0;
          acc += phase[tap] * x;
        }
        final abs = acc.abs();
        if (abs > maxAbs) maxAbs = abs;
      }
    }
    // Flush the FIR tail so an end-of-buffer peak is not missed.
    for (var n = plane.length; n < plane.length + history; n++) {
      for (final phase in phases) {
        var acc = 0.0;
        for (var tap = 0; tap < tapsPerPhase; tap++) {
          final index = n - tap;
          final x = (index >= 0 && index < plane.length) ? plane[index] : 0.0;
          acc += phase[tap] * x;
        }
        final abs = acc.abs();
        if (abs > maxAbs) maxAbs = abs;
      }
    }
    return maxAbs;
  }

  double peakLinearBuffer(List<List<double>> planes) {
    var maxAbs = 0.0;
    for (final plane in planes) {
      final peak = peakLinear(plane);
      if (peak > maxAbs) maxAbs = peak;
    }
    return maxAbs;
  }

  static double toDbTp(double linear) {
    if (linear <= 0) return double.negativeInfinity;
    return 20 * math.log(linear) / math.ln10;
  }
}
