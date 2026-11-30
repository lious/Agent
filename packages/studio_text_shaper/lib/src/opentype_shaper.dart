import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:studio_contracts/studio_contracts.dart';

import 'font_loader.dart';
import 'opentype_engine_api.dart';
import 'opentype_engine_loader.dart'
    if (dart.library.io) 'opentype_engine_loader_io.dart'
    if (dart.library.js_interop) 'opentype_engine_loader_web.dart';
import 'shaper.dart';
import 'types.dart';

enum TextDirectionHint { ltr, rtl, auto }

/// Inputs for the C.5 FreeType + HarfBuzz + FriBidi path. [base] keeps
/// the C.4 style, fontRef/hash, and safeArea fields.
final class OpenTypeShapeRequest {
  const OpenTypeShapeRequest({
    required this.base,
    this.script = 'auto',
    this.language = 'auto',
    this.direction = TextDirectionHint.auto,
  });

  final ShapeRequest base;
  final String script, language;
  final TextDirectionHint direction;
}

/// OpenType extras around the shared [ShapedText] / TextNode contract.
final class OpenTypeShapedText {
  const OpenTypeShapedText({
    required this.shaped,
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
  });

  final ShapedText shaped;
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
      paragraphRtl;

  /// Determinism is claimed only for the same text, style, font bytes,
  /// script/language/direction, and the same recorded engine versions.
  /// It is not a claim of bit-identical GPU raster across devices or of
  /// lossless arbitrary ASS effects.
  String get determinismBound =>
      'same-text-style-font-bytes-script-language-direction-and-engine';
}

/// Font registry that retains the registered bytes for the native engine.
/// Wraps the C.4 [FontRegistry] because that type is a final class.
final class OpenTypeFontRegistry {
  final FontRegistry inner = FontRegistry();
  final Map<String, Uint8List> _bytes = {};

  void register(FontRecord record) {
    inner.register(record);
    _bytes[fontHashOf(record.bytes)] = Uint8List.fromList(record.bytes);
  }

  LoadedFont resolve({String? fontRef, String? fontHash}) =>
      inner.resolve(fontRef: fontRef, fontHash: fontHash);

  List<LoadedFont> get licensedFallbacks => inner.licensedFallbacks;

  Uint8List bytesFor(LoadedFont font) {
    final stored = _bytes[font.fontHash];
    if (stored == null) {
      throw const StudioException('FONT_NOT_REGISTERED', 'fontHash');
    }
    return stored;
  }
}

/// Shared OpenType shaper. FriBidi itemizes bidirectional runs, HarfBuzz
/// executes GSUB/GPOS (ligatures, kern, marks), and FreeType loads the
/// face used as the HarfBuzz font-functions backend. Outline flattening
/// and SDF generation stay on the font/raster side, not in HarfBuzz.
final class OpenTypeTextShaper {
  OpenTypeTextShaper(this.registry, {OpenTypeEngine? engine})
    : _injectedEngine = engine;

  final OpenTypeFontRegistry registry;
  final OpenTypeEngine? _injectedEngine;

  bool get deterministicShapingClaimed => true;
  bool get sourceIntervalCropOpened => false;
  bool get burnInOpened => false;
  bool get ffmpegDrawtextUsed => false;

  /// Defaults to the Linux native engine on the VM and to the Web/WASM
  /// engine on the web. Tests can inject either backend explicitly.
  OpenTypeEngine get engine => _injectedEngine ?? defaultOpenTypeEngine();

  OpenTypeShapedText shape(OpenTypeShapeRequest request) {
    final base = request.base;
    if (base.platformSystemFontDefault) {
      throw const StudioException('SYSTEM_FONT_DEFAULT_FORBIDDEN', 'font');
    }
    requireId(base.cueId);
    base.style.validate();
    final primary = registry.resolve(
      fontRef: base.style.fontRef,
      fontHash: base.style.fontHash,
    );
    final faces = <LoadedFont>[primary];
    for (final fallback in registry.licensedFallbacks) {
      if (fallback.fontHash == primary.fontHash) continue;
      faces.add(fallback);
    }
    final fontArgs = [
      for (final font in faces)
        (
          bytes: registry.bytesFor(font),
          fontRef: font.fontRef,
          licensedForFallback: font.licensedForFallback,
        ),
    ];

    final lines = _splitLines(base.text);
    final placed = <_PlacedOt>[];
    NativeShapeResult? snapshot;
    var ligature = false;
    var bidi = false;
    var gpos = false;
    var gsub = false;
    var paragraphRtl = false;
    var colorColr = primary.colorFontForms.colr;
    var colorSbix = primary.colorFontForms.sbix;
    var colorCbdt = primary.colorFontForms.cbdt;
    var colorSvg = primary.colorFontForms.svg;
    final lineAdvance = base.style.lineHeight * base.style.fontSizePx;

    if (lines.isEmpty) {
      snapshot = engine.shape(
        fonts: fontArgs,
        text: '',
        script: request.script,
        language: request.language,
        direction: request.direction.name,
        fontSizePx: base.style.fontSizePx,
      );
    }
    for (var li = 0; li < lines.length; li++) {
      final native = engine.shape(
        fonts: fontArgs,
        text: lines[li],
        script: request.script,
        language: request.language,
        direction: request.direction.name,
        fontSizePx: base.style.fontSizePx,
      );
      snapshot = native;
      ligature = ligature || native.ligatureApplied;
      bidi = bidi || native.bidiReordered;
      gpos = gpos || native.gposExecuted;
      gsub = gsub || native.gsubExecuted;
      if (li == 0) paragraphRtl = native.paragraphRtl;
      colorColr = colorColr || native.colorColr;
      colorSbix = colorSbix || native.colorSbix;
      colorCbdt = colorCbdt || native.colorCbdt;
      colorSvg = colorSvg || native.colorSvg;
      placed.addAll(
        _layoutLine(
          native: native,
          faces: faces,
          style: base.style,
          lineIndex: li,
          lineAdvance: lineAdvance,
        ),
      );
    }
    if (snapshot == null) {
      throw const StudioException('ENGINE_BACKEND_UNAVAILABLE', 'native');
    }
    return _assemble(
      request: request,
      primary: primary,
      faces: faces,
      placed: placed,
      native: snapshot,
      ligature: ligature,
      bidi: bidi,
      gpos: gpos,
      gsub: gsub,
      paragraphRtl: paragraphRtl,
      color: ColorFontForms(
        colr: colorColr,
        sbix: colorSbix,
        cbdt: colorCbdt,
        svg: colorSvg,
      ),
    );
  }
}

List<String> _splitLines(String text) {
  if (text.isEmpty) return const [''];
  return text.split(RegExp(r'\r\n|\n|\r'));
}

final class _PlacedOt {
  const _PlacedOt(this.glyph, this.font, this.x, this.y);

  final NativeShapedGlyph glyph;
  final LoadedFont font;
  final double x, y;
}

List<_PlacedOt> _layoutLine({
  required NativeShapeResult native,
  required List<LoadedFont> faces,
  required TextStyleParams style,
  required int lineIndex,
  required double lineAdvance,
}) {
  final box = style.layoutRect;
  final width = box[2] - box[0];
  final glyphs = native.glyphs;
  var content = 0.0;
  for (var i = 0; i < glyphs.length; i++) {
    content += glyphs[i].xAdvance;
    if (i < glyphs.length - 1) content += style.letterSpacing;
  }
  var x = box[0];
  if (style.alignment == TextAlignment.center) {
    x = box[0] + (width - content) / 2;
  } else if (style.alignment == TextAlignment.right) {
    x = box[2] - content;
  }
  final scale =
      style.fontSizePx / (native.unitsPerEm == 0 ? 1000 : native.unitsPerEm);
  final ascentPx = native.ascentFUnit * scale;
  final y = box[1] + ascentPx + lineIndex * lineAdvance;
  final placed = <_PlacedOt>[];
  for (var i = 0; i < glyphs.length; i++) {
    final g = glyphs[i];
    final font = (g.fontIndex >= 0 && g.fontIndex < faces.length)
        ? faces[g.fontIndex]
        : faces.first;
    placed.add(_PlacedOt(g, font, x + g.xOffset, y - g.yOffset));
    x += g.xAdvance;
    if (i < glyphs.length - 1) x += style.letterSpacing;
  }
  return placed;
}

OpenTypeShapedText _assemble({
  required OpenTypeShapeRequest request,
  required LoadedFont primary,
  required List<LoadedFont> faces,
  required List<_PlacedOt> placed,
  required NativeShapeResult native,
  required bool ligature,
  required bool bidi,
  required bool gpos,
  required bool gsub,
  required bool paragraphRtl,
  required ColorFontForms color,
}) {
  final style = request.base.style;
  final fallbackUses = <FallbackUse>[];
  final uncovered = <UncoveredGlyph>[];
  for (final item in placed) {
    if (item.glyph.fromFallback) {
      fallbackUses.add(
        FallbackUse(
          codePoint: item.glyph.codePoint,
          cluster: item.glyph.cluster,
          requestedFontRef: primary.fontRef,
          requestedFontHash: primary.fontHash,
          usedFontRef: item.font.fontRef,
          usedFontHash: item.font.fontHash,
        ),
      );
    }
    if (item.glyph.uncovered) {
      uncovered.add(
        UncoveredGlyph(
          codePoint: item.glyph.codePoint,
          cluster: item.glyph.cluster,
          requestedFontRef: primary.fontRef,
          requestedFontHash: primary.fontHash,
        ),
      );
    }
  }
  final runs = _runs(placed);
  final ink = _ink(placed, style.layoutRect, native, style);
  final overflow =
      ink[0] < style.layoutRect[0] - 1e-6 ||
      ink[1] < style.layoutRect[1] - 1e-6 ||
      ink[2] > style.layoutRect[2] + 1e-6 ||
      ink[3] > style.layoutRect[3] + 1e-6;
  var safeChecked = false;
  var inside = true;
  final insets = request.base.safeAreaInsets;
  if (insets != null) {
    final width = request.base.canvasWidth;
    final height = request.base.canvasHeight;
    if (width == null ||
        height == null ||
        !width.isFinite ||
        !height.isFinite ||
        width <= 0 ||
        height <= 0) {
      throw const StudioException('LAYOUT_RECT_INVALID', 'canvas');
    }
    _admitSafeAreaOt(
      insets: insets,
      layoutPx: style.layoutRect,
      inkPx: ink,
      canvasWidth: width,
      canvasHeight: height,
    );
    safeChecked = true;
    inside = true;
  }
  final hash = glyphRunHashV2(
    text: request.base.text,
    style: style,
    runs: runs,
    engineId: native.engineId,
    script: native.scriptTag,
    language: native.languageTag,
    direction: native.direction,
  );
  final shaped = ShapedText(
    cueId: request.base.cueId,
    glyphRunHash: hash,
    runs: runs,
    fallbackUses: List.unmodifiable(fallbackUses),
    uncoveredGlyphs: List.unmodifiable(uncovered),
    layoutRect: List.unmodifiable(style.layoutRect),
    inkBounds: ink,
    stayedInsideSafeArea: inside,
    safeAreaChecked: safeChecked,
    layoutOverflow: overflow,
    complexScriptReported:
        bidi || placed.any((g) => _complex(g.glyph.codePoint)),
    openTypeLayoutTablesPresent: gsub || gpos,
    colorFontFormsPresent: color.present,
    style: style,
    deterministicShapingClaimed: true,
    sourceIntervalCropOpened: false,
    burnInOpened: false,
    ffmpegDrawtextUsed: false,
  );
  return OpenTypeShapedText(
    shaped: shaped,
    engineId: native.engineId,
    freetypeVersion: native.freetypeVersion,
    harfbuzzVersion: native.harfbuzzVersion,
    fribidiVersion: native.fribidiVersion,
    scriptTag: native.scriptTag,
    languageTag: native.languageTag,
    direction: native.direction,
    gsubExecuted: gsub,
    gposExecuted: gpos,
    ligatureApplied: ligature,
    bidiReordered: bidi,
    paragraphRtl: paragraphRtl,
  );
}

bool _complex(int cp) {
  return (cp >= 0x0590 && cp <= 0x08FF) ||
      (cp >= 0xFB1D && cp <= 0xFB4F) ||
      (cp >= 0x0900 && cp <= 0x0DFF);
}

List<GlyphRun> _runs(List<_PlacedOt> placed) {
  final runs = <GlyphRun>[];
  final current = <GlyphPlacement>[];
  String? ref, hash;
  void flush() {
    if (current.isEmpty) return;
    runs.add(
      GlyphRun(
        fontRef: ref!,
        fontHash: hash!,
        glyphs: List.unmodifiable(current),
      ),
    );
    current.clear();
  }

  for (final item in placed) {
    if (ref != item.font.fontRef || hash != item.font.fontHash) {
      flush();
      ref = item.font.fontRef;
      hash = item.font.fontHash;
    }
    current.add(
      GlyphPlacement(
        glyphId: item.glyph.glyphId,
        cluster: item.glyph.cluster,
        codePoint: item.glyph.codePoint,
        fontRef: item.font.fontRef,
        fontHash: item.font.fontHash,
        x: item.x,
        y: item.y,
        xAdvance: item.glyph.xAdvance,
        yAdvance: item.glyph.yAdvance,
        xOffset: item.glyph.xOffset,
        yOffset: item.glyph.yOffset,
        fromFallback: item.glyph.fromFallback,
        uncovered: item.glyph.uncovered,
      ),
    );
  }
  flush();
  return List.unmodifiable(runs);
}

List<double> _ink(
  List<_PlacedOt> placed,
  List<double> layout,
  NativeShapeResult native,
  TextStyleParams style,
) {
  if (placed.isEmpty) {
    return [layout[0], layout[1], layout[0], layout[1]];
  }
  final scale =
      style.fontSizePx / (native.unitsPerEm == 0 ? 1000 : native.unitsPerEm);
  var minX = double.infinity, minY = double.infinity;
  var maxX = -double.infinity, maxY = -double.infinity;
  for (final item in placed) {
    final top = item.y - native.ascentFUnit * scale;
    final bottom = item.y - native.descentFUnit * scale;
    minX = minX < item.x ? minX : item.x;
    minY = minY < top ? minY : top;
    final right = item.x + item.glyph.xAdvance;
    maxX = maxX > right ? maxX : right;
    maxY = maxY > bottom ? maxY : bottom;
  }
  return [minX, minY, maxX, maxY];
}

String glyphRunHashV2({
  required String text,
  required TextStyleParams style,
  required List<GlyphRun> runs,
  required String engineId,
  required String script,
  required String language,
  required String direction,
}) {
  int q(double v) => (v * 64).round();
  final payload = [
    'studio.glyphRun.v2',
    engineId,
    script,
    language,
    direction,
    text,
    style.fontSizePx,
    style.lineHeight,
    style.letterSpacing,
    style.alignment.name,
    [for (final v in style.layoutRect) q(v)],
    [
      for (final run in runs)
        [
          run.fontHash,
          [
            for (final g in run.glyphs)
              [
                g.glyphId,
                g.cluster,
                g.codePoint,
                q(g.x),
                q(g.y),
                q(g.xAdvance),
                q(g.yAdvance),
                q(g.xOffset),
                q(g.yOffset),
                g.fromFallback,
                g.uncovered,
              ],
          ],
        ],
    ],
  ];
  return 'sha256:${sha256.convert(utf8.encode(jsonEncode(payload)))}';
}

void _admitSafeAreaOt({
  required List<double> insets,
  required List<double> layoutPx,
  required List<double> inkPx,
  required double canvasWidth,
  required double canvasHeight,
}) {
  if (insets.length != 4 ||
      insets.any((v) => !v.isFinite || v < 0 || v > 1) ||
      insets[0] + insets[2] >= 1 ||
      insets[1] + insets[3] >= 1) {
    throw const StudioException('SAFE_AREA_INVALID', 'caption');
  }
  List<double> norm(List<double> px) => [
    px[0] / canvasWidth,
    px[1] / canvasHeight,
    px[2] / canvasWidth,
    px[3] / canvasHeight,
  ];
  bool inside(List<double> box) {
    final innerLeft = insets[0];
    final innerTop = insets[1];
    final innerRight = 1 - insets[2];
    final innerBottom = 1 - insets[3];
    return box[0] + 1e-9 >= innerLeft &&
        box[1] + 1e-9 >= innerTop &&
        box[2] - 1e-9 <= innerRight &&
        box[3] - 1e-9 <= innerBottom;
  }

  final layoutN = norm(layoutPx);
  if (layoutN[0] >= layoutN[2] || layoutN[1] >= layoutN[3]) {
    throw const StudioException('LAYOUT_RECT_INVALID', 'layoutRect');
  }
  if (!inside(layoutN) || !inside(norm(inkPx))) {
    throw const StudioException('SAFE_AREA_VIOLATION', 'caption');
  }
}
