import 'dart:math' as math;
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';

import 'codes.dart';
import 'color_math.dart';
import 'matrix.dart';

/// A control point on a 1D curve. [x] is the input, [y] the output.
final class CurveControlPoint {
  const CurveControlPoint(this.x, this.y);

  final double x;
  final double y;
}

/// Monotone cubic Hermite spline using the Fritsch–Carlson tangent
/// limiter. With monotone control points the interpolant is strictly
/// monotone on each segment and does not overshoot. Inputs outside
/// the first/last abscissa clamp to the endpoint ordinates.
final class MonotoneCubicSpline {
  MonotoneCubicSpline(List<CurveControlPoint> points)
    : this._build(_prepare(points));

  MonotoneCubicSpline._build(_SplineTables tables)
    : _xs = tables.xs,
      _ys = tables.ys,
      _tangents = tables.tangents;

  /// Identity map on `[0, 1]`, clamped at the endpoints.
  factory MonotoneCubicSpline.identity() => MonotoneCubicSpline(const [
    CurveControlPoint(0, 0),
    CurveControlPoint(1, 1),
  ]);

  final List<double> _xs;
  final List<double> _ys;
  final List<double> _tangents;

  int get length => _xs.length;

  /// True when the spline is the unit-interval identity.
  bool get isUnitIdentity =>
      _xs.length == 2 &&
      _xs[0] == 0 &&
      _ys[0] == 0 &&
      _xs[1] == 1 &&
      _ys[1] == 1;

  double evaluate(double x) {
    final value = sanitizeFinite(x, fallback: _xs.first);
    if (value <= _xs.first) return _ys.first;
    if (value >= _xs.last) return _ys.last;
    var i = _segmentIndex(value);
    final x0 = _xs[i];
    final x1 = _xs[i + 1];
    final y0 = _ys[i];
    final y1 = _ys[i + 1];
    final h = x1 - x0;
    if (h <= 0) return y0;
    final t = (value - x0) / h;
    final t2 = t * t;
    final t3 = t2 * t;
    final h00 = 2 * t3 - 3 * t2 + 1;
    final h10 = t3 - 2 * t2 + t;
    final h01 = -2 * t3 + 3 * t2;
    final h11 = t3 - t2;
    final y =
        h00 * y0 +
        h10 * h * _tangents[i] +
        h01 * y1 +
        h11 * h * _tangents[i + 1];
    return y.isFinite ? y : y0;
  }

  int _segmentIndex(double x) {
    var lo = 0;
    var hi = _xs.length - 2;
    while (lo <= hi) {
      final mid = (lo + hi) >> 1;
      if (x < _xs[mid]) {
        hi = mid - 1;
      } else if (x >= _xs[mid + 1]) {
        lo = mid + 1;
      } else {
        return mid;
      }
    }
    return (_xs.length - 2).clamp(0, _xs.length - 2);
  }

  static _SplineTables _prepare(List<CurveControlPoint> points) {
    if (points.length < 2) {
      throw const StudioException(colorGradeInvalid, 'curve.points');
    }
    final sorted = [...points]..sort((a, b) => a.x.compareTo(b.x));
    for (var i = 0; i < sorted.length; i++) {
      if (!sorted[i].x.isFinite || !sorted[i].y.isFinite) {
        throw const StudioException(colorGradeInvalid, 'curve.nan');
      }
      if (i > 0 && sorted[i].x <= sorted[i - 1].x) {
        throw const StudioException(colorGradeInvalid, 'curve.x');
      }
    }
    final n = sorted.length;
    final xs = [for (final p in sorted) p.x];
    final ys = [for (final p in sorted) p.y];
    final delta = List<double>.filled(n - 1, 0);
    for (var i = 0; i < n - 1; i++) {
      delta[i] = (ys[i + 1] - ys[i]) / (xs[i + 1] - xs[i]);
    }
    final m = List<double>.filled(n, 0);
    m[0] = delta[0];
    m[n - 1] = delta[n - 2];
    for (var i = 1; i < n - 1; i++) {
      m[i] = (delta[i - 1] + delta[i]) / 2;
    }
    for (var i = 0; i < n - 1; i++) {
      if (delta[i] == 0) {
        m[i] = 0;
        m[i + 1] = 0;
        continue;
      }
      final alpha = m[i] / delta[i];
      final beta = m[i + 1] / delta[i];
      final tauSq = alpha * alpha + beta * beta;
      if (tauSq > 9) {
        final tau = 3 / math.sqrt(tauSq);
        m[i] = tau * alpha * delta[i];
        m[i + 1] = tau * beta * delta[i];
      }
    }
    return _SplineTables(xs: xs, ys: ys, tangents: m);
  }
}

final class _SplineTables {
  const _SplineTables({
    required this.xs,
    required this.ys,
    required this.tangents,
  });

  final List<double> xs;
  final List<double> ys;
  final List<double> tangents;
}

/// RGB independent curves plus a master luma curve, all evaluated
/// with [MonotoneCubicSpline]. The luma curve is applied first and
/// scales RGB to preserve chromaticity; per-channel curves follow.
/// Default curves are the unit identity. Web-safe: no dart:io.
final class RgbLumaCurvesNode {
  RgbLumaCurvesNode({
    MonotoneCubicSpline? luma,
    MonotoneCubicSpline? red,
    MonotoneCubicSpline? green,
    MonotoneCubicSpline? blue,
  }) : luma = luma ?? MonotoneCubicSpline.identity(),
       red = red ?? MonotoneCubicSpline.identity(),
       green = green ?? MonotoneCubicSpline.identity(),
       blue = blue ?? MonotoneCubicSpline.identity();

  factory RgbLumaCurvesNode.identity() => RgbLumaCurvesNode();

  final MonotoneCubicSpline luma;
  final MonotoneCubicSpline red;
  final MonotoneCubicSpline green;
  final MonotoneCubicSpline blue;

  Rgb evaluate(Rgb input) {
    var r = sanitizeFinite(input.r);
    var g = sanitizeFinite(input.g);
    var b = sanitizeFinite(input.b);
    final y = rec709Luma(r, g, b);
    final y2 = luma.evaluate(y);
    if (y.abs() > 1e-15) {
      final scale = y2 / y;
      r *= scale;
      g *= scale;
      b *= scale;
    } else {
      r = y2;
      g = y2;
      b = y2;
    }
    return Rgb(
      sanitizeFinite(red.evaluate(r)),
      sanitizeFinite(green.evaluate(g)),
      sanitizeFinite(blue.evaluate(b)),
    );
  }

  void applyRgba8(Uint8List rgba, {required int width, required int height}) {
    if (width <= 0 || height <= 0 || rgba.length != width * height * 4) {
      throw const StudioException(videoScopeBufferInvalid, 'rgba');
    }
    final pixels = width * height;
    for (var i = 0; i < pixels; i++) {
      final offset = i * 4;
      final out = evaluate(
        Rgb(
          rgba[offset] / 255.0,
          rgba[offset + 1] / 255.0,
          rgba[offset + 2] / 255.0,
        ),
      );
      rgba[offset] = toByte(out.r);
      rgba[offset + 1] = toByte(out.g);
      rgba[offset + 2] = toByte(out.b);
    }
  }
}
