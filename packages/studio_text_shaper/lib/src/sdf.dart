import 'dart:math' as math;
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';

import 'font_loader.dart';

/// Official GLES fragment-shader contract for SDF / MSDF glyphs.
/// Distance fields exist so glyphs stay sharp at arbitrary sizes.
/// Stroke, blur, and shadow are derived from the same distance.
/// This is not a color-font renderer and invents no product-line names.
const String kGlyphSdfFragmentSource = '''
precision mediump float;
varying vec2 vUv;
uniform sampler2D uSdf;
uniform int uChannels;
uniform vec4 uFill;
uniform vec4 uStroke;
uniform float uStrokePx;
uniform float uBlurPx;
uniform vec2 uShadowOffset;
uniform float uShadowBlurPx;
uniform vec4 uShadow;
uniform float uSpread;
uniform vec2 uOutputSize;
''';

const List<String> kGlyphSdfShaderUniforms = [
  'uSdf',
  'uChannels',
  'uFill',
  'uStroke',
  'uStrokePx',
  'uBlurPx',
  'uShadowOffset',
  'uShadowBlurPx',
  'uShadow',
  'uSpread',
  'uOutputSize',
];

final class SignedDistanceField {
  const SignedDistanceField({
    required this.values,
    required this.width,
    required this.height,
    required this.channels,
    required this.spread,
    required this.originX,
    required this.originY,
  });

  final Uint8List values;
  final int width, height, channels;
  final double spread, originX, originY;
}

/// CPU signed-distance / multi-channel signed-distance field from a
/// FreeType-equivalent outline (the C.4 flattened contours). HarfBuzz
/// is not involved in flattening or rasterization.
final class SdfGenerator {
  const SdfGenerator({this.flatness = 0.4});

  final double flatness;

  SignedDistanceField generate({
    required LoadedFont font,
    required int glyphId,
    required double pixelSize,
    double spread = 8,
    bool msdf = false,
  }) {
    if (pixelSize <= 0 || !pixelSize.isFinite) {
      throw const StudioException('TEXT_STYLE_INVALID', 'pixelSize');
    }
    if (spread <= 0 || !spread.isFinite) {
      throw const StudioException('TEXT_STYLE_INVALID', 'spread');
    }
    final outline = font.outline(glyphId);
    if (outline == null || outline.contours.isEmpty) {
      final channels = msdf ? 3 : 1;
      return SignedDistanceField(
        values: Uint8List.fromList(List.filled(channels, 0)),
        width: 1,
        height: 1,
        channels: channels,
        spread: spread,
        originX: 0,
        originY: 0,
      );
    }
    final scale = pixelSize / font.unitsPerEm;
    final lines = flattenOutline(outline, flatness: flatness / scale);
    final scaled = <List<math.Point<double>>>[];
    var minX = double.infinity, minY = double.infinity;
    var maxX = -double.infinity, maxY = -double.infinity;
    for (final line in lines) {
      final pts = [for (final p in line) math.Point(p.x * scale, p.y * scale)];
      if (pts.length < 2) continue;
      scaled.add(pts);
      for (final p in pts) {
        minX = math.min(minX, p.x);
        minY = math.min(minY, p.y);
        maxX = math.max(maxX, p.x);
        maxY = math.max(maxY, p.y);
      }
    }
    if (minX.isInfinite) {
      final channels = msdf ? 3 : 1;
      return SignedDistanceField(
        values: Uint8List.fromList(List.filled(channels, 0)),
        width: 1,
        height: 1,
        channels: channels,
        spread: spread,
        originX: 0,
        originY: 0,
      );
    }
    final pad = spread + 2;
    final originX = minX - pad;
    final originY = minY - pad;
    final width = math.max(1, (maxX - originX + pad).ceil());
    final height = math.max(1, (maxY - originY + pad).ceil());
    final channels = msdf ? 3 : 1;
    final values = Uint8List(width * height * channels);
    final edges = <_Edge>[];
    for (final line in scaled) {
      for (var i = 0; i < line.length - 1; i++) {
        edges.add(_Edge(line[i], line[i + 1], 0));
      }
    }
    if (msdf) _colorEdges(edges);
    for (var row = 0; row < height; row++) {
      final y = originY + row + 0.5;
      for (var col = 0; col < width; col++) {
        final x = originX + col + 0.5;
        final sample = math.Point(x, y);
        if (!msdf) {
          final dist = _signedDistance(sample, scaled);
          values[(row * width + col)] = _encode(dist, spread);
        } else {
          final dists = [1e9, 1e9, 1e9];
          for (final edge in edges) {
            final d = _signedEdgeDistance(sample, edge.a, edge.b, scaled);
            if (d.abs() < dists[edge.channel].abs()) {
              dists[edge.channel] = d;
            }
          }
          final o = (row * width + col) * 3;
          values[o] = _encode(dists[0], spread);
          values[o + 1] = _encode(dists[1], spread);
          values[o + 2] = _encode(dists[2], spread);
        }
      }
    }
    // Flip to top-down.
    final flipped = Uint8List(values.length);
    for (var row = 0; row < height; row++) {
      final src = (height - 1 - row) * width * channels;
      flipped.setRange(
        row * width * channels,
        row * width * channels + width * channels,
        values,
        src,
      );
    }
    return SignedDistanceField(
      values: flipped,
      width: width,
      height: height,
      channels: channels,
      spread: spread,
      originX: originX,
      originY: originY,
    );
  }
}

final class _Edge {
  _Edge(this.a, this.b, this.channel);
  final math.Point<double> a, b;
  int channel;
}

void _colorEdges(List<_Edge> edges) {
  for (var i = 0; i < edges.length; i++) {
    edges[i].channel = i % 3;
  }
  if (edges.length >= 3 && edges.first.channel == edges.last.channel) {
    edges.last.channel = (edges.last.channel + 1) % 3;
    if (edges.length >= 2 &&
        edges.last.channel == edges[edges.length - 2].channel) {
      edges.last.channel = (edges.last.channel + 1) % 3;
    }
  }
}

int _encode(double dist, double spread) {
  // Positive outside, 128 is the edge.
  final n = 0.5 + dist / (2 * spread);
  final v = (n * 255).round();
  if (v < 0) return 0;
  if (v > 255) return 255;
  return v;
}

double _signedDistance(
  math.Point<double> p,
  List<List<math.Point<double>>> contours,
) {
  var min = 1e12;
  for (final line in contours) {
    for (var i = 0; i < line.length - 1; i++) {
      final d = _distanceToSegment(p, line[i], line[i + 1]);
      if (d < min) min = d;
    }
  }
  final inside = _windingInside(p, contours);
  return inside ? -min : min;
}

double _signedEdgeDistance(
  math.Point<double> p,
  math.Point<double> a,
  math.Point<double> b,
  List<List<math.Point<double>>> contours,
) {
  final d = _distanceToSegment(p, a, b);
  final inside = _windingInside(p, contours);
  return inside ? -d : d;
}

double _distanceToSegment(
  math.Point<double> p,
  math.Point<double> a,
  math.Point<double> b,
) {
  final abx = b.x - a.x, aby = b.y - a.y;
  final apx = p.x - a.x, apy = p.y - a.y;
  final denom = abx * abx + aby * aby;
  var t = denom == 0 ? 0.0 : (apx * abx + apy * aby) / denom;
  if (t < 0) t = 0;
  if (t > 1) t = 1;
  final qx = a.x + t * abx, qy = a.y + t * aby;
  final dx = p.x - qx, dy = p.y - qy;
  return math.sqrt(dx * dx + dy * dy);
}

bool _windingInside(
  math.Point<double> p,
  List<List<math.Point<double>>> contours,
) {
  var winding = 0;
  for (final line in contours) {
    for (var i = 0; i < line.length - 1; i++) {
      final a = line[i], b = line[i + 1];
      if ((a.y <= p.y && b.y > p.y) || (b.y <= p.y && a.y > p.y)) {
        final t = (p.y - a.y) / (b.y - a.y);
        final x = a.x + t * (b.x - a.x);
        if (x > p.x) winding += b.y > a.y ? 1 : -1;
      }
    }
  }
  return winding != 0;
}

final class SdfComposeParams {
  const SdfComposeParams({
    required this.outWidth,
    required this.outHeight,
    required this.fillRgba,
    this.strokeRgba = const [0, 0, 0, 0],
    this.strokePx = 0,
    this.blurPx = 0,
    this.shadowOffsetX = 0,
    this.shadowOffsetY = 0,
    this.shadowBlurPx = 0,
    this.shadowRgba = const [0, 0, 0, 0],
  });

  final int outWidth, outHeight;
  final List<double> fillRgba, strokeRgba, shadowRgba;
  final double strokePx, blurPx, shadowOffsetX, shadowOffsetY, shadowBlurPx;
}

/// CPU reference compositor that mirrors the official shader contract.
final class SdfCompositor {
  const SdfCompositor();

  Uint8List compose(SignedDistanceField field, SdfComposeParams params) {
    final out = Uint8List(params.outWidth * params.outHeight * 4);
    for (var y = 0; y < params.outHeight; y++) {
      for (var x = 0; x < params.outWidth; x++) {
        final u = (x + 0.5) / params.outWidth;
        final v = (y + 0.5) / params.outHeight;
        final dist = _sample(field, u, v);
        final fillCov = _coverage(dist, 0, params.blurPx);
        var strokeCov = 0.0;
        if (params.strokePx > 0) {
          final outer = _coverage(dist, params.strokePx, params.blurPx);
          strokeCov = math.max(outer - fillCov, 0);
        }
        var shadowCov = 0.0;
        if (params.shadowRgba[3] > 0 &&
            (params.shadowOffsetX != 0 ||
                params.shadowOffsetY != 0 ||
                params.shadowBlurPx > 0)) {
          final su = u - params.shadowOffsetX / params.outWidth;
          final sv = v - params.shadowOffsetY / params.outHeight;
          if (su >= 0 && su <= 1 && sv >= 0 && sv <= 1) {
            final sd = _sample(field, su, sv);
            shadowCov = _coverage(
              sd,
              params.strokePx,
              math.max(params.shadowBlurPx, params.blurPx),
            );
          }
        }
        var a = params.shadowRgba[3] * shadowCov;
        var r = params.shadowRgba[0];
        var g = params.shadowRgba[1];
        var b = params.shadowRgba[2];
        final sa = strokeCov * params.strokeRgba[3];
        r = r * (1 - sa) + params.strokeRgba[0] * sa;
        g = g * (1 - sa) + params.strokeRgba[1] * sa;
        b = b * (1 - sa) + params.strokeRgba[2] * sa;
        a = a + sa * (1 - a);
        final fa = fillCov * params.fillRgba[3];
        r = r * (1 - fa) + params.fillRgba[0] * fa;
        g = g * (1 - fa) + params.fillRgba[1] * fa;
        b = b * (1 - fa) + params.fillRgba[2] * fa;
        a = a + fa * (1 - a);
        final o = (y * params.outWidth + x) * 4;
        out[o] = _ch(r);
        out[o + 1] = _ch(g);
        out[o + 2] = _ch(b);
        out[o + 3] = _ch(a);
      }
    }
    return out;
  }
}

double _sample(SignedDistanceField field, double u, double v) {
  final x = u * (field.width - 1);
  final y = v * (field.height - 1);
  final x0 = x.floor().clamp(0, field.width - 1);
  final y0 = y.floor().clamp(0, field.height - 1);
  final x1 = math.min(x0 + 1, field.width - 1);
  final y1 = math.min(y0 + 1, field.height - 1);
  final tx = x - x0, ty = y - y0;
  double at(int cx, int cy) {
    if (field.channels >= 3) {
      final o = (cy * field.width + cx) * field.channels;
      return _median(
            field.values[o] / 255.0,
            field.values[o + 1] / 255.0,
            field.values[o + 2] / 255.0,
          ) *
          1.0;
    }
    return field.values[cy * field.width + cx] / 255.0;
  }

  final n =
      at(x0, y0) * (1 - tx) * (1 - ty) +
      at(x1, y0) * tx * (1 - ty) +
      at(x0, y1) * (1 - tx) * ty +
      at(x1, y1) * tx * ty;
  return (n - 0.5) * 2.0 * field.spread;
}

double _median(double a, double b, double c) {
  return math.max(math.min(a, b), math.min(math.max(a, b), c));
}

double _coverage(double dist, double width, double blur) {
  final w = math.max(blur, 0.75);
  // Positive dist is outside. Coverage is 1 when dist < width
  // (0 = fill, strokePx = expanded outline).
  final lo = width - w;
  final hi = width + w;
  if (dist <= lo) return 1;
  if (dist >= hi) return 0;
  final t = (dist - lo) / (hi - lo);
  return 1 - (t * t * (3 - 2 * t));
}

int _ch(double v) {
  final n = (v * 255).round();
  if (n < 0) return 0;
  if (n > 255) return 255;
  return n;
}

/// Edge contrast: mean absolute alpha difference of neighboring pixels.
/// Higher means a sharper silhouette.
double edgeContrast(Uint8List rgba, int width, int height) {
  if (width < 2 || height < 2) return 0;
  var sum = 0.0;
  var n = 0;
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width - 1; x++) {
      final a = rgba[(y * width + x) * 4 + 3];
      final b = rgba[(y * width + x + 1) * 4 + 3];
      sum += (a - b).abs();
      n++;
    }
  }
  return n == 0 ? 0 : sum / n;
}

int opaqueCount(Uint8List rgba, {int threshold = 32}) {
  var n = 0;
  for (var i = 3; i < rgba.length; i += 4) {
    if (rgba[i] >= threshold) n++;
  }
  return n;
}

int midAlphaCount(Uint8List rgba, {int lo = 40, int hi = 220}) {
  var n = 0;
  for (var i = 3; i < rgba.length; i += 4) {
    final a = rgba[i];
    if (a >= lo && a <= hi) n++;
  }
  return n;
}
