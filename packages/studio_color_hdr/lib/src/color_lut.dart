import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';

import 'codes.dart';
import 'color_math.dart';
import 'matrix.dart';

/// A web-safe RGB look-up table. 3D tables use IRIDAS / `.cube` order
/// (R varies fastest, then G, then B), matching `CubeLut` in
/// `studio_prefab_assets` without taking a Flutter dependency.
abstract interface class ColorLut {
  Rgb transform(Rgb input);
}

/// Pass-through LUT used when a pipeline stage is skipped.
final class IdentityLut implements ColorLut {
  const IdentityLut();

  @override
  Rgb transform(Rgb input) => input;
}

/// 1D RGB LUT with independent channel curves and linear
/// interpolation. [table] is `size * 3` values in R, G, B order.
final class ColorLut1d implements ColorLut {
  ColorLut1d({
    required this.size,
    required Float64List table,
    this.domainMin = 0,
    this.domainMax = 1,
  }) : table = table {
    if (size < 2 || size > 1024 || table.length != size * 3) {
      throw const StudioException(lutTableInvalid, 'size');
    }
    if (!(domainMin < domainMax) ||
        !domainMin.isFinite ||
        !domainMax.isFinite) {
      throw const StudioException(lutTableInvalid, 'domain');
    }
    for (final value in table) {
      if (!value.isFinite) {
        throw const StudioException(lutTableInvalid, 'nan');
      }
    }
  }

  factory ColorLut1d.identity({int size = 2}) {
    return ColorLut1d.fromMapper((r, g, b) => Rgb(r, g, b), size: size);
  }

  /// Linear per-channel gain, exact at any [size] ≥ 2.
  factory ColorLut1d.channelGain({
    double r = 1,
    double g = 1,
    double b = 1,
    int size = 2,
  }) {
    return ColorLut1d.fromMapper(
      (ir, ig, ib) => Rgb(ir * r, ig * g, ib * b),
      size: size,
    );
  }

  factory ColorLut1d.fromMapper(
    Rgb Function(double r, double g, double b) map, {
    int size = 2,
    double domainMin = 0,
    double domainMax = 1,
  }) {
    if (size < 2) {
      throw const StudioException(lutTableInvalid, 'size');
    }
    final table = Float64List(size * 3);
    final span = domainMax - domainMin;
    for (var i = 0; i < size; i++) {
      final t = domainMin + span * (i / (size - 1));
      final rgb = map(t, t, t);
      table[i * 3] = rgb.r;
      table[i * 3 + 1] = rgb.g;
      table[i * 3 + 2] = rgb.b;
    }
    return ColorLut1d(
      size: size,
      table: table,
      domainMin: domainMin,
      domainMax: domainMax,
    );
  }

  final int size;
  final double domainMin;
  final double domainMax;
  final Float64List table;

  @override
  Rgb transform(Rgb input) {
    return Rgb(
      _sampleChannel(sanitizeFinite(input.r), 0),
      _sampleChannel(sanitizeFinite(input.g), 1),
      _sampleChannel(sanitizeFinite(input.b), 2),
    );
  }

  double _sampleChannel(double channel, int axis) {
    final t = ((channel - domainMin) / (domainMax - domainMin)).clamp(0.0, 1.0);
    final n = size - 1;
    final scaled = t * n;
    final i0 = scaled.floor().clamp(0, n);
    final i1 = (i0 + 1).clamp(0, n);
    final f = scaled - i0;
    final a = table[i0 * 3 + axis];
    final b = table[i1 * 3 + axis];
    return a + (b - a) * f;
  }
}

/// 3D RGB LUT with deterministic trilinear interpolation.
final class ColorLut3d implements ColorLut {
  ColorLut3d({
    required this.size,
    required Float64List table,
    List<double>? domainMin,
    List<double>? domainMax,
  }) : table = table,
       domainMin = List<double>.unmodifiable(
         domainMin ?? const [0.0, 0.0, 0.0],
       ),
       domainMax = List<double>.unmodifiable(
         domainMax ?? const [1.0, 1.0, 1.0],
       ) {
    final expected = size * size * size * 3;
    if (size < 2 || size > 65 || table.length != expected) {
      throw const StudioException(lutTableInvalid, 'size');
    }
    if (this.domainMin.length != 3 || this.domainMax.length != 3) {
      throw const StudioException(lutTableInvalid, 'domain');
    }
    for (var i = 0; i < 3; i++) {
      if (!(this.domainMin[i] < this.domainMax[i]) ||
          !this.domainMin[i].isFinite ||
          !this.domainMax[i].isFinite) {
        throw const StudioException(lutTableInvalid, 'domain');
      }
    }
    for (final value in table) {
      if (!value.isFinite) {
        throw const StudioException(lutTableInvalid, 'nan');
      }
    }
  }

  factory ColorLut3d.identity({int size = 2}) {
    return ColorLut3d.fromMapper((r, g, b) => Rgb(r, g, b), size: size);
  }

  /// Linear per-channel gain, exact under trilinear interpolation.
  factory ColorLut3d.channelGain({
    double r = 1,
    double g = 1,
    double b = 1,
    int size = 2,
  }) {
    return ColorLut3d.fromMapper(
      (ir, ig, ib) => Rgb(ir * r, ig * g, ib * b),
      size: size,
    );
  }

  /// Fill lattice corners by evaluating [map] at domain coordinates.
  factory ColorLut3d.fromMapper(
    Rgb Function(double r, double g, double b) map, {
    int size = 2,
    List<double>? domainMin,
    List<double>? domainMax,
  }) {
    if (size < 2 || size > 65) {
      throw const StudioException(lutTableInvalid, 'size');
    }
    final min = domainMin ?? const [0.0, 0.0, 0.0];
    final max = domainMax ?? const [1.0, 1.0, 1.0];
    final table = Float64List(size * size * size * 3);
    for (var bi = 0; bi < size; bi++) {
      final b = min[2] + (max[2] - min[2]) * (bi / (size - 1));
      for (var gi = 0; gi < size; gi++) {
        final g = min[1] + (max[1] - min[1]) * (gi / (size - 1));
        for (var ri = 0; ri < size; ri++) {
          final r = min[0] + (max[0] - min[0]) * (ri / (size - 1));
          final rgb = map(r, g, b);
          final index = ((bi * size + gi) * size + ri) * 3;
          table[index] = rgb.r;
          table[index + 1] = rgb.g;
          table[index + 2] = rgb.b;
        }
      }
    }
    return ColorLut3d(size: size, table: table, domainMin: min, domainMax: max);
  }

  final int size;
  final List<double> domainMin;
  final List<double> domainMax;

  /// RGB triplets in IRIDAS order: R varies fastest, then G, then B.
  final Float64List table;

  @override
  Rgb transform(Rgb input) {
    final u = _norm(sanitizeFinite(input.r), 0);
    final v = _norm(sanitizeFinite(input.g), 1);
    final w = _norm(sanitizeFinite(input.b), 2);
    final n = size - 1;
    final r0 = (u * n).floor().clamp(0, n);
    final g0 = (v * n).floor().clamp(0, n);
    final b0 = (w * n).floor().clamp(0, n);
    final r1 = (r0 + 1).clamp(0, n);
    final g1 = (g0 + 1).clamp(0, n);
    final b1 = (b0 + 1).clamp(0, n);
    final rf = (u * n) - r0;
    final gf = (v * n) - g0;
    final bf = (w * n) - b0;
    final c000 = _at(r0, g0, b0);
    final c100 = _at(r1, g0, b0);
    final c010 = _at(r0, g1, b0);
    final c110 = _at(r1, g1, b0);
    final c001 = _at(r0, g0, b1);
    final c101 = _at(r1, g0, b1);
    final c011 = _at(r0, g1, b1);
    final c111 = _at(r1, g1, b1);
    return Rgb(
      _trilerp(
        c000[0],
        c100[0],
        c010[0],
        c110[0],
        c001[0],
        c101[0],
        c011[0],
        c111[0],
        rf,
        gf,
        bf,
      ),
      _trilerp(
        c000[1],
        c100[1],
        c010[1],
        c110[1],
        c001[1],
        c101[1],
        c011[1],
        c111[1],
        rf,
        gf,
        bf,
      ),
      _trilerp(
        c000[2],
        c100[2],
        c010[2],
        c110[2],
        c001[2],
        c101[2],
        c011[2],
        c111[2],
        rf,
        gf,
        bf,
      ),
    );
  }

  List<double> _at(int r, int g, int b) {
    final index = ((b * size + g) * size + r) * 3;
    return [table[index], table[index + 1], table[index + 2]];
  }

  double _norm(double channel, int axis) {
    final t = (channel - domainMin[axis]) / (domainMax[axis] - domainMin[axis]);
    if (t <= 0) return 0;
    if (t >= 1) return 1;
    return t;
  }
}

double _trilerp(
  double c000,
  double c100,
  double c010,
  double c110,
  double c001,
  double c101,
  double c011,
  double c111,
  double rf,
  double gf,
  double bf,
) {
  final c00 = c000 + (c100 - c000) * rf;
  final c10 = c010 + (c110 - c010) * rf;
  final c01 = c001 + (c101 - c001) * rf;
  final c11 = c011 + (c111 - c011) * rf;
  final c0 = c00 + (c10 - c00) * gf;
  final c1 = c01 + (c11 - c01) * gf;
  return c0 + (c1 - c0) * bf;
}
