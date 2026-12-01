/// Linear-RGB gamut conversion and out-of-gamut diagnostics.
/// Matrices are derived from CIE xy primaries with a D65 white point.
final class Rgb {
  const Rgb(this.r, this.g, this.b);
  final double r, g, b;

  bool get isFinite => r.isFinite && g.isFinite && b.isFinite;

  bool get inUnitGamut =>
      r >= 0 && g >= 0 && b >= 0 && r <= 1 && g <= 1 && b <= 1;

  int get negativeChannels =>
      (r < 0 ? 1 : 0) + (g < 0 ? 1 : 0) + (b < 0 ? 1 : 0);

  int get overRangeChannels =>
      (r > 1 ? 1 : 0) + (g > 1 ? 1 : 0) + (b > 1 ? 1 : 0);

  Rgb clip() => Rgb(r.clamp(0.0, 1.0), g.clamp(0.0, 1.0), b.clamp(0.0, 1.0));

  /// Rec.709 / sRGB luminance (BT.709 coefficients).
  double get rec709Luminance => 0.2126 * r + 0.7152 * g + 0.0722 * b;
}

final class GamutConverter {
  const GamutConverter();

  /// Rec.2020 → Rec.709, linear light, D65.
  static const rec2020ToRec709 = [
    [1.660491002108055, -0.587641138788549, -0.072849863319507],
    [-0.124550474521590, 1.132899897125854, -0.008349422604266],
    [-0.018150763072876, -0.100578898077974, 1.118729661150850],
  ];

  Rgb convert(Rgb rgb, List<List<double>> matrix) {
    final r =
        matrix[0][0] * rgb.r + matrix[0][1] * rgb.g + matrix[0][2] * rgb.b;
    final g =
        matrix[1][0] * rgb.r + matrix[1][1] * rgb.g + matrix[1][2] * rgb.b;
    final b =
        matrix[2][0] * rgb.r + matrix[2][1] * rgb.g + matrix[2][2] * rgb.b;
    return Rgb(r, g, b);
  }

  Rgb rec2020To709(Rgb rgb) => convert(rgb, rec2020ToRec709);

  GamutDiagnostic diagnose(Rgb converted) => GamutDiagnostic(
    converted: converted,
    outOfGamut: !converted.inUnitGamut,
    clippedChannels:
        converted.negativeChannels + converted.overRangeChannels,
    clipped: converted.clip(),
  );
}

final class GamutDiagnostic {
  const GamutDiagnostic({
    required this.converted,
    required this.outOfGamut,
    required this.clippedChannels,
    required this.clipped,
  });

  final Rgb converted;
  final bool outOfGamut;
  final int clippedChannels;
  final Rgb clipped;
}
