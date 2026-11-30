import 'dart:io';
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_text_shaper/studio_text_shaper.dart';
import 'package:test/test.dart';

/// Increment C.6 official I-010 leftover: a Web/WASM engine for the
/// already-landed Dart text-shaping contract (explicit fontRef/hash,
/// executed GSUB/GPOS, ligatures, marks, and bidirectional
/// reordering, studio.glyphRun.v2, licensed fallback, safeArea, and
/// a shared TextNode). The engine is a wasm32 FreeType + HarfBuzz +
/// FriBidi module; official Linux tests load that same module through
/// a Node host. A headed browser is not required and is not claimed.
///
/// This is not a rewrite of Increment C.5, C.4, 2.94, or 2.95. It
/// does not open source-interval crop or MP4/preview burn-in, does
/// not assemble FFmpeg drawtext, does not draw color fonts, and does
/// not mark I-010 complete. Determinism is bound to the recorded
/// WASM/engine versions and is not a claim of bit-identical raster
/// across GPUs or of lossless arbitrary ASS effects.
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
  String cueId = 'cue:ot-wasm',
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
  late String moduleJs;

  setUpAll(() {
    final path = OpenTypeWasmEngine.ensureBuilt();
    if (path == null || !File(path).existsSync()) {
      throw StateError(
        'studio_text_shaper.wasm was not built; install emscripten, '
        'cmake, meson, ninja, and node, then run '
        'native/studio_text_shaper/wasm/build.sh',
      );
    }
    moduleJs = path;
    OpenTypeWasmEngine.instance();
  });

  tearDownAll(OpenTypeWasmEngine.shutDown);

  setUp(() {
    shaper = OpenTypeTextShaper(
      registry(),
      engine: OpenTypeWasmEngine.instance(),
    );
  });

  test(
    'the recorded engine is a real wasm32 FreeType/HarfBuzz/FriBidi module',
    () {
      final result = shape(shaper, 'A');
      expect(result.freetypeVersion, startsWith('2.'));
      expect(result.harfbuzzVersion, isNotEmpty);
      expect(result.fribidiVersion, startsWith('1.'));
      expect(result.engineId, contains('freetype/'));
      expect(result.engineId, contains('harfbuzz/'));
      expect(result.engineId, contains('fribidi/'));
      expect(result.engineId, contains('wasm32'));
      expect(result.gsubExecuted, isTrue);
      expect(result.gposExecuted, isTrue);
      expect(result.shaped.deterministicShapingClaimed, isTrue);
      expect(
        result.determinismBound,
        'same-text-style-font-bytes-script-language-direction-and-engine',
      );
      expect(shaper.engine, isA<OpenTypeWasmEngine>());
      final wasm = File(moduleJs.replaceFirst(RegExp(r'\.js$'), '.wasm'));
      expect(wasm.existsSync(), isTrue);
      final magic = wasm.readAsBytesSync().sublist(0, 4);
      expect(magic, [0x00, 0x61, 0x73, 0x6d]);
    },
  );

  test('WASM GSUB liga executes: fi becomes a single ligature glyph', () {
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

  test('WASM GPOS kern and mark lookups execute, not only report tables', () {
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

  test(
    'WASM bidirectional reordering is executed for mixed Latin and Hebrew',
    () {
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
    },
  );

  test(
    'same inputs and recorded WASM engine produce a stable v2 glyphRunHash',
    () {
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
    },
  );

  test('v2 hash is bound to the wasm engine id and is not silently the Linux hash', () {
    final wasm = shape(shaper, 'fi AV \u05D0', cueId: 'cue:wasm');
    expect(wasm.engineId, contains('wasm32'));
    final nativePath = OpenTypeNativeEngine.ensureBuilt();
    if (nativePath == null || !File(nativePath).existsSync()) {
      markTestSkipped(
        'official skip: Linux native engine unavailable for a hash comparison',
      );
      return;
    }
    final native = OpenTypeTextShaper(
      registry(),
      engine: OpenTypeNativeEngine.instance(),
    );
    final linux = shape(native, 'fi AV \u05D0', cueId: 'cue:linux');
    expect(linux.engineId, isNot(contains('wasm32')));
    expect(linux.shaped.glyphRunHash, isNot(wasm.shaped.glyphRunHash));
    expect(
      [for (final g in linux.shaped.allGlyphs) g.glyphId],
      [for (final g in wasm.shaped.allGlyphs) g.glyphId],
    );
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
    expect(ok.engineId, contains('wasm32'));
  });

  test('a missing glyph takes a licensed fallback and is reported', () {
    final result = shape(shaper, 'A\u4E2D');
    expect(result.shaped.fallbackUses, isNotEmpty);
    expect(result.shaped.fallbackUses.single.codePoint, 0x4E2D);
    expect(
      result.shaped.fallbackUses.single.usedFontRef,
      'font:test-cjk-fallback',
    );
    final unlicensedOnly = OpenTypeTextShaper(
      registry(includeFallback: false, includeUnlicensed: true),
      engine: OpenTypeWasmEngine.instance(),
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
    final result = shape(shaper, 'fi', cueId: 'cue:shared-wasm');
    final graph = SharedTextGraph();
    final preview = graph.nodeFor(result.shaped, RenderTarget.preview);
    final export = graph.exportWithoutDrawtext(shaped: result.shaped);
    expect(preview.cueId, 'cue:shared-wasm');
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
    final colrShaper = OpenTypeTextShaper(
      fonts,
      engine: OpenTypeWasmEngine.instance(),
    );
    final result = shape(
      colrShaper,
      'A',
      s: style(fontRef: 'font:test-colr-marker'),
    );
    expect(result.shaped.colorFontFormsPresent, isTrue);
    expect(result.engineId, contains('wasm32'));
    final loaded = fonts.resolve(fontRef: 'font:test-colr-marker');
    expect(loaded.colorFontForms.tags, ['COLR']);
    expect(loaded.colorFontForms.tags, isNot(contains('三色')));
    expect(loaded.colorFontForms.tags, isNot(contains('十色彩')));
  });

  test('default VM OpenTypeTextShaper stays on the Linux native engine', () {
    final nativePath = OpenTypeNativeEngine.ensureBuilt();
    if (nativePath == null || !File(nativePath).existsSync()) {
      markTestSkipped('official skip: Linux native engine unavailable');
      return;
    }
    final def = OpenTypeTextShaper(registry());
    expect(def.engine, isA<OpenTypeNativeEngine>());
    final result = shape(def, 'A');
    expect(result.engineId, isNot(contains('wasm32')));
    expect(result.engineId, contains('freetype/'));
  });

  test('the WASM host is the compiled Emscripten module, not a facade', () {
    final js = File(moduleJs).readAsStringSync();
    expect(js, contains('StudioTextShaperModule'));
    expect(js, contains('wasm'));
    final versions = File('${File(moduleJs).parent.path}/versions.json');
    expect(versions.existsSync(), isTrue);
    final body = versions.readAsStringSync();
    expect(body, contains('wasm32'));
    expect(body, contains('2.13.3'));
    expect(body, contains('10.2.0'));
    expect(body, contains('1.0.16'));
  });
}
