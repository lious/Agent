import 'dart:io';
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_text_shaper/studio_text_shaper.dart';
import 'package:test/test.dart';

/// Increment C.4 official I-010 leftover: shared text shaping produces
/// glyph runs from an explicit fontRef / font hash, reports licensed
/// fallback for missing glyphs, dodges safeArea, and yields a
/// TextNode(cueId, glyphRunHash) shared by preview and export.
///
/// This is not a wrapper around Increment 2.94 / 2.95 DEV-PURE
/// admissions, does not rewrite those frozen tests or evidence hashes,
/// does not open source-interval crop or MP4/preview burn-in, does not
/// assemble FFmpeg drawtext, and does not claim deterministic OpenType
/// shaping or lossless ASS effect roundtrip. I-010 stays partial.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

Uint8List fixture(String name) {
  final candidates = [
    'packages/studio_text_shaper/test/fixtures/$name',
    'test/fixtures/$name',
  ];
  for (final path in candidates) {
    final file = File(path);
    if (file.existsSync()) return file.readAsBytesSync();
  }
  throw StateError('missing fixture $name (cwd=${Directory.current.path})');
}

TextStyleParams style({
  String? fontRef = 'font:test-latin-primary',
  String? fontHash,
  double fontSizePx = 50,
  double strokePx = 0,
  double lineHeight = 1.2,
  double letterSpacing = 0,
  TextAlignment alignment = TextAlignment.left,
  List<double> layoutRect = const [40, 40, 360, 200],
  List<double> fillRGBA = const [1, 1, 1, 1],
  TextShadow? shadow,
}) {
  return TextStyleParams(
    fontRef: fontRef,
    fontHash: fontHash,
    fontSizePx: fontSizePx,
    fillRGBA: fillRGBA,
    strokePx: strokePx,
    shadow: shadow ??
        const TextShadow(
          offsetX: 0,
          offsetY: 2,
          blurPx: 0,
          rgba: [0, 0, 0, 1],
        ),
    lineHeight: lineHeight,
    letterSpacing: letterSpacing,
    alignment: alignment,
    layoutRect: layoutRect,
  );
}

FontRegistry registry({
  bool includeFallback = true,
  bool fallbackLicensed = true,
  bool includeUnlicensed = true,
  bool includeColr = false,
}) {
  final fonts = FontRegistry();
  fonts.register(
    FontRecord(
      fontRef: 'font:test-latin-primary',
      bytes: fixture('latin_primary.ttf'),
    ),
  );
  if (includeFallback) {
    fonts.register(
      FontRecord(
        fontRef: 'font:test-cjk-fallback',
        bytes: fixture('fallback_cjk.ttf'),
        licensedForFallback: fallbackLicensed,
      ),
    );
  }
  if (includeUnlicensed) {
    fonts.register(
      FontRecord(
        fontRef: 'font:test-unlicensed-extra',
        bytes: fixture('unlicensed_extra.ttf'),
        licensedForFallback: false,
      ),
    );
  }
  if (includeColr) {
    fonts.register(
      FontRecord(
        fontRef: 'font:test-colr-marker',
        bytes: fixture('colr_marker.ttf'),
      ),
    );
  }
  return fonts;
}

void main() {
  test('explicit fontRef or font hash is required; a platform system default is refused', () {
    final shaper = SharedTextShaper(registry());
    expect(
      () => shaper.shape(
        ShapeRequest(
          cueId: 'cue:system',
          text: 'A',
          style: style(),
          platformSystemFontDefault: true,
        ),
      ),
      code('SYSTEM_FONT_DEFAULT_FORBIDDEN'),
    );
    expect(
      () => shaper.shape(
        ShapeRequest(
          cueId: 'cue:missing-font',
          text: 'A',
          style: style(fontRef: null, fontHash: null),
        ),
      ),
      code('FONT_REF_REQUIRED'),
    );
  });

  test('font hash is the sha256 of the registered bytes and a mismatch is refused', () {
    final bytes = fixture('latin_primary.ttf');
    final hash = fontHashOf(bytes);
    expect(hash, matches(r'^sha256:[0-9a-f]{64}$'));
    final fonts = FontRegistry();
    expect(
      () => fonts.register(
        FontRecord(
          fontRef: 'font:test-latin-primary',
          bytes: bytes,
          fontHash: 'sha256:0000000000000000000000000000000000000000000000000000000000000000',
        ),
      ),
      code('FONT_HASH_MISMATCH'),
    );
    fonts.register(
      FontRecord(
        fontRef: 'font:test-latin-primary',
        bytes: bytes,
        fontHash: hash,
      ),
    );
    final loaded = fonts.resolve(fontHash: hash);
    expect(loaded.fontRef, 'font:test-latin-primary');
    expect(loaded.fontHash, hash);
    final shaped = SharedTextShaper(fonts).shape(
      ShapeRequest(
        cueId: 'cue:hash',
        text: 'A',
        style: style(fontRef: 'font:test-latin-primary', fontHash: hash),
      ),
    );
    expect(shaped.runs.single.fontHash, hash);
  });

  test('shaping first produces glyph runs with ids and advances from the explicit face', () {
    final fonts = registry();
    final primary = fonts.resolve(fontRef: 'font:test-latin-primary');
    final shaped = SharedTextShaper(fonts).shape(
      ShapeRequest(cueId: 'cue:ab', text: 'AB', style: style()),
    );
    final glyphs = shaped.allGlyphs;
    expect(glyphs, hasLength(2));
    expect(glyphs[0].glyphId, primary.glyphFor(0x41));
    expect(glyphs[1].glyphId, primary.glyphFor(0x42));
    expect(glyphs[0].fontRef, 'font:test-latin-primary');
    expect(glyphs[0].fromFallback, isFalse);
    expect(glyphs[0].uncovered, isFalse);
    final scale = 50 / primary.unitsPerEm;
    expect(glyphs[0].xAdvance, closeTo(primary.advanceFUnit(glyphs[0].glyphId) * scale, 1e-9));
    expect(glyphs[1].x, closeTo(glyphs[0].x + glyphs[0].xAdvance, 1e-9));
    expect(shaped.style.fillRGBA, [1, 1, 1, 1]);
    expect(shaped.style.strokePx, 0);
    expect(shaped.style.shadow.blurPx, 0);
    expect(shaped.style.fontSizePx, 50);
    expect(shaped.style.lineHeight, 1.2);
    expect(shaped.style.letterSpacing, 0);
    expect(shaped.style.alignment, TextAlignment.left);
    expect(shaped.style.layoutRect, [40, 40, 360, 200]);
  });

  test('a missing glyph takes a licensed fallback and is reported; coverage is not invented', () {
    final fonts = registry();
    final fallback = fonts.resolve(fontRef: 'font:test-cjk-fallback');
    final shaped = SharedTextShaper(fonts).shape(
      ShapeRequest(cueId: 'cue:mixed', text: 'A中B', style: style()),
    );
    expect(shaped.allGlyphs, hasLength(3));
    expect(shaped.fallbackUses, hasLength(1));
    expect(shaped.fallbackUses.single.codePoint, 0x4E2D);
    expect(shaped.fallbackUses.single.requestedFontRef, 'font:test-latin-primary');
    expect(shaped.fallbackUses.single.usedFontRef, 'font:test-cjk-fallback');
    expect(shaped.allGlyphs[1].fromFallback, isTrue);
    expect(shaped.allGlyphs[1].glyphId, fallback.glyphFor(0x4E2D));
    expect(shaped.allGlyphs[1].fontHash, fallback.fontHash);
    expect(shaped.uncoveredGlyphs, isEmpty);
    expect(shaped.runs, hasLength(3));
  });

  test('an unlicensed face is not used as fallback; uncovered glyphs are reported and not dropped', () {
    final fonts = registry(includeFallback: false, includeUnlicensed: true);
    final shaped = SharedTextShaper(fonts).shape(
      ShapeRequest(cueId: 'cue:uncovered', text: 'AZ', style: style()),
    );
    expect(shaped.allGlyphs, hasLength(2));
    expect(shaped.allGlyphs[0].codePoint, 0x41);
    expect(shaped.allGlyphs[0].uncovered, isFalse);
    expect(shaped.allGlyphs[1].codePoint, 0x5A);
    expect(shaped.allGlyphs[1].uncovered, isTrue);
    expect(shaped.allGlyphs[1].glyphId, 0);
    expect(shaped.allGlyphs[1].fromFallback, isFalse);
    expect(shaped.uncoveredGlyphs, hasLength(1));
    expect(shaped.uncoveredGlyphs.single.codePoint, 0x5A);
    expect(shaped.fallbackUses, isEmpty);
  });

  test('letter spacing, line height, alignment, and the layout box are applied', () {
    final fonts = registry();
    final shaper = SharedTextShaper(fonts);
    final box = [40.0, 40.0, 360.0, 240.0];
    final tight = shaper.shape(
      ShapeRequest(
        cueId: 'cue:track',
        text: 'AB',
        style: style(letterSpacing: 10, layoutRect: box),
      ),
    );
    final plain = shaper.shape(
      ShapeRequest(
        cueId: 'cue:plain',
        text: 'AB',
        style: style(layoutRect: box),
      ),
    );
    expect(
      tight.allGlyphs[1].x - (tight.allGlyphs[0].x + tight.allGlyphs[0].xAdvance),
      closeTo(10, 1e-9),
    );
    expect(plain.allGlyphs[1].x, lessThan(tight.allGlyphs[1].x));

    final tall = shaper.shape(
      ShapeRequest(
        cueId: 'cue:wrap',
        text: 'A\nB',
        style: style(lineHeight: 2, layoutRect: box),
      ),
    );
    final short = shaper.shape(
      ShapeRequest(
        cueId: 'cue:wrap-short',
        text: 'A\nB',
        style: style(lineHeight: 1, layoutRect: box),
      ),
    );
    expect(tall.allGlyphs[1].y - tall.allGlyphs[0].y, closeTo(100, 1e-9));
    expect(short.allGlyphs[1].y - short.allGlyphs[0].y, closeTo(50, 1e-9));

    final left = shaper.shape(
      ShapeRequest(cueId: 'cue:left', text: 'A', style: style(layoutRect: box)),
    );
    final right = shaper.shape(
      ShapeRequest(
        cueId: 'cue:right',
        text: 'A',
        style: style(alignment: TextAlignment.right, layoutRect: box),
      ),
    );
    final center = shaper.shape(
      ShapeRequest(
        cueId: 'cue:center',
        text: 'A',
        style: style(alignment: TextAlignment.center, layoutRect: box),
      ),
    );
    expect(left.allGlyphs.single.x, closeTo(40, 1e-9));
    expect(right.allGlyphs.single.x + right.allGlyphs.single.xAdvance, closeTo(360, 1e-6));
    expect(center.allGlyphs.single.x, greaterThan(left.allGlyphs.single.x));
    expect(center.allGlyphs.single.x, lessThan(right.allGlyphs.single.x));
  });

  test('captions dodge safeArea; a layout or ink that enters the margin is refused', () {
    final shaper = SharedTextShaper(registry());
    final ok = shaper.shape(
      ShapeRequest(
        cueId: 'cue:safe',
        text: 'A',
        style: style(layoutRect: const [100, 400, 860, 500]),
        safeAreaInsets: const [0.05, 0.05, 0.05, 0.05],
        canvasWidth: 1000,
        canvasHeight: 1000,
      ),
    );
    expect(ok.safeAreaChecked, isTrue);
    expect(ok.stayedInsideSafeArea, isTrue);
    expect(
      () => shaper.shape(
        ShapeRequest(
          cueId: 'cue:unsafe',
          text: 'A',
          style: style(layoutRect: const [0, 400, 200, 500]),
          safeAreaInsets: const [0.05, 0.05, 0.05, 0.05],
          canvasWidth: 1000,
          canvasHeight: 1000,
        ),
      ),
      code('SAFE_AREA_VIOLATION'),
    );
    expect(
      () => shaper.shape(
        ShapeRequest(
          cueId: 'cue:bad-insets',
          text: 'A',
          style: style(),
          safeAreaInsets: const [0.5, 0, 0.5, 0],
          canvasWidth: 1000,
          canvasHeight: 1000,
        ),
      ),
      code('SAFE_AREA_INVALID'),
    );
  });

  test('TextNode uses cueId and glyphRunHash; the hash is stable for the same inputs', () {
    final shaper = SharedTextShaper(registry());
    final a = shaper.shape(
      ShapeRequest(cueId: 'cue:stable', text: 'AB', style: style()),
    );
    final b = shaper.shape(
      ShapeRequest(cueId: 'cue:other', text: 'AB', style: style()),
    );
    expect(a.glyphRunHash, matches(r'^sha256:[0-9a-f]{64}$'));
    expect(a.glyphRunHash, b.glyphRunHash);
    expect(a.cueId, 'cue:stable');
    expect(b.cueId, 'cue:other');
    final different = shaper.shape(
      ShapeRequest(cueId: 'cue:diff', text: 'BA', style: style()),
    );
    expect(different.glyphRunHash, isNot(a.glyphRunHash));
    final graph = SharedTextGraph();
    final preview = graph.nodeFor(a, RenderTarget.preview);
    final export = graph.nodeFor(a, RenderTarget.export);
    expect(preview.cueId, 'cue:stable');
    expect(preview.glyphRunHash, a.glyphRunHash);
    expect(export.fields, preview.fields);
  });

  test('preview and export share the same TextNode; FFmpeg drawtext assembly is refused', () {
    final shaped = SharedTextShaper(registry()).shape(
      ShapeRequest(cueId: 'cue:graph', text: 'AB', style: style()),
    );
    final graph = SharedTextGraph();
    final preview = graph.nodeFor(shaped, RenderTarget.preview);
    final export = graph.exportWithoutDrawtext(shaped: shaped);
    expect(export.cueId, preview.cueId);
    expect(export.glyphRunHash, preview.glyphRunHash);
    expect(graph.ffmpegDrawtextUsed, isFalse);
    expect(shaped.ffmpegDrawtextUsed, isFalse);
    expect(
      () => graph.exportWithoutDrawtext(
        shaped: shaped,
        assembleFfmpegDrawtext: true,
      ),
      code('FFMPEG_DRAWTEXT_FORBIDDEN'),
    );
  });

  test('color-font tables are reported as COLR, sbix, CBDT, or SVG, not invented product names', () {
    final fonts = registry(includeColr: true);
    final colr = fonts.resolve(fontRef: 'font:test-colr-marker');
    expect(colr.colorFontForms.colr, isTrue);
    expect(colr.colorFontForms.tags, ['COLR']);
    expect(colr.colorFontForms.sbix, isFalse);
    expect(colr.colorFontForms.cbdt, isFalse);
    expect(colr.colorFontForms.svg, isFalse);
    final primary = fonts.resolve(fontRef: 'font:test-latin-primary');
    expect(primary.colorFontForms.present, isFalse);
    final shaped = SharedTextShaper(fonts).shape(
      ShapeRequest(
        cueId: 'cue:colr',
        text: 'C',
        style: style(fontRef: 'font:test-colr-marker'),
      ),
    );
    expect(shaped.colorFontFormsPresent, isTrue);
  });

  test('CPU scanline even-odd and non-zero winding differ on overlapping contours', () {
    final font = registry().resolve(fontRef: 'font:test-latin-primary');
    final xGid = font.glyphFor(0x58)!;
    const raster = GlyphRasterizer();
    final evenOdd = raster.rasterize(
      font: font,
      glyphId: xGid,
      pixelSize: 200,
      fillRule: FillRule.evenOdd,
    );
    final nonZero = raster.rasterize(
      font: font,
      glyphId: xGid,
      pixelSize: 200,
      fillRule: FillRule.nonZero,
    );
    expect(evenOdd.width, nonZero.width);
    expect(evenOdd.height, nonZero.height);
    var evenOn = 0, nonOn = 0, same = 0, differ = 0;
    for (var i = 0; i < evenOdd.coverage.length; i++) {
      final e = evenOdd.coverage[i] > 0;
      final n = nonZero.coverage[i] > 0;
      if (e) evenOn += 1;
      if (n) nonOn += 1;
      if (e == n) {
        same += 1;
      } else {
        differ += 1;
      }
    }
    expect(evenOn, greaterThan(0));
    expect(nonOn, greaterThan(evenOn));
    expect(differ, greaterThan(0));
    expect(same, greaterThan(0));
  });

  test('composite glyphs and quadratic flattening belong to font loading and rasterization', () {
    final font = registry().resolve(fontRef: 'font:test-latin-primary');
    final h = font.outline(font.glyphFor(0x48)!)!;
    expect(h.composite, isTrue);
    expect(h.contours, hasLength(2));
    final q = font.outline(font.glyphFor(0x51)!)!;
    expect(q.composite, isFalse);
    expect(q.contours.single.points.any((p) => !p.onCurve), isTrue);
    final flat = flattenOutline(q, flatness: 0.5);
    expect(flat.single.length, greaterThan(q.contours.single.points.length));
    const raster = GlyphRasterizer();
    final image = raster.rasterize(
      font: font,
      glyphId: font.glyphFor(0x51)!,
      pixelSize: 80,
      fillRule: FillRule.nonZero,
    );
    expect(image.usedFlattenedCurves, isTrue);
    expect(image.composite, isFalse);
    expect(image.coverage.any((v) => v > 0), isTrue);
    final stems = raster.rasterize(
      font: font,
      glyphId: font.glyphFor(0x48)!,
      pixelSize: 80,
      fillRule: FillRule.nonZero,
    );
    expect(stems.composite, isTrue);
    expect(stems.coverage.any((v) => v > 0), isTrue);
  });

  test('source-interval crop, burn-in, and deterministic OpenType shaping stay closed', () {
    final shaper = SharedTextShaper(registry());
    final shaped = shaper.shape(
      ShapeRequest(cueId: 'cue:closed', text: 'AB', style: style()),
    );
    expect(shaper.deterministicShapingClaimed, isFalse);
    expect(shaped.deterministicShapingClaimed, isFalse);
    expect(shaper.sourceIntervalCropOpened, isFalse);
    expect(shaped.sourceIntervalCropOpened, isFalse);
    expect(shaper.burnInOpened, isFalse);
    expect(shaped.burnInOpened, isFalse);
    expect(shaper.ffmpegDrawtextUsed, isFalse);
    expect(shaper.i010SidecarRequalified, isFalse);
    expect(shaper.fontFallbackPolicyRequalified, isFalse);
    expect(shaper.captionSafeAreaAdmissionRewritten, isFalse);
    expect(shaper.systemFontAdmissionRewritten, isFalse);
    // RTL is reported, not silently claimed as a finished bidi engine.
    final rtl = shaper.shape(
      ShapeRequest(cueId: 'cue:rtl', text: 'שלום', style: style()),
    );
    expect(rtl.complexScriptReported, isTrue);
    expect(rtl.uncoveredGlyphs, isNotEmpty);
    expect(rtl.deterministicShapingClaimed, isFalse);
  });
}
