import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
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
}) {
  final size = canvas.captionHeightPx.toDouble();
  final scale = motion == null
      ? 1.0
      : ((motion.scalePermilleX + motion.scalePermilleY) / 2) / 1000.0;
  return TextStyleParams(
    fontRef: fontRef,
    fontHash: fontHash,
    fontSizePx: math.max(6.0, size * scale),
    fillRGBA: const [1, 1, 1, 1],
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

/// Shape [text] with [studio_text_shaper] and rasterize into one
/// [CaptionGlyphCoverage] for compositor blit. Not Flutter overlay / libass.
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
  if (text.isEmpty) return null;
  final resolvedStyle = style ??
      defaultCaptionTextStyle(
        canvas: canvas,
        fontRef: fontRef,
        fontHash: fontHash,
        motion: motion,
      );
  final shaped = shaper.shape(
    ShapeRequest(
      cueId: captionId,
      text: text,
      style: resolvedStyle,
      canvasWidth: canvas.widthPx.toDouble(),
      canvasHeight: canvas.heightPx.toDouble(),
    ),
  );
  final glyphs = shaped.allGlyphs;
  if (glyphs.isEmpty) return null;

  final rasterizer = const GlyphRasterizer();
  final pixelSize = resolvedStyle.fontSizePx;
  // Collect positioned glyph rasters in canvas (y-down) space.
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
    // placement.x/y are baseline in y-down layout; raster origin is y-up local.
    final destX =
        (g.x + raster.originX).floor() + motion.offsetXPx;
    final destY =
        (g.y - raster.originY - raster.height).floor() + motion.offsetYPx;
    pieces.add(
      _PlacedCoverage(
        coverage: raster.coverage,
        width: raster.width,
        height: raster.height,
        destX: destX,
        destY: destY,
      ),
    );
    minX = math.min(minX, destX);
    minY = math.min(minY, destY);
    maxX = math.max(maxX, destX + raster.width);
    maxY = math.max(maxY, destY + raster.height);
  }
  if (pieces.isEmpty || minX >= maxX || minY >= maxY) return null;

  // Clip union to engineering canvas — layout was full canvas, not monitor.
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

  final fill = resolvedStyle.fillRGBA;
  return CaptionGlyphCoverage(
    coverage: coverage,
    width: width,
    height: height,
    originX: originX,
    originY: originY,
    fillR: (fill[0].clamp(0.0, 1.0) * 255).round(),
    fillG: (fill[1].clamp(0.0, 1.0) * 255).round(),
    fillB: (fill[2].clamp(0.0, 1.0) * 255).round(),
  );
}

/// Inject into [drawCaptionsOntoProgramFrame] / S1 compose.
CaptionCoverageForCaption coverageForCaptionFromSharedTextShaper({
  required SharedTextShaper shaper,
  required FontRegistry fontRegistry,
  required String fontRef,
  String? fontHash,
}) {
  return ({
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
  };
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

/// Build [coverageForCaptionFromSharedTextShaper] from raw font bytes.
/// Product shell / encodeS1 inject this so glyphs come from studio_text_shaper
/// (not Flutter overlay / libass). Caller supplies licensed font bytes.
CaptionCoverageForCaption coverageForCaptionFromFontBytes({
  required List<int> fontBytes,
  required String fontRef,
  String? fontHash,
  bool licensedForFallback = true,
  /// Extra licensed faces for missing-glyph substitute (AssFontLayoutPolicy /
  /// ASS_LAYOUT_MAY_CHANGE path). Primary [fontBytes] stays the style face.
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


/// Product font admission: load engineering [fontRefs] bytes via BlobStore
/// resolve(hash). Returns null when fontRefs is empty or no hash resolves —
/// callers must keep that gap (do not invent fonts or treat demo fixtures as
/// product admission).
Future<CaptionCoverageForCaption?> coverageForCaptionFromProjectFontRefs({
  required Map<String, dynamic> projectJson,
  required Future<File> Function(String hash) resolveBlob,
}) async {
  final rawRefs = projectJson['fontRefs'];
  if (rawRefs is! List || rawRefs.isEmpty) return null;

  final fonts = FontRegistry();
  final registeredIds = <String>{};
  for (final raw in rawRefs) {
    if (raw is! Map) continue;
    final id = raw['id'];
    final hash = raw['hash'];
    if (id is! String || id.isEmpty || hash is! String || hash.isEmpty) {
      continue;
    }
    try {
      final file = await resolveBlob(hash);
      final bytes = Uint8List.fromList(await file.readAsBytes());
      fonts.register(
        FontRecord(
          fontRef: id,
          bytes: bytes,
          fontHash: hash,
          licensedForFallback: raw['embedAllowed'] == true,
        ),
      );
      registeredIds.add(id);
    } on StudioException {
      // Missing or mismatched blob — skip this font, do not invent bytes.
      continue;
    }
  }
  if (registeredIds.isEmpty) return null;

  final defaultRef = projectJson['defaultFontRef'];
  final styleRef = (defaultRef is String && registeredIds.contains(defaultRef))
      ? defaultRef
      : registeredIds.first;
  final styleHash = () {
    for (final raw in rawRefs) {
      if (raw is Map && raw['id'] == styleRef && raw['hash'] is String) {
        return raw['hash'] as String;
      }
    }
    return null;
  }();

  return coverageForCaptionFromSharedTextShaper(
    shaper: SharedTextShaper(fonts),
    fontRegistry: fonts,
    fontRef: styleRef,
    fontHash: styleHash,
  );
}
