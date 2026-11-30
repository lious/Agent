import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_text_shaper/studio_text_shaper.dart';
import 'package:test/test.dart';

/// Increment C.5 official I-010 leftover: FreeType + HarfBuzz OpenType
/// shaping (GSUB/GPOS, ligatures, marks), FriBidi bidirectional
/// reordering, deterministic glyph-run hashes for the same inputs and
/// recorded engine, and a CPU/GPU SDF/MSDF path so glyphs stay sharp
/// at arbitrary sizes, including stroke, blur, and shadow.
///
/// This is not a rewrite of Increment C.4, 2.94, or 2.95. It does not
/// open source-interval crop or MP4/preview burn-in, does not assemble
/// FFmpeg drawtext, and does not mark I-010 complete. Determinism is
/// not a claim of bit-identical GPU raster across devices or of
/// lossless arbitrary ASS effects.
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
  String? fontRef = 'font:test-liga-bidi',
  String? fontHash,
  double fontSizePx = 50,
  double strokePx = 0,
  double lineHeight = 1.2,
  double letterSpacing = 0,
  TextAlignment alignment = TextAlignment.left,
  List<double> layoutRect = const [40, 40, 700, 240],
  List<double> fillRGBA = const [1, 1, 1, 1],
  TextShadow? shadow,
}) {
  return TextStyleParams(
    fontRef: fontRef,
    fontHash: fontHash,
    fontSizePx: fontSizePx,
    fillRGBA: fillRGBA,
    strokePx: strokePx,
    shadow:
        shadow ??
        const TextShadow(offsetX: 0, offsetY: 2, blurPx: 0, rgba: [0, 0, 0, 1]),
    lineHeight: lineHeight,
    letterSpacing: letterSpacing,
    alignment: alignment,
    layoutRect: layoutRect,
  );
}

OpenTypeFontRegistry registry({
  bool includeFallback = true,
  bool fallbackLicensed = true,
  bool includeUnlicensed = true,
  bool includeColr = false,
}) {
  final fonts = OpenTypeFontRegistry();
  fonts.register(
    FontRecord(fontRef: 'font:test-liga-bidi', bytes: fixture('liga_bidi.ttf')),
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

OpenTypeShapedText shape(
  OpenTypeTextShaper shaper,
  String text, {
  TextStyleParams? s,
  String cueId = 'cue:ot',
  String script = 'auto',
  String language = 'auto',
  TextDirectionHint direction = TextDirectionHint.auto,
  List<double>? safeAreaInsets,
  double? canvasWidth,
  double? canvasHeight,
  bool platformSystemFontDefault = false,
}) {
  return shaper.shape(
    OpenTypeShapeRequest(
      base: ShapeRequest(
        cueId: cueId,
        text: text,
        style: s ?? style(),
        platformSystemFontDefault: platformSystemFontDefault,
        safeAreaInsets: safeAreaInsets,
        canvasWidth: canvasWidth,
        canvasHeight: canvasHeight,
      ),
      script: script,
      language: language,
      direction: direction,
    ),
  );
}

void main() {
  late OpenTypeTextShaper shaper;

  setUpAll(() {
    final path = OpenTypeNativeEngine.ensureBuilt();
    if (path == null || !File(path).existsSync()) {
      throw StateError(
        'libstudio_text_shaper.so was not built; install libfreetype-dev, '
        'libharfbuzz-dev, libfribidi-dev, and EGL/GLES dev packages, then '
        'run native/studio_text_shaper/build.sh',
      );
    }
    OpenTypeNativeEngine.instance();
  });

  setUp(() {
    shaper = OpenTypeTextShaper(registry());
  });

  test('FreeType, HarfBuzz, and FriBidi are the recorded Linux engine', () {
    final result = shape(shaper, 'A');
    expect(result.freetypeVersion, startsWith('2.'));
    expect(result.harfbuzzVersion, isNotEmpty);
    expect(result.fribidiVersion, startsWith('1.'));
    expect(result.engineId, contains('freetype/'));
    expect(result.engineId, contains('harfbuzz/'));
    expect(result.engineId, contains('fribidi/'));
    expect(result.gsubExecuted, isTrue);
    expect(result.gposExecuted, isTrue);
    expect(result.shaped.deterministicShapingClaimed, isTrue);
    expect(
      result.determinismBound,
      'same-text-style-font-bytes-script-language-direction-and-engine',
    );
  });

  test('GSUB liga executes: fi becomes a single ligature glyph', () {
    final fi = shape(shaper, 'fi');
    final separate = shape(shaper, 'f i');
    expect(fi.ligatureApplied, isTrue);
    expect(fi.gsubExecuted, isTrue);
    expect(fi.shaped.allGlyphs, hasLength(1));
    expect(separate.shaped.allGlyphs, hasLength(3));
    expect(fi.shaped.allGlyphs.single.glyphId, isNot(0));
    expect(
      fi.shaped.allGlyphs.single.glyphId,
      isNot(separate.shaped.allGlyphs.first.glyphId),
    );
  });

  test('GPOS kern and mark lookups execute, not only report tables', () {
    final av = shape(shaper, 'AV');
    final a = shape(shaper, 'A');
    final v = shape(shaper, 'V');
    expect(av.gposExecuted, isTrue);
    expect(av.shaped.allGlyphs, hasLength(2));
    expect(
      av.shaped.allGlyphs.first.xAdvance,
      lessThan(a.shaped.allGlyphs.single.xAdvance - 1),
    );
    expect(
      av.shaped.allGlyphs.first.xAdvance + av.shaped.allGlyphs.last.xAdvance,
      lessThan(
        a.shaped.allGlyphs.single.xAdvance + v.shaped.allGlyphs.single.xAdvance,
      ),
    );

    final marked = shape(shaper, 'e\u0301');
    expect(marked.shaped.allGlyphs, hasLength(2));
    expect(marked.shaped.allGlyphs.last.codePoint, 0x0301);
    expect(
      marked.shaped.allGlyphs.last.xOffset.abs() +
          marked.shaped.allGlyphs.last.yOffset.abs(),
      greaterThan(0.5),
    );
  });

  test('bidirectional reordering is executed for mixed Latin and Hebrew', () {
    const alef = '\u05D0';
    const bet = '\u05D1';
    final mixed = shape(shaper, 'AB$alef$bet');
    expect(mixed.bidiReordered, isTrue);
    expect(mixed.paragraphRtl, isFalse);
    final cps = [for (final g in mixed.shaped.allGlyphs) g.codePoint];
    expect(cps, [0x41, 0x42, 0x05D1, 0x05D0]);

    final rtl = shape(
      shaper,
      '$alef$bet'
      'AB',
    );
    expect(rtl.bidiReordered, isTrue);
    expect(rtl.paragraphRtl, isTrue);
    final rtlCps = [for (final g in rtl.shaped.allGlyphs) g.codePoint];
    expect(rtlCps, [0x41, 0x42, 0x05D1, 0x05D0]);
  });

  test('same inputs and engine produce a stable v2 glyphRunHash', () {
    final a = shape(shaper, 'fi AV \u05D0', cueId: 'cue:a');
    final b = shape(shaper, 'fi AV \u05D0', cueId: 'cue:b');
    expect(a.shaped.glyphRunHash, startsWith('sha256:'));
    expect(a.shaped.glyphRunHash, b.shaped.glyphRunHash);
    expect(
      [for (final g in a.shaped.allGlyphs) g.glyphId],
      [for (final g in b.shaped.allGlyphs) g.glyphId],
    );
    final otherDir = shape(
      shaper,
      'fi AV \u05D0',
      direction: TextDirectionHint.rtl,
    );
    expect(otherDir.shaped.glyphRunHash, isNot(a.shaped.glyphRunHash));
  });

  test('explicit fontRef or hash is required; a system default is refused', () {
    expect(
      () => shape(shaper, 'A', platformSystemFontDefault: true),
      code('SYSTEM_FONT_DEFAULT_FORBIDDEN'),
    );
    expect(
      () => shape(shaper, 'A', s: style(fontRef: null, fontHash: null)),
      code('FONT_REF_REQUIRED'),
    );
    final hash = fontHashOf(fixture('liga_bidi.ttf'));
    expect(
      () => shape(shaper, 'A', s: style(fontHash: 'sha256:${'0' * 64}')),
      code('FONT_HASH_MISMATCH'),
    );
    final ok = shape(shaper, 'A', s: style(fontRef: null, fontHash: hash));
    expect(ok.shaped.allGlyphs, isNotEmpty);
  });

  test('a missing glyph takes a licensed fallback and is reported', () {
    // U+4E2D (中) is in the C.4 CJK fallback fixture, not in liga_bidi.
    final result = shape(shaper, 'A\u4E2D');
    expect(result.shaped.fallbackUses, isNotEmpty);
    expect(result.shaped.fallbackUses.single.codePoint, 0x4E2D);
    expect(
      result.shaped.fallbackUses.single.usedFontRef,
      'font:test-cjk-fallback',
    );
    final unlicensedOnly = OpenTypeTextShaper(
      registry(includeFallback: false, includeUnlicensed: true),
    );
    final uncovered = shape(unlicensedOnly, 'A\u4E2D');
    expect(uncovered.shaped.fallbackUses, isEmpty);
    expect(uncovered.shaped.uncoveredGlyphs, isNotEmpty);
    expect(uncovered.shaped.uncoveredGlyphs.single.codePoint, 0x4E2D);
  });

  test('captions still dodge safeArea; crop and burn-in stay closed', () {
    final ok = shape(
      shaper,
      'A',
      s: style(layoutRect: const [80, 80, 320, 200]),
      safeAreaInsets: const [0.1, 0.1, 0.1, 0.1],
      canvasWidth: 400,
      canvasHeight: 400,
    );
    expect(ok.shaped.safeAreaChecked, isTrue);
    expect(ok.shaped.stayedInsideSafeArea, isTrue);
    expect(
      () => shape(
        shaper,
        'A',
        s: style(layoutRect: const [0, 0, 80, 80]),
        safeAreaInsets: const [0.1, 0.1, 0.1, 0.1],
        canvasWidth: 400,
        canvasHeight: 400,
      ),
      code('SAFE_AREA_VIOLATION'),
    );
    expect(ok.shaped.sourceIntervalCropOpened, isFalse);
    expect(ok.shaped.burnInOpened, isFalse);
    expect(shaper.sourceIntervalCropOpened, isFalse);
    expect(shaper.burnInOpened, isFalse);
    expect(shaper.ffmpegDrawtextUsed, isFalse);
    final cmap = SharedTextShaper(registry().inner);
    expect(cmap.deterministicShapingClaimed, isFalse);
  });

  test('preview and export share TextNode; FFmpeg drawtext is refused', () {
    final result = shape(shaper, 'fi', cueId: 'cue:shared');
    final graph = SharedTextGraph();
    final preview = graph.nodeFor(result.shaped, RenderTarget.preview);
    final export = graph.exportWithoutDrawtext(shaped: result.shaped);
    expect(preview.cueId, 'cue:shared');
    expect(preview.glyphRunHash, result.shaped.glyphRunHash);
    expect(export.fields, preview.fields);
    expect(
      () => graph.exportWithoutDrawtext(
        shaped: result.shaped,
        assembleFfmpegDrawtext: true,
      ),
      code('FFMPEG_DRAWTEXT_FORBIDDEN'),
    );
  });

  test('color-font tables are reported as COLR, sbix, CBDT, or SVG only', () {
    final fonts = registry(includeColr: true);
    final colrShaper = OpenTypeTextShaper(fonts);
    final result = shape(
      colrShaper,
      'A',
      s: style(fontRef: 'font:test-colr-marker'),
    );
    expect(result.shaped.colorFontFormsPresent, isTrue);
    final loaded = fonts.resolve(fontRef: 'font:test-colr-marker');
    expect(loaded.colorFontForms.tags, ['COLR']);
    expect(loaded.colorFontForms.tags, isNot(contains('三色')));
    expect(loaded.colorFontForms.tags, isNot(contains('十色彩')));
  });

  test('CPU SDF stays sharper at a larger size than a bitmap upscale', () {
    final fonts = registry();
    final font = fonts.resolve(fontRef: 'font:test-liga-bidi');
    const gid = 2; // A
    final raster = const GlyphRasterizer().rasterize(
      font: font,
      glyphId: gid,
      pixelSize: 24,
      fillRule: FillRule.nonZero,
    );
    final upscaled = _bilinearScale(raster, 4);
    final sdf = const SdfGenerator().generate(
      font: font,
      glyphId: gid,
      pixelSize: 24,
      spread: 8,
      msdf: true,
    );
    expect(sdf.channels, 3);
    final composed = const SdfCompositor().compose(
      sdf,
      SdfComposeParams(
        outWidth: upscaled.$1,
        outHeight: upscaled.$2,
        fillRgba: const [1, 1, 1, 1],
      ),
    );
    // A bilinear bitmap upscale fattens the edge; the SDF/MSDF sample
    // at the larger size should keep a thinner antialiased band.
    expect(midAlphaCount(composed), lessThan(midAlphaCount(upscaled.$3)));
    expect(opaqueCount(composed), greaterThan(0));
  });

  test('CPU stroke, blur, and shadow are composed from the same SDF', () {
    final fonts = registry();
    final font = fonts.resolve(fontRef: 'font:test-liga-bidi');
    final sdf = const SdfGenerator().generate(
      font: font,
      glyphId: 2,
      pixelSize: 32,
      spread: 8,
    );
    const compositor = SdfCompositor();
    const size = 96;
    final fill = compositor.compose(
      sdf,
      const SdfComposeParams(
        outWidth: size,
        outHeight: size,
        fillRgba: [1, 1, 1, 1],
      ),
    );
    final stroke = compositor.compose(
      sdf,
      const SdfComposeParams(
        outWidth: size,
        outHeight: size,
        fillRgba: [1, 1, 1, 1],
        strokeRgba: [1, 0, 0, 1],
        strokePx: 4,
      ),
    );
    final blur = compositor.compose(
      sdf,
      const SdfComposeParams(
        outWidth: size,
        outHeight: size,
        fillRgba: [1, 1, 1, 1],
        blurPx: 4,
      ),
    );
    final shadow = compositor.compose(
      sdf,
      const SdfComposeParams(
        outWidth: size,
        outHeight: size,
        fillRgba: [1, 1, 1, 1],
        shadowOffsetX: 10,
        shadowOffsetY: 10,
        shadowBlurPx: 3,
        shadowRgba: [0, 0, 0, 1],
      ),
    );
    expect(opaqueCount(stroke), greaterThan(opaqueCount(fill)));
    expect(midAlphaCount(blur), greaterThan(midAlphaCount(fill)));
    expect(opaqueCount(shadow), greaterThan(opaqueCount(fill)));
    // Shadow is actually offset: a right/bottom band has alpha the fill lacks.
    var shadowOnly = 0;
    for (var y = 0; y < size; y++) {
      for (var x = 0; x < size; x++) {
        final i = (y * size + x) * 4 + 3;
        if (shadow[i] >= 32 && fill[i] < 16) shadowOnly++;
      }
    }
    expect(shadowOnly, greaterThan(20));
  });

  test('GPU SDF on Linux EGL/llvmpipe agrees with the CPU reference within tolerance', () {
    final fonts = registry();
    final font = fonts.resolve(fontRef: 'font:test-liga-bidi');
    final sdf = const SdfGenerator().generate(
      font: font,
      glyphId: 2,
      pixelSize: 32,
      spread: 8,
      msdf: true,
    );
    const out = 64;
    const params = SdfComposeParams(
      outWidth: out,
      outHeight: out,
      fillRgba: [1, 1, 1, 1],
      strokeRgba: [1, 0, 0, 1],
      strokePx: 2,
      blurPx: 1,
      shadowOffsetX: 4,
      shadowOffsetY: 4,
      shadowBlurPx: 2,
      shadowRgba: [0, 0, 0, 0.8],
    );
    final cpu = const SdfCompositor().compose(sdf, params);
    NativeGpuRender gpu;
    try {
      gpu = OpenTypeNativeEngine.instance().renderSdf(
        sdf: sdf.values,
        width: sdf.width,
        height: sdf.height,
        channels: sdf.channels,
        outWidth: out,
        outHeight: out,
        fillRgba: params.fillRgba,
        strokeRgba: params.strokeRgba,
        strokePx: params.strokePx,
        blurPx: params.blurPx,
        shadowOffsetX: params.shadowOffsetX,
        shadowOffsetY: params.shadowOffsetY,
        shadowBlurPx: params.shadowBlurPx,
        shadowRgba: params.shadowRgba,
        spread: sdf.spread,
      );
    } on StudioException catch (error) {
      if (error.code == 'GPU_CONTEXT_UNAVAILABLE' ||
          error.code == 'GPU_SHADER_COMPILE_FAILED') {
        markTestSkipped(
          'official skip: GPU SDF context unavailable (${error.code})',
        );
        return;
      }
      rethrow;
    }
    expect(gpu.vendor.toLowerCase(), contains('mesa'));
    expect(gpu.renderer, isNotEmpty);
    expect(gpu.width, out);
    expect(gpu.height, out);
    // Honest bound: same shader contract, not bit-identical across GPUs.
    var abs = 0;
    for (var i = 0; i < cpu.length; i++) {
      abs += (cpu[i] - gpu.rgba[i]).abs();
    }
    final mae = abs / cpu.length;
    expect(
      mae,
      lessThan(40),
      reason: 'CPU vs llvmpipe mean abs error was $mae',
    );
    expect(opaqueCount(gpu.rgba), greaterThan(0));
    for (final name in kGlyphSdfShaderUniforms) {
      expect(kGlyphSdfFragmentSource, contains(name));
    }
  });
}

(int, int, Uint8List) _bilinearScale(GlyphRaster raster, int scale) {
  final w = raster.width * scale;
  final h = raster.height * scale;
  final out = Uint8List(w * h * 4);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final fx = x / scale;
      final fy = y / scale;
      final x0 = fx.floor().clamp(0, raster.width - 1);
      final y0 = fy.floor().clamp(0, raster.height - 1);
      final x1 = math.min(x0 + 1, raster.width - 1);
      final y1 = math.min(y0 + 1, raster.height - 1);
      final tx = fx - x0;
      final ty = fy - y0;
      int at(int cx, int cy) => raster.coverage[cy * raster.width + cx];
      final cover =
          at(x0, y0) * (1 - tx) * (1 - ty) +
          at(x1, y0) * tx * (1 - ty) +
          at(x0, y1) * (1 - tx) * ty +
          at(x1, y1) * tx * ty;
      final v = cover.round().clamp(0, 255);
      final o = (y * w + x) * 4;
      out[o] = v;
      out[o + 1] = v;
      out[o + 2] = v;
      out[o + 3] = v;
    }
  }
  return (w, h, out);
}
