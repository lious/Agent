import 'dart:math' as math;
import 'dart:typed_data';

import 'package:studio_document/studio_document.dart';
import 'package:studio_text_shaper/studio_text_shaper.dart';

/// Default bottom-center layout box on the engineering canvas (not monitor).
List<double> defaultCaptionLayoutRect(CaptionCanvas canvas) {
  final w = canvas.widthPx.toDouble();
  final h = canvas.heightPx.toDouble();
  final boxH = math.max(canvas.captionHeightPx.toDouble(), h * 0.12);
  final top = h - boxH - h * 0.06;
  final left = w * 0.08;
  final right = w * 0.92;
  final bottom = math.min(h - h * 0.04, top + boxH);
  return [left, top, right, bottom];
}

TextStyleParams defaultCaptionTextStyle({
  required CaptionCanvas canvas,
  required String fontRef,
  String? fontHash,
  CaptionMotionFrame? motion,
  double? fontSizePx,
  List<double>? fillRgba,
}) {
  final size = fontSizePx ?? canvas.captionHeightPx.toDouble();
  final scale = motion == null
      ? 1.0
      : (motion.scalePermilleX == motion.scalePermilleY
          ? motion.scalePermilleX / 1000.0
          : 1.0);
  return TextStyleParams(
    fontRef: fontRef,
    fontHash: fontHash,
    fontSizePx: math.max(6.0, size * scale),
    fillRGBA: fillRgba ?? const [1, 1, 1, 1],
    strokePx: 0,
    shadow: const TextShadow(
      offsetX: 0,
      offsetY: 0,
      blurPx: 0,
      rgba: [0, 0, 0, 0],
    ),
    lineHeight: 1.2,
    letterSpacing: 0,
    alignment: TextAlignment.center,
    layoutRect: defaultCaptionLayoutRect(canvas),
  );
}

int _chanByte(double v) => (v.clamp(0.0, 1.0) * 255.0).round().clamp(0, 255);

/// Blend non-premultiplied source (sr, sg, sb, sa) over destination RGBA buffer
/// at pixel index [di] via Porter-Duff source-over.
void _sourceOverRgba(
  Uint8List dst,
  int di,
  int sr,
  int sg,
  int sb,
  int sa,
) {
  if (sa <= 0) return;
  final da = dst[di + 3];
  if (da == 0 || sa == 255) {
    dst[di] = sr;
    dst[di + 1] = sg;
    dst[di + 2] = sb;
    dst[di + 3] = sa;
    return;
  }
  final outA = sa + ((da * (255 - sa)) ~/ 255);
  if (outA <= 0) return;
  final invSa = 255 - sa;
  final premulR = sr * sa + ((dst[di] * da * invSa) ~/ 255);
  final premulG = sg * sa + ((dst[di + 1] * da * invSa) ~/ 255);
  final premulB = sb * sa + ((dst[di + 2] * da * invSa) ~/ 255);
  dst[di] = (premulR ~/ outA).clamp(0, 255);
  dst[di + 1] = (premulG ~/ outA).clamp(0, 255);
  dst[di + 2] = (premulB ~/ outA).clamp(0, 255);
  dst[di + 3] = outA.clamp(0, 255);
}

/// Deterministic bilinear scale of a single-channel coverage bitmap around its
/// center.
({Uint8List coverage, int width, int height, int destX, int destY})
    _scaleCoverageBilinear(
  Uint8List src,
  int srcW,
  int srcH,
  int destX,
  int destY,
  double scale,
) {
  final dstW = math.max(1, (srcW * scale).round());
  final dstH = math.max(1, (srcH * scale).round());
  final out = Uint8List(dstW * dstH);
  final invS = 1.0 / scale;
  final srcCx = srcW * 0.5;
  final srcCy = srcH * 0.5;
  final dstCx = dstW * 0.5;
  final dstCy = dstH * 0.5;
  for (var y = 0; y < dstH; y++) {
    final sy = (y + 0.5 - dstCy) * invS + srcCy - 0.5;
    final y0 = sy.floor();
    final fy = sy - y0;
    final y1 = y0 + 1;
    for (var x = 0; x < dstW; x++) {
      final sx = (x + 0.5 - dstCx) * invS + srcCx - 0.5;
      final x0 = sx.floor();
      final fx = sx - x0;
      final x1 = x0 + 1;
      double sample(int px, int py) {
        if (px < 0 || px >= srcW || py < 0 || py >= srcH) return 0.0;
        return src[py * srcW + px].toDouble();
      }

      final v00 = sample(x0, y0);
      final v10 = sample(x1, y0);
      final v01 = sample(x0, y1);
      final v11 = sample(x1, y1);
      final v = (v00 * (1 - fx) + v10 * fx) * (1 - fy) +
          (v01 * (1 - fx) + v11 * fx) * fy;
      out[y * dstW + x] = v.round().clamp(0, 255);
    }
  }
  final newDestX = (destX + srcCx - dstCx).round();
  final newDestY = (destY + srcCy - dstCy).round();
  return (
    coverage: out,
    width: dstW,
    height: dstH,
    destX: newDestX,
    destY: newDestY,
  );
}

/// Deterministic bilinear inverse-mapped affine transform (anisotropic scale +
/// rotation around center) on an RGBA buffer.
({Uint8List rgba, int width, int height, int left, int top})
    _transformRgbaBilinear({
  required Uint8List src,
  required int srcW,
  required int srcH,
  required int srcLeft,
  required int srcTop,
  required double scaleX,
  required double scaleY,
  required int rotationMilliDeg,
}) {
  final theta = rotationMilliDeg * math.pi / 180000.0;
  final cosT = math.cos(theta);
  final sinT = math.sin(theta);
  final cx = srcW * 0.5;
  final cy = srcH * 0.5;

  // Forward transform of the 4 corners around center: scale then rotate.
  double minX = double.infinity, maxX = double.negativeInfinity;
  double minY = double.infinity, maxY = double.negativeInfinity;
  for (final corner in [
    (-cx, -cy),
    (cx, -cy),
    (-cx, cy),
    (cx, cy),
  ]) {
    final sx = corner.$1 * scaleX;
    final sy = corner.$2 * scaleY;
    final rx = sx * cosT - sy * sinT;
    final ry = sx * sinT + sy * cosT;
    if (rx < minX) minX = rx;
    if (rx > maxX) maxX = rx;
    if (ry < minY) minY = ry;
    if (ry > maxY) maxY = ry;
  }

  final dstW = math.max(1, (maxX - minX).ceil());
  final dstH = math.max(1, (maxY - minY).ceil());
  final dstCx = dstW * 0.5;
  final dstCy = dstH * 0.5;
  final out = Uint8List(dstW * dstH * 4);
  final invSx = scaleX.abs() < 1e-6 ? 0.0 : 1.0 / scaleX;
  final invSy = scaleY.abs() < 1e-6 ? 0.0 : 1.0 / scaleY;

  for (var y = 0; y < dstH; y++) {
    final dy = y + 0.5 - dstCy;
    for (var x = 0; x < dstW; x++) {
      final dx = x + 0.5 - dstCx;
      // Inverse rotate then inverse scale.
      final ux = (dx * cosT + dy * sinT) * invSx + cx - 0.5;
      final uy = (-dx * sinT + dy * cosT) * invSy + cy - 0.5;
      final x0 = ux.floor();
      final y0 = uy.floor();
      final fx = ux - x0;
      final fy = uy - y0;
      if (x0 + 1 < 0 || x0 >= srcW || y0 + 1 < 0 || y0 >= srcH) continue;

      double w00 = (1 - fx) * (1 - fy);
      double w10 = fx * (1 - fy);
      double w01 = (1 - fx) * fy;
      double w11 = fx * fy;

      double aSum = 0, rSum = 0, gSum = 0, bSum = 0;
      void accum(int px, int py, double w) {
        if (w <= 0 || px < 0 || px >= srcW || py < 0 || py >= srcH) return;
        final si = (py * srcW + px) * 4;
        final a = src[si + 3].toDouble();
        if (a <= 0) return;
        final wa = w * a;
        aSum += wa;
        rSum += src[si] * wa;
        gSum += src[si + 1] * wa;
        bSum += src[si + 2] * wa;
      }

      accum(x0, y0, w00);
      accum(x0 + 1, y0, w10);
      accum(x0, y0 + 1, w01);
      accum(x0 + 1, y0 + 1, w11);
      final outA = aSum.round().clamp(0, 255);
      if (outA == 0) continue;
      final di = (y * dstW + x) * 4;
      out[di] = (rSum / aSum).round().clamp(0, 255);
      out[di + 1] = (gSum / aSum).round().clamp(0, 255);
      out[di + 2] = (bSum / aSum).round().clamp(0, 255);
      out[di + 3] = outA;
    }
  }
  final newLeft = (srcLeft + cx - dstCx).round();
  final newTop = (srcTop + cy - dstCy).round();
  return (rgba: out, width: dstW, height: dstH, left: newLeft, top: newTop);
}

List<({int start, int end})> _wordUtf16Spans(String text, List<TimedWord> words) {
  final spans = <({int start, int end})>[];
  var cursor = 0;
  for (final w in words) {
    if (w.text.isEmpty) {
      spans.add((start: cursor, end: cursor));
      continue;
    }
    final found = text.indexOf(w.text, cursor);
    if (found >= 0) {
      spans.add((start: found, end: found + w.text.length));
      cursor = found + w.text.length;
    } else {
      spans.add((start: cursor, end: math.min(text.length, cursor + w.text.length)));
      cursor = math.min(text.length, cursor + w.text.length);
    }
  }
  return spans;
}

Map<int, int> _utf16ToRuneIndex(String text) {
  final map = <int, int>{};
  var utf16 = 0;
  var runeIdx = 0;
  for (final rune in text.runes) {
    map[utf16] = runeIdx;
    utf16 += rune > 0xFFFF ? 2 : 1;
    runeIdx += 1;
  }
  return map;
}

int? _unitIndexForGlyph({
  required int cluster,
  required int glyphIndex,
  required int totalGlyphs,
  required bool useWords,
  required List<({int start, int end})> wordSpans,
  required Map<int, int> runeMap,
  required int unitCount,
}) {
  if (unitCount <= 0) return null;
  if (useWords) {
    for (var i = 0; i < wordSpans.length; i++) {
      final span = wordSpans[i];
      if (cluster >= span.start && cluster < span.end) {
        return i < unitCount ? i : unitCount - 1;
      }
    }
    // Nearest preceding word if cluster is between words (e.g. punctuation/space).
    for (var i = wordSpans.length - 1; i >= 0; i--) {
      if (cluster >= wordSpans[i].start) {
        return i < unitCount ? i : unitCount - 1;
      }
    }
    return totalGlyphs > 0 ? (glyphIndex * unitCount ~/ totalGlyphs).clamp(0, unitCount - 1) : 0;
  }
  final direct = runeMap[cluster];
  if (direct != null) return direct.clamp(0, unitCount - 1);
  return totalGlyphs > 0 ? (glyphIndex * unitCount ~/ totalGlyphs).clamp(0, unitCount - 1) : 0;
}

/// Entry-aware pure-Dart shaper + CPU rasterizer supporting
/// [CaptionProgramStyleSpec] (fontRef, fontSize, colors, outline, plate),
/// per-unit [CaptionMotionFrame.units] (typewriter, karaoke/bounce, perCharPulse),
/// anisotropic scaling, and [CaptionMotionFrame.rotationMilliDeg] (sway).
CaptionGlyphCoverage? captionGlyphCoverageForEntryFromSharedTextShaper({
  required SharedTextShaper shaper,
  required FontRegistry fontRegistry,
  required CaptionProgramDrawEntry entry,
  required CaptionCanvas canvas,
  required CaptionMotionFrame motion,
  required String defaultFontRef,
  String? defaultFontHash,
  FillRule fillRule = FillRule.nonZero,
}) {
  if (entry.text.isEmpty) return null;
  if (motion.opacityPermille <= 0) {
    return CaptionGlyphCoverage.skippedEmpty();
  }
  if (motion.units.isNotEmpty &&
      motion.units.every((u) => !u.visible || u.opacityPermille <= 0)) {
    return CaptionGlyphCoverage.skippedEmpty();
  }

  final style = entry.style;
  final requestedFontRef = style.fontRef ?? defaultFontRef;
  final requestedFontHash = style.fontRef != null ? null : defaultFontHash;
  // Explicit fontRef must be registered; never silently substitute.
  if (style.fontRef != null) {
    fontRegistry.resolve(fontRef: style.fontRef!);
  }

  final isIsotropic = motion.scalePermilleX == motion.scalePermilleY;
  final baseFontSize = style.fontSizePx ?? canvas.captionHeightPx.toDouble();
  final resolvedTextStyle = defaultCaptionTextStyle(
    canvas: canvas,
    fontRef: requestedFontRef,
    fontHash: requestedFontHash,
    motion: motion,
    fontSizePx: baseFontSize,
    fillRgba: style.textColorRgba,
  );

  final shaped = shaper.shape(
    ShapeRequest(
      cueId: entry.id,
      text: entry.text,
      style: resolvedTextStyle,
      canvasWidth: canvas.widthPx.toDouble(),
      canvasHeight: canvas.heightPx.toDouble(),
    ),
  );
  final glyphs = shaped.allGlyphs;
  if (glyphs.isEmpty) return null;

  final useWords = entry.words.isNotEmpty;
  final wordSpans = useWords ? _wordUtf16Spans(entry.text, entry.words) : const <({int start, int end})>[];
  final runeMap = useWords ? const <int, int>{} : _utf16ToRuneIndex(entry.text);
  final wholeScalePermille = isIsotropic ? math.max(1, motion.scalePermilleX) : 1000;

  final rasterizer = const GlyphRasterizer();
  final pixelSize = resolvedTextStyle.fontSizePx;
  final pieces = <_StyledPlacedGlyph>[];
  var hadInvisibleUnits = false;
  var minX = 1 << 30;
  var minY = 1 << 30;
  var maxX = -1 << 30;
  var maxY = -1 << 30;

  for (var gi = 0; gi < glyphs.length; gi++) {
    final g = glyphs[gi];
    if (g.uncovered || g.glyphId <= 0) continue;
    final unitIdx = _unitIndexForGlyph(
      cluster: g.cluster,
      glyphIndex: gi,
      totalGlyphs: glyphs.length,
      useWords: useWords,
      wordSpans: wordSpans,
      runeMap: runeMap,
      unitCount: motion.units.length,
    );
    final unit = unitIdx != null ? motion.units[unitIdx] : null;
    if (unit != null && (!unit.visible || unit.opacityPermille <= 0)) {
      hadInvisibleUnits = true;
      continue;
    }

    final font = fontRegistry.resolve(fontRef: g.fontRef, fontHash: g.fontHash);
    final raster = rasterizer.rasterize(
      font: font,
      glyphId: g.glyphId,
      pixelSize: pixelSize,
      fillRule: fillRule,
    );
    if (!raster.coverage.any((v) => v > 0)) continue;

    var cov = raster.coverage;
    var w = raster.width;
    var h = raster.height;
    var destX = (g.x + raster.originX).floor();
    var destY = (g.y - raster.originY - raster.height).floor();

    if (unit != null && unit.scalePermille != wholeScalePermille) {
      final relScale = (unit.scalePermille / wholeScalePermille).clamp(0.1, 4.0);
      if ((relScale - 1.0).abs() > 1e-4) {
        final scaled = _scaleCoverageBilinear(cov, w, h, destX, destY, relScale);
        cov = scaled.coverage;
        w = scaled.width;
        h = scaled.height;
        destX = scaled.destX;
        destY = scaled.destY;
      }
    }

    final List<double> roleColor;
    switch (unit?.colorRole) {
      case 'highlight':
        roleColor = style.highlightColorRgba;
      case 'unread':
        roleColor = style.unreadColorRgba;
      default:
        roleColor = style.textColorRgba;
    }
    final unitOp = unit?.opacityPermille ?? motion.opacityPermille;

    pieces.add(
      _StyledPlacedGlyph(
        coverage: cov,
        width: w,
        height: h,
        destX: destX,
        destY: destY,
        r: _chanByte(roleColor[0]),
        g: _chanByte(roleColor[1]),
        b: _chanByte(roleColor[2]),
        a: _chanByte(roleColor[3]),
        opacityPermille: unitOp.clamp(0, 1000),
      ),
    );
    minX = math.min(minX, destX);
    minY = math.min(minY, destY);
    maxX = math.max(maxX, destX + w);
    maxY = math.max(maxY, destY + h);
  }

  if (pieces.isEmpty) {
    return hadInvisibleUnits ? CaptionGlyphCoverage.skippedEmpty() : null;
  }
  if (minX >= maxX || minY >= maxY) return null;

  final outlineR = style.outlineWidthPx > 0
      ? style.outlineWidthPx.round().clamp(1, 32)
      : 0;
  final hasBg = style.backgroundColorRgba[3] > 0.0;
  final padX = hasBg
      ? math.max(outlineR, (0.35 * pixelSize).round())
      : outlineR;
  final padY = hasBg
      ? math.max(outlineR, (0.20 * pixelSize).round())
      : outlineR;

  var boxLeft = minX - padX;
  var boxTop = minY - padY;
  var boxW = (maxX + padX) - boxLeft;
  var boxH = (maxY + padY) - boxTop;
  if (boxW < 1 || boxH < 1) return null;

  var rgba = Uint8List(boxW * boxH * 4);

  // 1. Semi-transparent background plate.
  if (hasBg) {
    final bgR = _chanByte(style.backgroundColorRgba[0]);
    final bgG = _chanByte(style.backgroundColorRgba[1]);
    final bgB = _chanByte(style.backgroundColorRgba[2]);
    final bgA = (_chanByte(style.backgroundColorRgba[3]) *
            motion.opacityPermille) ~/
        1000;
    if (bgA > 0) {
      for (var i = 0; i < boxW * boxH; i++) {
        final di = i * 4;
        rgba[di] = bgR;
        rgba[di + 1] = bgG;
        rgba[di + 2] = bgB;
        rgba[di + 3] = bgA;
      }
    }
  }

  // 2. Outline (Euclidean disk dilation of union glyph coverage).
  if (outlineR > 0) {
    final unionMask = Uint8List(boxW * boxH);
    for (final p in pieces) {
      for (var y = 0; y < p.height; y++) {
        final ly = (p.destY - boxTop) + y;
        if (ly < 0 || ly >= boxH) continue;
        for (var x = 0; x < p.width; x++) {
          final lx = (p.destX - boxLeft) + x;
          if (lx < 0 || lx >= boxW) continue;
          final c = (p.coverage[y * p.width + x] * p.opacityPermille) ~/ 1000;
          final ui = ly * boxW + lx;
          if (c > unionMask[ui]) unionMask[ui] = c;
        }
      }
    }
    final oR = _chanByte(style.outlineColorRgba[0]);
    final oG = _chanByte(style.outlineColorRgba[1]);
    final oB = _chanByte(style.outlineColorRgba[2]);
    final oA = _chanByte(style.outlineColorRgba[3]);
    final r2 = outlineR * outlineR;
    final offsets = <(int, int)>[];
    for (var dy = -outlineR; dy <= outlineR; dy++) {
      for (var dx = -outlineR; dx <= outlineR; dx++) {
        if (dx * dx + dy * dy <= r2) offsets.add((dx, dy));
      }
    }
    for (var y = 0; y < boxH; y++) {
      for (var x = 0; x < boxW; x++) {
        var maxCov = 0;
        for (final (dx, dy) in offsets) {
          final sx = x + dx;
          final sy = y + dy;
          if (sx < 0 || sx >= boxW || sy < 0 || sy >= boxH) continue;
          final v = unionMask[sy * boxW + sx];
          if (v > maxCov) {
            maxCov = v;
            if (maxCov == 255) break;
          }
        }
        if (maxCov == 0) continue;
        final sa = (maxCov * oA) ~/ 255;
        _sourceOverRgba(rgba, (y * boxW + x) * 4, oR, oG, oB, sa);
      }
    }
  }

  // 3. Glyph fills (per-unit colorRole and opacity).
  for (final p in pieces) {
    for (var y = 0; y < p.height; y++) {
      final ly = (p.destY - boxTop) + y;
      if (ly < 0 || ly >= boxH) continue;
      for (var x = 0; x < p.width; x++) {
        final lx = (p.destX - boxLeft) + x;
        if (lx < 0 || lx >= boxW) continue;
        final cov = p.coverage[y * p.width + x];
        if (cov == 0) continue;
        final sa = (cov * p.a * p.opacityPermille) ~/ (255 * 1000);
        if (sa <= 0) continue;
        _sourceOverRgba(rgba, (ly * boxW + lx) * 4, p.r, p.g, p.b, sa);
      }
    }
  }

  // 4. Anisotropic scaling and/or sway rotation.
  final needsTransform = !isIsotropic || motion.rotationMilliDeg != 0;
  if (needsTransform) {
    final transformed = _transformRgbaBilinear(
      src: rgba,
      srcW: boxW,
      srcH: boxH,
      srcLeft: boxLeft,
      srcTop: boxTop,
      scaleX: isIsotropic ? 1.0 : motion.scalePermilleX / 1000.0,
      scaleY: isIsotropic ? 1.0 : motion.scalePermilleY / 1000.0,
      rotationMilliDeg: motion.rotationMilliDeg,
    );
    rgba = transformed.rgba;
    boxW = transformed.width;
    boxH = transformed.height;
    boxLeft = transformed.left;
    boxTop = transformed.top;
  }

  // 5. Apply translation offset and clip to engineering canvas.
  boxLeft += motion.offsetXPx;
  boxTop += motion.offsetYPx;

  final originX = math.max(0, boxLeft);
  final originY = math.max(0, boxTop);
  final right = math.min(canvas.widthPx, boxLeft + boxW);
  final bottom = math.min(canvas.heightPx, boxTop + boxH);
  if (right <= originX || bottom <= originY) {
    // Completely slid/moved outside engineering canvas: legal empty frame.
    return CaptionGlyphCoverage.skippedEmpty();
  }

  final outW = right - originX;
  final outH = bottom - originY;
  final clippedRgba = Uint8List(outW * outH * 4);
  final clippedCov = Uint8List(outW * outH);
  var anyNonZero = false;
  for (var y = 0; y < outH; y++) {
    final sy = (originY - boxTop) + y;
    for (var x = 0; x < outW; x++) {
      final sx = (originX - boxLeft) + x;
      final si = (sy * boxW + sx) * 4;
      final a = rgba[si + 3];
      if (a == 0) continue;
      anyNonZero = true;
      final di = (y * outW + x) * 4;
      clippedRgba[di] = rgba[si];
      clippedRgba[di + 1] = rgba[si + 1];
      clippedRgba[di + 2] = rgba[si + 2];
      clippedRgba[di + 3] = a;
      clippedCov[y * outW + x] = a;
    }
  }
  if (!anyNonZero) return CaptionGlyphCoverage.skippedEmpty();

  return CaptionGlyphCoverage(
    coverage: clippedCov,
    rgba: clippedRgba,
    width: outW,
    height: outH,
    originX: originX,
    originY: originY,
    fillR: _chanByte(style.textColorRgba[0]),
    fillG: _chanByte(style.textColorRgba[1]),
    fillB: _chanByte(style.textColorRgba[2]),
  );
}

/// Backward-compatible wrapper shaping [text] with [studio_text_shaper] and
/// rasterizing into one [CaptionGlyphCoverage].
CaptionGlyphCoverage? captionGlyphCoverageFromSharedTextShaper({
  required SharedTextShaper shaper,
  required FontRegistry fontRegistry,
  required String captionId,
  required String text,
  required CaptionCanvas canvas,
  required CaptionMotionFrame motion,
  required String fontRef,
  String? fontHash,
  TextStyleParams? style,
  FillRule fillRule = FillRule.nonZero,
}) {
  if (style != null) {
    // Explicit TextStyleParams override: preserve legacy single-color path.
    if (text.isEmpty) return null;
    final shaped = shaper.shape(
      ShapeRequest(
        cueId: captionId,
        text: text,
        style: style,
        canvasWidth: canvas.widthPx.toDouble(),
        canvasHeight: canvas.heightPx.toDouble(),
      ),
    );
    final glyphs = shaped.allGlyphs;
    if (glyphs.isEmpty) return null;
    final rasterizer = const GlyphRasterizer();
    final pixelSize = style.fontSizePx;
    final pieces = <_PlacedCoverage>[];
    var minX = 1 << 30;
    var minY = 1 << 30;
    var maxX = -1 << 30;
    var maxY = -1 << 30;
    for (final g in glyphs) {
      if (g.uncovered || g.glyphId <= 0) continue;
      final font = fontRegistry.resolve(fontRef: g.fontRef, fontHash: g.fontHash);
      final raster = rasterizer.rasterize(
        font: font,
        glyphId: g.glyphId,
        pixelSize: pixelSize,
        fillRule: fillRule,
      );
      if (!raster.coverage.any((v) => v > 0)) continue;
      final destX = (g.x + raster.originX).floor() + motion.offsetXPx;
      final destY = (g.y - raster.originY - raster.height).floor() + motion.offsetYPx;
      pieces.add(_PlacedCoverage(
        coverage: raster.coverage,
        width: raster.width,
        height: raster.height,
        destX: destX,
        destY: destY,
      ));
      minX = math.min(minX, destX);
      minY = math.min(minY, destY);
      maxX = math.max(maxX, destX + raster.width);
      maxY = math.max(maxY, destY + raster.height);
    }
    if (pieces.isEmpty || minX >= maxX || minY >= maxY) return null;
    final originX = math.max(0, minX);
    final originY = math.max(0, minY);
    final right = math.min(canvas.widthPx, maxX);
    final bottom = math.min(canvas.heightPx, maxY);
    if (right <= originX || bottom <= originY) return null;
    final width = right - originX;
    final height = bottom - originY;
    final coverage = Uint8List(width * height);
    for (final p in pieces) {
      for (var y = 0; y < p.height; y++) {
        final py = p.destY + y;
        if (py < originY || py >= bottom) continue;
        for (var x = 0; x < p.width; x++) {
          final px = p.destX + x;
          if (px < originX || px >= right) continue;
          final cov = p.coverage[y * p.width + x];
          if (cov == 0) continue;
          final di = (py - originY) * width + (px - originX);
          if (cov > coverage[di]) coverage[di] = cov;
        }
      }
    }
    if (!coverage.any((v) => v > 0)) return null;
    final fill = style.fillRGBA;
    return CaptionGlyphCoverage(
      coverage: coverage,
      width: width,
      height: height,
      originX: originX,
      originY: originY,
      fillR: _chanByte(fill[0]),
      fillG: _chanByte(fill[1]),
      fillB: _chanByte(fill[2]),
    );
  }
  return captionGlyphCoverageForEntryFromSharedTextShaper(
    shaper: shaper,
    fontRegistry: fontRegistry,
    entry: CaptionProgramDrawEntry(
      id: captionId,
      start: Q.of(0),
      end: Q.of(1),
      text: text,
      motion: CaptionMotionSpec(),
    ),
    canvas: canvas,
    motion: motion,
    defaultFontRef: fontRef,
    defaultFontHash: fontHash,
    fillRule: fillRule,
  );
}

/// Inject into [drawCaptionsOntoProgramFrame] / S1 compose.
/// Attaches entry-aware coverage so style, word timing, outline, plate, and
/// rotation are honored automatically through the existing signature.
CaptionCoverageForCaption coverageForCaptionFromSharedTextShaper({
  required SharedTextShaper shaper,
  required FontRegistry fontRegistry,
  required String fontRef,
  String? fontHash,
}) {
  CaptionGlyphCoverage? base({
    required String captionId,
    required String text,
    required CaptionCanvas canvas,
    required CaptionMotionFrame motion,
  }) {
    return captionGlyphCoverageFromSharedTextShaper(
      shaper: shaper,
      fontRegistry: fontRegistry,
      captionId: captionId,
      text: text,
      canvas: canvas,
      motion: motion,
      fontRef: fontRef,
      fontHash: fontHash,
    );
  }

  return attachCaptionCoverageForEntry(
    base,
    ({
      required CaptionProgramDrawEntry entry,
      required CaptionCanvas canvas,
      required CaptionMotionFrame motion,
    }) =>
        captionGlyphCoverageForEntryFromSharedTextShaper(
          shaper: shaper,
          fontRegistry: fontRegistry,
          entry: entry,
          canvas: canvas,
          motion: motion,
          defaultFontRef: fontRef,
          defaultFontHash: fontHash,
        ),
  );
}

/// Build [coverageForCaptionFromSharedTextShaper] from raw font bytes.
CaptionCoverageForCaption coverageForCaptionFromFontBytes({
  required List<int> fontBytes,
  required String fontRef,
  String? fontHash,
  bool licensedForFallback = true,
  List<({List<int> bytes, String fontRef, String? fontHash})> fallbackFonts =
      const [],
}) {
  final fonts = FontRegistry();
  fonts.register(
    FontRecord(
      fontRef: fontRef,
      bytes: Uint8List.fromList(fontBytes),
      fontHash: fontHash,
      licensedForFallback: licensedForFallback,
    ),
  );
  for (final fb in fallbackFonts) {
    fonts.register(
      FontRecord(
        fontRef: fb.fontRef,
        bytes: Uint8List.fromList(fb.bytes),
        fontHash: fb.fontHash,
        licensedForFallback: true,
      ),
    );
  }
  return coverageForCaptionFromSharedTextShaper(
    shaper: SharedTextShaper(fonts),
    fontRegistry: fonts,
    fontRef: fontRef,
    fontHash: fontHash,
  );
}

final class _PlacedCoverage {
  const _PlacedCoverage({
    required this.coverage,
    required this.width,
    required this.height,
    required this.destX,
    required this.destY,
  });
  final Uint8List coverage;
  final int width, height, destX, destY;
}

final class _StyledPlacedGlyph {
  const _StyledPlacedGlyph({
    required this.coverage,
    required this.width,
    required this.height,
    required this.destX,
    required this.destY,
    required this.r,
    required this.g,
    required this.b,
    required this.a,
    required this.opacityPermille,
  });
  final Uint8List coverage;
  final int width, height, destX, destY;
  final int r, g, b, a, opacityPermille;
}
