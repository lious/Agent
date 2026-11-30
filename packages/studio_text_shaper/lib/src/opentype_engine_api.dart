import 'dart:typed_data';

/// Packed glyph emitted by a FreeType + HarfBuzz + FriBidi engine
/// (Linux native .so or the Web/WASM module).
final class NativeShapedGlyph {
  const NativeShapedGlyph({
    required this.glyphId,
    required this.cluster,
    required this.codePoint,
    required this.xAdvance,
    required this.yAdvance,
    required this.xOffset,
    required this.yOffset,
    required this.fontIndex,
    required this.bidiLevel,
    required this.fromFallback,
    required this.uncovered,
  });

  final int glyphId, cluster, codePoint, fontIndex, bidiLevel;
  final double xAdvance, yAdvance, xOffset, yOffset;
  final bool fromFallback, uncovered;
}

final class NativeShapeResult {
  const NativeShapeResult({
    required this.engineId,
    required this.freetypeVersion,
    required this.harfbuzzVersion,
    required this.fribidiVersion,
    required this.scriptTag,
    required this.languageTag,
    required this.direction,
    required this.gsubExecuted,
    required this.gposExecuted,
    required this.ligatureApplied,
    required this.bidiReordered,
    required this.paragraphRtl,
    required this.colorColr,
    required this.colorSbix,
    required this.colorCbdt,
    required this.colorSvg,
    required this.unitsPerEm,
    required this.ascentFUnit,
    required this.descentFUnit,
    required this.glyphs,
  });

  final String engineId,
      freetypeVersion,
      harfbuzzVersion,
      fribidiVersion,
      scriptTag,
      languageTag,
      direction;
  final bool gsubExecuted,
      gposExecuted,
      ligatureApplied,
      bidiReordered,
      paragraphRtl,
      colorColr,
      colorSbix,
      colorCbdt,
      colorSvg;
  final int unitsPerEm, ascentFUnit, descentFUnit;
  final List<NativeShapedGlyph> glyphs;
}

/// Shared engine contract for Increment C.5 (Linux FFI) and
/// Increment C.6 (Web/WASM). Implementations must actually execute
/// OpenType shaping; they must not silently fall back to the C.4
/// cmap+metrics path.
abstract class OpenTypeEngine {
  NativeShapeResult shape({
    required List<({Uint8List bytes, String fontRef, bool licensedForFallback})>
    fonts,
    required String text,
    required String script,
    required String language,
    required String direction,
    required double fontSizePx,
  });
}
