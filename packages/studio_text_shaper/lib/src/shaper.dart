import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:studio_contracts/studio_contracts.dart';

import 'font_loader.dart';
import 'types.dart';

final class ShapeRequest {
  const ShapeRequest({
    required this.cueId,
    required this.text,
    required this.style,
    this.platformSystemFontDefault = false,
    this.safeAreaInsets,
    this.canvasWidth,
    this.canvasHeight,
  });

  final String cueId, text;
  final TextStyleParams style;
  final bool platformSystemFontDefault;
  final List<double>? safeAreaInsets;
  final double? canvasWidth, canvasHeight;
}

/// Shared cmap + metrics shaper. This produces glyph runs and reports
/// licensed fallback. It is not a HarfBuzz OpenType engine: GSUB/GPOS,
/// ligatures, and bidirectional reordering are detected or reported,
/// not executed, and deterministic shaping is not claimed.
final class SharedTextShaper {
  SharedTextShaper(this.registry);

  final FontRegistry registry;

  bool get deterministicShapingClaimed => false;
  bool get sourceIntervalCropOpened => false;
  bool get burnInOpened => false;
  bool get ffmpegDrawtextUsed => false;
  bool get i010SidecarRequalified => false;
  bool get fontFallbackPolicyRequalified => false;
  bool get captionSafeAreaAdmissionRewritten => false;
  bool get systemFontAdmissionRewritten => false;

  ShapedText shape(ShapeRequest request) {
    if (request.platformSystemFontDefault) {
      throw const StudioException('SYSTEM_FONT_DEFAULT_FORBIDDEN', 'font');
    }
    requireId(request.cueId);
    request.style.validate();
    final primary = registry.resolve(
      fontRef: request.style.fontRef,
      fontHash: request.style.fontHash,
    );
    final clusters = _clusters(request.text);
    final usedFonts = <LoadedFont>{primary};
    var complex = false;
    final fallbackUses = <FallbackUse>[];
    final uncovered = <UncoveredGlyph>[];
    final raw = <_RawGlyph>[];
    for (final cluster in clusters) {
      if (_complex(cluster.codePoint)) complex = true;
      if (cluster.codePoint == 0x000A || cluster.codePoint == 0x000D) {
        raw.add(
          _RawGlyph(
            glyphId: -1,
            cluster: cluster.cluster,
            codePoint: cluster.codePoint,
            font: primary,
            advance: 0,
            fromFallback: false,
            uncovered: false,
            breakLine: true,
          ),
        );
        continue;
      }
      final placed = _place(cluster, primary);
      if (placed.font != primary) usedFonts.add(placed.font);
      if (placed.fromFallback) {
        fallbackUses.add(
          FallbackUse(
            codePoint: cluster.codePoint,
            cluster: cluster.cluster,
            requestedFontRef: primary.fontRef,
            requestedFontHash: primary.fontHash,
            usedFontRef: placed.font.fontRef,
            usedFontHash: placed.font.fontHash,
          ),
        );
      }
      if (placed.uncovered) {
        uncovered.add(
          UncoveredGlyph(
            codePoint: cluster.codePoint,
            cluster: cluster.cluster,
            requestedFontRef: primary.fontRef,
            requestedFontHash: primary.fontHash,
          ),
        );
      }
      raw.add(placed);
    }
    final laid = _layout(raw, request.style, primary);
    final ink = _ink(laid, request.style.layoutRect);
    final overflow = ink[0] < request.style.layoutRect[0] - 1e-6 ||
        ink[1] < request.style.layoutRect[1] - 1e-6 ||
        ink[2] > request.style.layoutRect[2] + 1e-6 ||
        ink[3] > request.style.layoutRect[3] + 1e-6;
    var safeChecked = false;
    var inside = true;
    final insets = request.safeAreaInsets;
    if (insets != null) {
      final width = request.canvasWidth;
      final height = request.canvasHeight;
      if (width == null ||
          height == null ||
          !width.isFinite ||
          !height.isFinite ||
          width <= 0 ||
          height <= 0) {
        throw const StudioException('LAYOUT_RECT_INVALID', 'canvas');
      }
      _admitSafeArea(
        insets: insets,
        layoutPx: request.style.layoutRect,
        inkPx: ink,
        canvasWidth: width,
        canvasHeight: height,
      );
      safeChecked = true;
      inside = true;
    }
    final runs = _runs(laid);
    final openType = usedFonts.any((f) => f.hasGsub || f.hasGpos);
    final color = usedFonts.any((f) => f.colorFontForms.present);
    final hash = _glyphRunHash(
      text: request.text,
      style: request.style,
      runs: runs,
    );
    return ShapedText(
      cueId: request.cueId,
      glyphRunHash: hash,
      runs: runs,
      fallbackUses: List.unmodifiable(fallbackUses),
      uncoveredGlyphs: List.unmodifiable(uncovered),
      layoutRect: List.unmodifiable(request.style.layoutRect),
      inkBounds: ink,
      stayedInsideSafeArea: inside,
      safeAreaChecked: safeChecked,
      layoutOverflow: overflow,
      complexScriptReported: complex,
      openTypeLayoutTablesPresent: openType,
      colorFontFormsPresent: color,
      style: request.style,
      deterministicShapingClaimed: false,
      sourceIntervalCropOpened: false,
      burnInOpened: false,
      ffmpegDrawtextUsed: false,
    );
  }

  _RawGlyph _place(_Cluster cluster, LoadedFont primary) {
    final primaryGid = primary.glyphFor(cluster.codePoint);
    if (primaryGid != null) {
      return _RawGlyph(
        glyphId: primaryGid,
        cluster: cluster.cluster,
        codePoint: cluster.codePoint,
        font: primary,
        advance: primary.advanceFUnit(primaryGid),
        fromFallback: false,
        uncovered: false,
        breakLine: cluster.codePoint == 0x0020,
      );
    }
    for (final fallback in registry.licensedFallbacks) {
      if (fallback.fontHash == primary.fontHash) continue;
      final gid = fallback.glyphFor(cluster.codePoint);
      if (gid == null) continue;
      return _RawGlyph(
        glyphId: gid,
        cluster: cluster.cluster,
        codePoint: cluster.codePoint,
        font: fallback,
        advance: fallback.advanceFUnit(gid),
        fromFallback: true,
        uncovered: false,
        breakLine: false,
      );
    }
    // Keep a reported .notdef slot from the primary face. Do not invent
    // coverage from an unlicensed face, and do not drop the cluster.
    return _RawGlyph(
      glyphId: 0,
      cluster: cluster.cluster,
      codePoint: cluster.codePoint,
      font: primary,
      advance: primary.advanceFUnit(0),
      fromFallback: false,
      uncovered: true,
      breakLine: false,
    );
  }
}

final class _Cluster {
  const _Cluster(this.cluster, this.codePoint);
  final int cluster, codePoint;
}

List<_Cluster> _clusters(String text) {
  final out = <_Cluster>[];
  final units = text.codeUnits;
  var i = 0;
  while (i < units.length) {
    final unit = units[i];
    if (unit >= 0xD800 && unit <= 0xDBFF && i + 1 < units.length) {
      final low = units[i + 1];
      if (low >= 0xDC00 && low <= 0xDFFF) {
        out.add(_Cluster(i, 0x10000 + ((unit - 0xD800) << 10) + (low - 0xDC00)));
        i += 2;
        continue;
      }
    }
    out.add(_Cluster(i, unit));
    i += 1;
  }
  return out;
}

bool _complex(int cp) {
  return (cp >= 0x0590 && cp <= 0x08FF) ||
      (cp >= 0xFB1D && cp <= 0xFB4F) ||
      (cp >= 0x0600 && cp <= 0x06FF) ||
      (cp >= 0x0900 && cp <= 0x0DFF) ||
      (cp >= 0x1000 && cp <= 0x109F) ||
      (cp >= 0x1700 && cp <= 0x18AF) ||
      (cp >= 0xA800 && cp <= 0xA95F);
}

final class _RawGlyph {
  const _RawGlyph({
    required this.glyphId,
    required this.cluster,
    required this.codePoint,
    required this.font,
    required this.advance,
    required this.fromFallback,
    required this.uncovered,
    required this.breakLine,
  });

  final int glyphId, cluster, codePoint, advance;
  final LoadedFont font;
  final bool fromFallback, uncovered, breakLine;
}

final class _Placed {
  const _Placed(this.raw, this.x, this.y, this.xAdvancePx, this.scale);
  final _RawGlyph raw;
  final double x, y, xAdvancePx, scale;
}

List<_Placed> _layout(
  List<_RawGlyph> raw,
  TextStyleParams style,
  LoadedFont primary,
) {
  final box = style.layoutRect;
  final width = box[2] - box[0];
  final lines = <List<_RawGlyph>>[];
  var current = <_RawGlyph>[];
  var lineWidth = 0.0;

  double advancePx(_RawGlyph g) {
    if (g.glyphId < 0) return 0;
    return g.advance * (style.fontSizePx / g.font.unitsPerEm);
  }

  void pushLine() {
    lines.add(current);
    current = [];
    lineWidth = 0;
  }

  for (final glyph in raw) {
    if (glyph.glyphId < 0) {
      pushLine();
      continue;
    }
    final adv = advancePx(glyph);
    final tracking = current.isEmpty ? 0.0 : style.letterSpacing;
    final next = lineWidth + tracking + adv;
    if (current.isNotEmpty && next > width && !_allSpaces(current)) {
      while (current.isNotEmpty && current.last.codePoint == 0x0020) {
        current.removeLast();
      }
      pushLine();
      if (glyph.codePoint == 0x0020) continue;
      current.add(glyph);
      lineWidth = adv;
      continue;
    }
    current.add(glyph);
    lineWidth = current.length == 1 ? adv : next;
  }
  if (current.isNotEmpty) pushLine();
  if (lines.isEmpty) lines.add(const []);

  final lineAdvance = style.lineHeight * style.fontSizePx;
  final ascentPx = primary.ascent * (style.fontSizePx / primary.unitsPerEm);
  final placed = <_Placed>[];
  for (var li = 0; li < lines.length; li++) {
    final line = lines[li];
    final widths = [
      for (final g in line) advancePx(g),
    ];
    var content = 0.0;
    for (var i = 0; i < widths.length; i++) {
      content += widths[i];
      if (i < widths.length - 1) content += style.letterSpacing;
    }
    var extraGap = 0.0;
    final lastOfParagraph =
        li == lines.length - 1 || (li + 1 < lines.length && lines[li + 1].isEmpty);
    if (style.alignment == TextAlignment.justify &&
        !lastOfParagraph &&
        line.length > 1) {
      final slack = width - content;
      if (slack > 0) extraGap = slack / (line.length - 1);
    }
    var x = box[0];
    if (style.alignment == TextAlignment.center) {
      x = box[0] + (width - content) / 2;
    } else if (style.alignment == TextAlignment.right) {
      x = box[2] - content;
    }
    final y = box[1] + ascentPx + li * lineAdvance;
    for (var i = 0; i < line.length; i++) {
      final adv = widths[i];
      placed.add(_Placed(line[i], x, y, adv, style.fontSizePx / line[i].font.unitsPerEm));
      x += adv;
      if (i < line.length - 1) x += style.letterSpacing + extraGap;
    }
  }
  return placed;
}

bool _allSpaces(List<_RawGlyph> line) =>
    line.isNotEmpty && line.every((g) => g.codePoint == 0x0020);

List<double> _ink(List<_Placed> placed, List<double> layout) {
  if (placed.isEmpty) {
    return [layout[0], layout[1], layout[0], layout[1]];
  }
  var minX = double.infinity, minY = double.infinity;
  var maxX = -double.infinity, maxY = -double.infinity;
  for (final g in placed) {
    final top = g.y - g.raw.font.ascent * g.scale;
    final bottom = g.y - g.raw.font.descent * g.scale;
    minX = minX < g.x ? minX : g.x;
    minY = minY < top ? minY : top;
    final right = g.x + g.xAdvancePx;
    maxX = maxX > right ? maxX : right;
    maxY = maxY > bottom ? maxY : bottom;
  }
  return [minX, minY, maxX, maxY];
}

List<GlyphRun> _runs(List<_Placed> placed) {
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

  for (final g in placed) {
    if (ref != g.raw.font.fontRef || hash != g.raw.font.fontHash) {
      flush();
      ref = g.raw.font.fontRef;
      hash = g.raw.font.fontHash;
    }
    current.add(
      GlyphPlacement(
        glyphId: g.raw.glyphId,
        cluster: g.raw.cluster,
        codePoint: g.raw.codePoint,
        fontRef: g.raw.font.fontRef,
        fontHash: g.raw.font.fontHash,
        x: g.x,
        y: g.y,
        xAdvance: g.xAdvancePx,
        yAdvance: 0,
        xOffset: 0,
        yOffset: 0,
        fromFallback: g.raw.fromFallback,
        uncovered: g.raw.uncovered,
      ),
    );
  }
  flush();
  return List.unmodifiable(runs);
}

String _glyphRunHash({
  required String text,
  required TextStyleParams style,
  required List<GlyphRun> runs,
}) {
  int q(double v) => (v * 64).round();
  final payload = [
    'studio.glyphRun.v1',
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

void _admitSafeArea({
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
