import 'dart:math' as math;
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';

import 'font_loader.dart';
import 'types.dart';

final class GlyphRaster {
  const GlyphRaster({
    required this.coverage,
    required this.width,
    required this.height,
    required this.fillRule,
    required this.composite,
    required this.usedFlattenedCurves,
    this.originX = 0,
    this.originY = 0,
  });

  final Uint8List coverage;
  final int width, height;
  /// Ink origin in glyph-local y-up space (baseline at 0). Needed to place
  /// the top-down [coverage] onto a y-down program canvas.
  final double originX, originY;
  final FillRule fillRule;
  final bool composite, usedFlattenedCurves;
}

/// CPU scanline rasterizer. Supports even-odd and non-zero winding.
/// GPU SDF / MSDF is not implemented: those exist so glyphs stay sharp
/// at arbitrary sizes, and are not a blur/shadow emitter.
final class GlyphRasterizer {
  const GlyphRasterizer({this.flatness = 0.4});

  final double flatness;

  GlyphRaster rasterize({
    required LoadedFont font,
    required int glyphId,
    required double pixelSize,
    required FillRule fillRule,
  }) {
    if (pixelSize <= 0 || !pixelSize.isFinite) {
      throw const StudioException('TEXT_STYLE_INVALID', 'pixelSize');
    }
    final outline = font.outline(glyphId);
    if (outline == null || outline.contours.isEmpty) {
      return GlyphRaster(
        coverage: Uint8List(1),
        width: 1,
        height: 1,
        fillRule: fillRule,
        composite: outline?.composite ?? false,
        usedFlattenedCurves: false,
      );
    }
    final scale = pixelSize / font.unitsPerEm;
    final lines = flattenOutline(outline, flatness: flatness / scale);
    var usedCurves = false;
    for (final contour in outline.contours) {
      if (contour.points.any((p) => !p.onCurve)) usedCurves = true;
    }
    var minX = double.infinity, minY = double.infinity;
    var maxX = -double.infinity, maxY = -double.infinity;
    final scaled = <List<math.Point<double>>>[];
    for (final line in lines) {
      final pts = [
        for (final p in line) math.Point(p.x * scale, p.y * scale),
      ];
      scaled.add(pts);
      for (final p in pts) {
        minX = math.min(minX, p.x);
        minY = math.min(minY, p.y);
        maxX = math.max(maxX, p.x);
        maxY = math.max(maxY, p.y);
      }
    }
    if (minX.isInfinite) {
      return GlyphRaster(
        coverage: Uint8List(1),
        width: 1,
        height: 1,
        fillRule: fillRule,
        composite: outline.composite,
        usedFlattenedCurves: usedCurves,
      );
    }
    const pad = 2;
    final originX = minX - pad;
    final originY = minY - pad;
    final width = math.max(1, (maxX - originX + pad).ceil());
    final height = math.max(1, (maxY - originY + pad).ceil());
    final coverage = Uint8List(width * height);
    for (var row = 0; row < height; row++) {
      // Sample at pixel centers in y-up font space, then store
      // top-down so row 0 is the visual top.
      final y = originY + row + 0.5;
      final xs = <_Hit>[];
      for (final line in scaled) {
        for (var i = 0; i < line.length - 1; i++) {
          final a = line[i];
          final b = line[i + 1];
          if ((a.y <= y && b.y > y) || (b.y <= y && a.y > y)) {
            final t = (y - a.y) / (b.y - a.y);
            final x = a.x + t * (b.x - a.x);
            final dir = b.y > a.y ? 1 : -1;
            xs.add(_Hit(x, dir));
          }
        }
      }
      xs.sort((a, b) => a.x.compareTo(b.x));
      if (fillRule == FillRule.evenOdd) {
        for (var i = 0; i + 1 < xs.length; i += 2) {
          _fill(coverage, width, originX, row, xs[i].x, xs[i + 1].x);
        }
      } else {
        var winding = 0;
        for (var i = 0; i < xs.length; i++) {
          final start = winding;
          winding += xs[i].dir;
          if (start == 0 && winding != 0 && i + 1 < xs.length) {
            _fill(coverage, width, originX, row, xs[i].x, xs[i + 1].x);
          } else if (start != 0 && i + 1 < xs.length) {
            _fill(coverage, width, originX, row, xs[i].x, xs[i + 1].x);
          }
        }
      }
    }
    // Flip to top-down.
    final flipped = Uint8List(width * height);
    for (var row = 0; row < height; row++) {
      final src = (height - 1 - row) * width;
      flipped.setRange(row * width, row * width + width, coverage, src);
    }
    return GlyphRaster(
      coverage: flipped,
      width: width,
      height: height,
      fillRule: fillRule,
      composite: outline.composite,
      usedFlattenedCurves: usedCurves,
      originX: originX,
      originY: originY,
    );
  }
}

final class _Hit {
  const _Hit(this.x, this.dir);
  final double x;
  final int dir;
}

void _fill(
  Uint8List coverage,
  int width,
  double originX,
  int row,
  double x0,
  double x1,
) {
  if (x1 < x0) {
    final t = x0;
    x0 = x1;
    x1 = t;
  }
  var start = (x0 - originX).ceil();
  var end = (x1 - originX).ceil();
  if (start < 0) start = 0;
  if (end > width) end = width;
  final offset = row * width;
  for (var x = start; x < end; x++) {
    coverage[offset + x] = 255;
  }
}
