import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';

/// How a CPU scanline fill treats overlapping contours.
enum FillRule { evenOdd, nonZero }

/// Documented s4 / s5a caption text style. [layoutRect] is canvas-pixel
/// `[left, top, right, bottom]`, matching the inset-tuple reading in
/// ADR 0193 rather than an invented xywh packing.
final class TextStyleParams {
  const TextStyleParams({
    this.fontRef,
    this.fontHash,
    required this.fontSizePx,
    required this.fillRGBA,
    required this.strokePx,
    required this.shadow,
    required this.lineHeight,
    required this.letterSpacing,
    required this.alignment,
    required this.layoutRect,
  });

  final String? fontRef, fontHash;
  final double fontSizePx, strokePx, lineHeight, letterSpacing;
  final List<double> fillRGBA, layoutRect;
  final TextShadow shadow;
  final TextAlignment alignment;

  void validate() {
    if (!fontSizePx.isFinite || fontSizePx < 6 || fontSizePx > 1024) {
      throw const StudioException('TEXT_STYLE_INVALID', 'fontSizePx');
    }
    if (!_rgba(fillRGBA)) {
      throw const StudioException('TEXT_STYLE_INVALID', 'fillRGBA');
    }
    if (!strokePx.isFinite || strokePx < 0 || strokePx > 32) {
      throw const StudioException('TEXT_STYLE_INVALID', 'strokePx');
    }
    shadow.validate();
    if (!lineHeight.isFinite || lineHeight < 0.5 || lineHeight > 4) {
      throw const StudioException('TEXT_STYLE_INVALID', 'lineHeight');
    }
    if (!letterSpacing.isFinite ||
        letterSpacing < -100 ||
        letterSpacing > 100) {
      throw const StudioException('TEXT_STYLE_INVALID', 'letterSpacing');
    }
    if (layoutRect.length != 4 || layoutRect.any((v) => !v.isFinite)) {
      throw const StudioException('LAYOUT_RECT_INVALID', 'layoutRect');
    }
    if (layoutRect[0] >= layoutRect[2] || layoutRect[1] >= layoutRect[3]) {
      throw const StudioException('LAYOUT_RECT_INVALID', 'layoutRect');
    }
  }
}

final class TextShadow {
  const TextShadow({
    required this.offsetX,
    required this.offsetY,
    required this.blurPx,
    required this.rgba,
  });

  final double offsetX, offsetY, blurPx;
  final List<double> rgba;

  void validate() {
    if (!offsetX.isFinite || offsetX < -1024 || offsetX > 1024) {
      throw const StudioException('TEXT_STYLE_INVALID', 'shadow.offsetX');
    }
    if (!offsetY.isFinite || offsetY < -1024 || offsetY > 1024) {
      throw const StudioException('TEXT_STYLE_INVALID', 'shadow.offsetY');
    }
    if (!blurPx.isFinite || blurPx < 0 || blurPx > 128) {
      throw const StudioException('TEXT_STYLE_INVALID', 'shadow.blurPx');
    }
    if (!_rgba(rgba)) {
      throw const StudioException('TEXT_STYLE_INVALID', 'shadow.rgba');
    }
  }
}

enum TextAlignment { left, center, right, justify }

/// Official color-font table forms named in the plan. This is detection
/// only; the tables are not executed, and product names such as
/// 「三色 / 十色彩」 are not invented.
final class ColorFontForms {
  const ColorFontForms({
    this.colr = false,
    this.sbix = false,
    this.cbdt = false,
    this.svg = false,
  });

  final bool colr, sbix, cbdt, svg;

  bool get present => colr || sbix || cbdt || svg;

  List<String> get tags {
    return [
      if (colr) 'COLR',
      if (sbix) 'sbix',
      if (cbdt) 'CBDT',
      if (svg) 'SVG',
    ];
  }
}

final class FontRecord {
  const FontRecord({
    required this.fontRef,
    required this.bytes,
    this.fontHash,
    this.licensedForFallback = false,
  });

  final String fontRef;
  final Uint8List bytes;
  final String? fontHash;
  final bool licensedForFallback;
}

final class GlyphPlacement {
  const GlyphPlacement({
    required this.glyphId,
    required this.cluster,
    required this.codePoint,
    required this.fontRef,
    required this.fontHash,
    required this.x,
    required this.y,
    required this.xAdvance,
    required this.yAdvance,
    required this.xOffset,
    required this.yOffset,
    required this.fromFallback,
    required this.uncovered,
  });

  final int glyphId, cluster, codePoint;
  final String fontRef, fontHash;
  final double x, y, xAdvance, yAdvance, xOffset, yOffset;
  final bool fromFallback, uncovered;
}

final class GlyphRun {
  const GlyphRun({
    required this.fontRef,
    required this.fontHash,
    required this.glyphs,
  });

  final String fontRef, fontHash;
  final List<GlyphPlacement> glyphs;
}

final class FallbackUse {
  const FallbackUse({
    required this.codePoint,
    required this.cluster,
    required this.requestedFontRef,
    required this.requestedFontHash,
    required this.usedFontRef,
    required this.usedFontHash,
  });

  final int codePoint, cluster;
  final String requestedFontRef, requestedFontHash, usedFontRef, usedFontHash;
}

final class UncoveredGlyph {
  const UncoveredGlyph({
    required this.codePoint,
    required this.cluster,
    required this.requestedFontRef,
    required this.requestedFontHash,
  });

  final int codePoint, cluster;
  final String requestedFontRef, requestedFontHash;
}

final class ShapedText {
  const ShapedText({
    required this.cueId,
    required this.glyphRunHash,
    required this.runs,
    required this.fallbackUses,
    required this.uncoveredGlyphs,
    required this.layoutRect,
    required this.inkBounds,
    required this.stayedInsideSafeArea,
    required this.safeAreaChecked,
    required this.layoutOverflow,
    required this.complexScriptReported,
    required this.openTypeLayoutTablesPresent,
    required this.colorFontFormsPresent,
    required this.style,
    required this.deterministicShapingClaimed,
    required this.sourceIntervalCropOpened,
    required this.burnInOpened,
    required this.ffmpegDrawtextUsed,
  });

  final String cueId, glyphRunHash;
  final List<GlyphRun> runs;
  final List<FallbackUse> fallbackUses;
  final List<UncoveredGlyph> uncoveredGlyphs;
  final List<double> layoutRect, inkBounds;
  final bool stayedInsideSafeArea,
      safeAreaChecked,
      layoutOverflow,
      complexScriptReported,
      openTypeLayoutTablesPresent,
      colorFontFormsPresent,
      deterministicShapingClaimed,
      sourceIntervalCropOpened,
      burnInOpened,
      ffmpegDrawtextUsed;
  final TextStyleParams style;

  List<GlyphPlacement> get allGlyphs => [
    for (final run in runs) ...run.glyphs,
  ];
}

bool _rgba(List<double> value) {
  if (value.length != 4) return false;
  return value.every((v) => v.isFinite && v >= 0 && v <= 1);
}
