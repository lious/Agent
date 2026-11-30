import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';
import 'package:studio_contracts/studio_contracts.dart';

/// Packed glyph emitted by the native FreeType + HarfBuzz + FriBidi engine.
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

final class NativeGpuRender {
  const NativeGpuRender({
    required this.renderer,
    required this.vendor,
    required this.version,
    required this.width,
    required this.height,
    required this.rgba,
  });

  final String renderer, vendor, version;
  final int width, height;
  final Uint8List rgba;
}

final class _OtFontBytes extends Struct {
  external Pointer<Uint8> bytes;
  @IntPtr()
  external int length;
  external Pointer<Utf8> fontRef;
  @Int32()
  external int licensedForFallback;
}

final class _OtGlyphRec extends Struct {
  @Uint32()
  external int glyphId;
  @Uint32()
  external int cluster;
  @Uint32()
  external int codePoint;
  @Int32()
  external int xAdvance266;
  @Int32()
  external int yAdvance266;
  @Int32()
  external int xOffset266;
  @Int32()
  external int yOffset266;
  @Int32()
  external int fontIndex;
  @Int32()
  external int bidiLevel;
  @Int32()
  external int fromFallback;
  @Int32()
  external int uncovered;
}

final class _OtShapeResult extends Struct {
  @Int32()
  external int status;
  @Array(64)
  external Array<Uint8> errorCode;
  @Array(192)
  external Array<Uint8> engineId;
  @Array(32)
  external Array<Uint8> freetypeVersion;
  @Array(32)
  external Array<Uint8> harfbuzzVersion;
  @Array(32)
  external Array<Uint8> fribidiVersion;
  @Array(8)
  external Array<Uint8> scriptTag;
  @Array(32)
  external Array<Uint8> languageTag;
  @Array(8)
  external Array<Uint8> direction;
  @Int32()
  external int gsubExecuted;
  @Int32()
  external int gposExecuted;
  @Int32()
  external int ligatureApplied;
  @Int32()
  external int bidiReordered;
  @Int32()
  external int paragraphRtl;
  @Int32()
  external int colorColr;
  @Int32()
  external int colorSbix;
  @Int32()
  external int colorCbdt;
  @Int32()
  external int colorSvg;
  @Int32()
  external int unitsPerEm;
  @Int32()
  external int ascentFUnit;
  @Int32()
  external int descentFUnit;
  @Int32()
  external int glyphCount;
  external Pointer<_OtGlyphRec> glyphs;
}

final class _SdfGpuRequest extends Struct {
  external Pointer<Uint8> sdf;
  @Int32()
  external int width;
  @Int32()
  external int height;
  @Int32()
  external int channels;
  @Int32()
  external int outWidth;
  @Int32()
  external int outHeight;
  @Array(4)
  external Array<Float> fillRgba;
  @Array(4)
  external Array<Float> strokeRgba;
  @Float()
  external double strokePx;
  @Float()
  external double blurPx;
  @Float()
  external double shadowOffsetX;
  @Float()
  external double shadowOffsetY;
  @Float()
  external double shadowBlurPx;
  @Array(4)
  external Array<Float> shadowRgba;
  @Float()
  external double spread;
}

final class _SdfGpuResult extends Struct {
  @Int32()
  external int status;
  @Array(64)
  external Array<Uint8> errorCode;
  @Array(128)
  external Array<Uint8> renderer;
  @Array(128)
  external Array<Uint8> vendor;
  @Array(128)
  external Array<Uint8> version;
  @Int32()
  external int width;
  @Int32()
  external int height;
  external Pointer<Uint8> rgba;
}

typedef _ShapeNative = Int32 Function(
  Pointer<_OtFontBytes> fonts,
  Int32 fontCount,
  Pointer<Utf8> text,
  Pointer<Utf8> script,
  Pointer<Utf8> language,
  Pointer<Utf8> direction,
  Double fontSizePx,
  Pointer<Pointer<_OtShapeResult>> out,
);
typedef _ShapeDart = int Function(
  Pointer<_OtFontBytes> fonts,
  int fontCount,
  Pointer<Utf8> text,
  Pointer<Utf8> script,
  Pointer<Utf8> language,
  Pointer<Utf8> direction,
  double fontSizePx,
  Pointer<Pointer<_OtShapeResult>> out,
);
typedef _FreeShapeNative = Void Function(Pointer<_OtShapeResult> result);
typedef _FreeShapeDart = void Function(Pointer<_OtShapeResult> result);
typedef _GpuNative = Int32 Function(
  Pointer<_SdfGpuRequest> request,
  Pointer<Pointer<_SdfGpuResult>> out,
);
typedef _GpuDart = int Function(
  Pointer<_SdfGpuRequest> request,
  Pointer<Pointer<_SdfGpuResult>> out,
);
typedef _FreeGpuNative = Void Function(Pointer<_SdfGpuResult> result);
typedef _FreeGpuDart = void Function(Pointer<_SdfGpuResult> result);

String _arrayString(Array<Uint8> data, int max) {
  final bytes = <int>[];
  for (var i = 0; i < max; i++) {
    final b = data[i];
    if (b == 0) break;
    bytes.add(b);
  }
  return String.fromCharCodes(bytes);
}

double _from266(int value) => value / 64.0;

/// Locates and loads `libstudio_text_shaper.so`. Linux only.
final class OpenTypeNativeEngine {
  OpenTypeNativeEngine._({
    required this._shape,
    required this._freeShape,
    required this._gpu,
    required this._freeGpu,
  });

  final _ShapeDart _shape;
  final _FreeShapeDart _freeShape;
  final _GpuDart _gpu;
  final _FreeGpuDart _freeGpu;

  static OpenTypeNativeEngine? _instance;
  static bool get available {
    try {
      instance();
      return true;
    } on StudioException {
      return false;
    }
  }

  static OpenTypeNativeEngine instance() {
    if (_instance != null) return _instance!;
    final path = resolveLibraryPath();
    if (path == null) {
      throw const StudioException('ENGINE_BACKEND_UNAVAILABLE', 'native');
    }
    try {
      final lib = DynamicLibrary.open(path);
      _instance = OpenTypeNativeEngine._(
        shape: lib.lookupFunction<_ShapeNative, _ShapeDart>('studio_ot_shape'),
        freeShape: lib.lookupFunction<_FreeShapeNative, _FreeShapeDart>(
          'studio_ot_result_free',
        ),
        gpu: lib.lookupFunction<_GpuNative, _GpuDart>('studio_sdf_gpu_render'),
        freeGpu: lib.lookupFunction<_FreeGpuNative, _FreeGpuDart>(
          'studio_sdf_gpu_free',
        ),
      );
      return _instance!;
    } on ArgumentError {
      throw const StudioException('ENGINE_BACKEND_UNAVAILABLE', 'native');
    }
  }

  /// Build the shared library if it is missing. Used by official tests.
  static String? ensureBuilt({String? repoRoot}) {
    final existing = resolveLibraryPath(repoRoot: repoRoot);
    if (existing != null) return existing;
    final root = repoRoot ?? _guessRepoRoot();
    if (root == null) return null;
    final script = File('$root/native/studio_text_shaper/build.sh');
    if (!script.existsSync()) return null;
    final proc = Process.runSync('sh', [
      script.path,
    ], workingDirectory: '$root/native/studio_text_shaper');
    if (proc.exitCode != 0) {
      stderr.write(proc.stdout);
      stderr.write(proc.stderr);
      return null;
    }
    return resolveLibraryPath(repoRoot: root);
  }

  static String? resolveLibraryPath({String? repoRoot}) {
    final env = Platform.environment['STUDIO_TEXT_SHAPER_LIBRARY'];
    if (env != null && env.isNotEmpty && File(env).existsSync()) return env;
    final roots = <String>[?repoRoot, ..._candidateRoots()];
    for (final root in roots) {
      final path =
          '$root/native/studio_text_shaper/build/libstudio_text_shaper.so';
      if (File(path).existsSync()) return path;
    }
    return null;
  }

  static String? _guessRepoRoot() {
    for (final root in _candidateRoots()) {
      if (File('$root/native/studio_text_shaper/Makefile').existsSync()) {
        return root;
      }
    }
    return null;
  }

  static List<String> _candidateRoots() {
    final cwd = Directory.current.path;
    return [
      cwd,
      '$cwd/../..',
      if (Platform.script.hasAbsolutePath)
        File(Platform.script.toFilePath()).parent.path,
      '/workspace/studio-i010-opentype-shaping',
    ];
  }

  NativeShapeResult shape({
    required List<({Uint8List bytes, String fontRef, bool licensedForFallback})>
    fonts,
    required String text,
    required String script,
    required String language,
    required String direction,
    required double fontSizePx,
  }) {
    if (fonts.isEmpty) {
      throw const StudioException('FONT_REF_REQUIRED', 'font');
    }
    final arena = Arena();
    try {
      final fontArray = arena<_OtFontBytes>(fonts.length);
      final byteHolders = <Pointer<Uint8>>[];
      for (var i = 0; i < fonts.length; i++) {
        final font = fonts[i];
        final bytes = arena<Uint8>(font.bytes.length);
        bytes.asTypedList(font.bytes.length).setAll(0, font.bytes);
        byteHolders.add(bytes);
        fontArray[i].bytes = bytes;
        fontArray[i].length = font.bytes.length;
        fontArray[i].fontRef = font.fontRef.toNativeUtf8(allocator: arena);
        fontArray[i].licensedForFallback = font.licensedForFallback ? 1 : 0;
      }
      final out = arena<Pointer<_OtShapeResult>>();
      final status = _shape(
        fontArray,
        fonts.length,
        text.toNativeUtf8(allocator: arena),
        script.toNativeUtf8(allocator: arena),
        language.toNativeUtf8(allocator: arena),
        direction.toNativeUtf8(allocator: arena),
        fontSizePx,
        out,
      );
      final ptr = out.value;
      if (ptr == nullptr) {
        throw const StudioException('ENGINE_BACKEND_UNAVAILABLE', 'native');
      }
      final raw = ptr.ref;
      try {
        if (status != 0 || raw.status != 0) {
          final code = _arrayString(raw.errorCode, 64);
          throw StudioException(
            code.isEmpty ? 'ENGINE_BACKEND_UNAVAILABLE' : code,
            'native',
          );
        }
        final glyphs = <NativeShapedGlyph>[];
        for (var i = 0; i < raw.glyphCount; i++) {
          final g = raw.glyphs[i];
          glyphs.add(
            NativeShapedGlyph(
              glyphId: g.glyphId,
              cluster: g.cluster,
              codePoint: g.codePoint,
              xAdvance: _from266(g.xAdvance266),
              yAdvance: _from266(g.yAdvance266),
              xOffset: _from266(g.xOffset266),
              yOffset: _from266(g.yOffset266),
              fontIndex: g.fontIndex,
              bidiLevel: g.bidiLevel,
              fromFallback: g.fromFallback != 0,
              uncovered: g.uncovered != 0,
            ),
          );
        }
        return NativeShapeResult(
          engineId: _arrayString(raw.engineId, 192),
          freetypeVersion: _arrayString(raw.freetypeVersion, 32),
          harfbuzzVersion: _arrayString(raw.harfbuzzVersion, 32),
          fribidiVersion: _arrayString(raw.fribidiVersion, 32),
          scriptTag: _arrayString(raw.scriptTag, 8),
          languageTag: _arrayString(raw.languageTag, 32),
          direction: _arrayString(raw.direction, 8),
          gsubExecuted: raw.gsubExecuted != 0,
          gposExecuted: raw.gposExecuted != 0,
          ligatureApplied: raw.ligatureApplied != 0,
          bidiReordered: raw.bidiReordered != 0,
          paragraphRtl: raw.paragraphRtl != 0,
          colorColr: raw.colorColr != 0,
          colorSbix: raw.colorSbix != 0,
          colorCbdt: raw.colorCbdt != 0,
          colorSvg: raw.colorSvg != 0,
          unitsPerEm: raw.unitsPerEm,
          ascentFUnit: raw.ascentFUnit,
          descentFUnit: raw.descentFUnit,
          glyphs: List.unmodifiable(glyphs),
        );
      } finally {
        _freeShape(ptr);
      }
    } finally {
      arena.releaseAll();
    }
  }

  NativeGpuRender renderSdf({
    required Uint8List sdf,
    required int width,
    required int height,
    required int channels,
    required int outWidth,
    required int outHeight,
    required List<double> fillRgba,
    required List<double> strokeRgba,
    required double strokePx,
    required double blurPx,
    required double shadowOffsetX,
    required double shadowOffsetY,
    required double shadowBlurPx,
    required List<double> shadowRgba,
    required double spread,
  }) {
    final arena = Arena();
    try {
      final req = arena<_SdfGpuRequest>();
      final sdfPtr = arena<Uint8>(sdf.length);
      sdfPtr.asTypedList(sdf.length).setAll(0, sdf);
      req.ref.sdf = sdfPtr;
      req.ref.width = width;
      req.ref.height = height;
      req.ref.channels = channels;
      req.ref.outWidth = outWidth;
      req.ref.outHeight = outHeight;
      for (var i = 0; i < 4; i++) {
        req.ref.fillRgba[i] = fillRgba[i];
        req.ref.strokeRgba[i] = strokeRgba[i];
        req.ref.shadowRgba[i] = shadowRgba[i];
      }
      req.ref.strokePx = strokePx;
      req.ref.blurPx = blurPx;
      req.ref.shadowOffsetX = shadowOffsetX;
      req.ref.shadowOffsetY = shadowOffsetY;
      req.ref.shadowBlurPx = shadowBlurPx;
      req.ref.spread = spread;
      final out = arena<Pointer<_SdfGpuResult>>();
      final status = _gpu(req, out);
      final ptr = out.value;
      if (ptr == nullptr) {
        throw const StudioException('GPU_CONTEXT_UNAVAILABLE', 'gpu');
      }
      final raw = ptr.ref;
      try {
        if (status != 0 || raw.status != 0) {
          final code = _arrayString(raw.errorCode, 64);
          throw StudioException(
            code.isEmpty ? 'GPU_CONTEXT_UNAVAILABLE' : code,
            'gpu',
          );
        }
        final bytes = raw.width * raw.height * 4;
        return NativeGpuRender(
          renderer: _arrayString(raw.renderer, 128),
          vendor: _arrayString(raw.vendor, 128),
          version: _arrayString(raw.version, 128),
          width: raw.width,
          height: raw.height,
          rgba: Uint8List.fromList(raw.rgba.asTypedList(bytes)),
        );
      } finally {
        _freeGpu(ptr);
      }
    } finally {
      arena.releaseAll();
    }
  }
}
