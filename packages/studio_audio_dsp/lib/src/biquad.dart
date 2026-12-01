/// Transposed direct-form II biquad. Coefficients use the ITU
/// convention y[n] = b0 x[n] + b1 x[n-1] + b2 x[n-2] - a1 y[n-1] - a2 y[n-2].
library;

final class Biquad {
  Biquad(this.b0, this.b1, this.b2, this.a1, this.a2);

  final double b0, b1, b2, a1, a2;
  double _z1 = 0;
  double _z2 = 0;

  void reset() {
    _z1 = 0;
    _z2 = 0;
  }

  double process(double x) {
    final y = b0 * x + _z1;
    _z1 = b1 * x - a1 * y + _z2;
    _z2 = b2 * x - a2 * y;
    return y;
  }

  Biquad fresh() => Biquad(b0, b1, b2, a1, a2);
}
