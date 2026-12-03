/// In-place radix-2 Cooley–Tukey FFT used by [BeatMarkerDetector].
/// Not part of the public package API. Web-safe: no dart:io.
library;

import 'dart:math' as math;

final class Radix2Fft {
  /// In-place forward FFT. [re] and [im] must share a power-of-two length.
  static void forward(List<double> re, List<double> im) {
    final n = re.length;
    if (n == 0 || n != im.length || (n & (n - 1)) != 0) {
      throw ArgumentError('FFT length must be a shared power of two');
    }
    var j = 0;
    for (var i = 1; i < n; i++) {
      var bit = n >> 1;
      for (; j & bit != 0; bit >>= 1) {
        j ^= bit;
      }
      j ^= bit;
      if (i < j) {
        final tr = re[i];
        re[i] = re[j];
        re[j] = tr;
        final ti = im[i];
        im[i] = im[j];
        im[j] = ti;
      }
    }
    for (var size = 2; size <= n; size <<= 1) {
      final half = size >> 1;
      final step = 2 * math.pi / size;
      for (var i = 0; i < n; i += size) {
        for (var k = 0; k < half; k++) {
          final angle = step * k;
          final wr = math.cos(angle);
          final wi = -math.sin(angle);
          final ur = re[i + k];
          final ui = im[i + k];
          final vr = re[i + k + half];
          final vi = im[i + k + half];
          final tr = wr * vr - wi * vi;
          final ti = wr * vi + wi * vr;
          re[i + k] = ur + tr;
          im[i + k] = ui + ti;
          re[i + k + half] = ur - tr;
          im[i + k + half] = ui - ti;
        }
      }
    }
  }

  static int nextPowerOfTwo(int value) {
    var n = 1;
    while (n < value) {
      n <<= 1;
    }
    return n;
  }
}
