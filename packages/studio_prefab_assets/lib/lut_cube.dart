import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';

import 'prefab_codes.dart';

/// A parsed IRIDAS/Adobe `.cube` 3D LUT. Sampling is deterministic
/// trilinear interpolation in the declared domain. This is a packable
/// starter-asset parser, not an I-059 / V-006 color runtime claim.
final class CubeLut {
  CubeLut({
    required this.title,
    required this.size,
    required this.domainMin,
    required this.domainMax,
    required Float64List table,
  }) : table = table {
    final expected = size * size * size * 3;
    if (size < 2 || size > 65 || table.length != expected) {
      throw const StudioException(prefabLutInvalid, 'size');
    }
    if (domainMin.length != 3 || domainMax.length != 3) {
      throw const StudioException(prefabLutInvalid, 'domain');
    }
    for (var i = 0; i < 3; i++) {
      if (!(domainMin[i] < domainMax[i])) {
        throw const StudioException(prefabLutInvalid, 'domain');
      }
    }
  }

  final String title;
  final int size;
  final List<double> domainMin, domainMax;

  /// RGB triplets in IRIDAS order: R varies fastest, then G, then B.
  final Float64List table;

  /// Parse a `.cube` document from UTF-8 bytes. Comments and blank
  /// lines are ignored. 1D LUTs and incomplete tables are refused.
  factory CubeLut.parse(Uint8List bytes) =>
      CubeLut.parseText(String.fromCharCodes(bytes));

  factory CubeLut.parseText(String text) {
    var title = '';
    var size = 0;
    var domainMin = <double>[0, 0, 0];
    var domainMax = <double>[1, 1, 1];
    final values = <double>[];
    var saw1d = false;
    for (final raw in text.split('\n')) {
      final line = raw.trim();
      if (line.isEmpty || line.startsWith('#')) continue;
      final upper = line.toUpperCase();
      if (upper.startsWith('TITLE')) {
        final match = RegExp(r'TITLE\s+"(.*)"', caseSensitive: false).firstMatch(
          line,
        );
        title = match?.group(1) ?? line.substring(5).trim();
        continue;
      }
      if (upper.startsWith('LUT_1D_SIZE')) {
        saw1d = true;
        continue;
      }
      if (upper.startsWith('LUT_3D_SIZE')) {
        size = int.tryParse(line.split(RegExp(r'\s+')).last) ?? 0;
        continue;
      }
      if (upper.startsWith('DOMAIN_MIN')) {
        domainMin = _triple(line);
        continue;
      }
      if (upper.startsWith('DOMAIN_MAX')) {
        domainMax = _triple(line);
        continue;
      }
      if (RegExp(r'^[A-Za-z]').hasMatch(line)) {
        // Ignore other headers such as LUT_3D_INPUT_RANGE.
        continue;
      }
      values.addAll(_triple(line));
    }
    if (saw1d && size == 0) {
      throw const StudioException(prefabLutInvalid, 'LUT_1D_SIZE');
    }
    if (size < 2) {
      throw const StudioException(prefabLutInvalid, 'LUT_3D_SIZE');
    }
    final expected = size * size * size * 3;
    if (values.length != expected) {
      throw StudioException(prefabLutInvalid, 'table:${values.length}');
    }
    for (final value in values) {
      if (!value.isFinite) {
        throw const StudioException(prefabLutInvalid, 'nan');
      }
    }
    return CubeLut(
      title: title,
      size: size,
      domainMin: domainMin,
      domainMax: domainMax,
      table: Float64List.fromList(values),
    );
  }

  /// Trilinear sample. [r], [g], [b] are in the working domain
  /// (typically 0..1). Out-of-domain inputs are clamped.
  List<double> sample(double r, double g, double b) {
    if (!r.isFinite || !g.isFinite || !b.isFinite) {
      throw const StudioException(prefabLutInvalid, 'sample');
    }
    final u = _norm(r, 0);
    final v = _norm(g, 1);
    final w = _norm(b, 2);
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
    return [
      for (var i = 0; i < 3; i++)
        _lerp(
          _lerp(_lerp(c000[i], c100[i], rf), _lerp(c010[i], c110[i], rf), gf),
          _lerp(_lerp(c001[i], c101[i], rf), _lerp(c011[i], c111[i], rf), gf),
          bf,
        ),
    ];
  }

  /// Apply the LUT to an RGB triple in 0..1.
  List<double> transform(double r, double g, double b) => sample(r, g, b);

  List<double> _at(int r, int g, int b) {
    final index = ((b * size + g) * size + r) * 3;
    return [table[index], table[index + 1], table[index + 2]];
  }

  double _norm(double channel, int axis) {
    final min = domainMin[axis];
    final max = domainMax[axis];
    final t = (channel - min) / (max - min);
    if (t <= 0) return 0;
    if (t >= 1) return 1;
    return t;
  }
}

double _lerp(double a, double b, double t) => a + (b - a) * t;

List<double> _triple(String line) {
  final parts = line
      .split(RegExp(r'\s+'))
      .where((part) => part.isNotEmpty && !RegExp(r'^[A-Za-z_]').hasMatch(part))
      .toList();
  if (parts.length < 3) {
    throw const StudioException(prefabLutInvalid, 'triple');
  }
  final values = [
    for (var i = parts.length - 3; i < parts.length; i++)
      double.tryParse(parts[i]) ?? double.nan,
  ];
  if (values.any((value) => !value.isFinite)) {
    throw const StudioException(prefabLutInvalid, 'triple');
  }
  return values;
}
