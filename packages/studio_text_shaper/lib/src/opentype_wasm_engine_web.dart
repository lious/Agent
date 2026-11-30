import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';

import 'opentype_engine_api.dart';
import 'opentype_wasm_codec.dart';

@JS('studioOtWasmHost')
external JSObject? get _hostObject;

@JS('studioOtWasmHost.shapeSync')
external String? _shapeSync(String requestJson);

/// Browser / dart2js entry for the C.6 wasm32 engine. The Emscripten
/// module must already have been loaded and `studioOtWasmHost.init`
/// completed so [shape] can call the synchronous `shapeSync` export.
/// Official Linux tests use [OpenTypeWasmEngine] (the Node host) on the
/// same wasm module instead of this class.
final class OpenTypeWasmEngineWeb implements OpenTypeEngine {
  OpenTypeWasmEngineWeb._();

  static final OpenTypeWasmEngineWeb _instance = OpenTypeWasmEngineWeb._();

  static OpenTypeWasmEngineWeb instance() => _instance;

  /// True when the JS host has been installed on `globalThis`.
  bool get isHostInstalled => _hostObject != null;

  @override
  NativeShapeResult shape({
    required List<({Uint8List bytes, String fontRef, bool licensedForFallback})>
    fonts,
    required String text,
    required String script,
    required String language,
    required String direction,
    required double fontSizePx,
  }) {
    if (_hostObject == null) {
      throw const StudioException('ENGINE_BACKEND_UNAVAILABLE', 'wasm');
    }
    if (fonts.isEmpty) {
      throw const StudioException('FONT_REF_REQUIRED', 'font');
    }
    final request = jsonEncode({
      'fonts': [
        for (final font in fonts)
          {
            'bytesB64': base64Encode(font.bytes),
            'fontRef': font.fontRef,
            'licensedForFallback': font.licensedForFallback,
          },
      ],
      'text': text,
      'script': script,
      'language': language,
      'direction': direction,
      'fontSizePx': fontSizePx,
    });
    final raw = _shapeSync(request);
    if (raw == null || raw.isEmpty) {
      throw const StudioException('ENGINE_BACKEND_UNAVAILABLE', 'wasm');
    }
    final decoded = jsonDecode(raw);
    if (decoded is! Map) {
      throw const StudioException('ENGINE_BACKEND_UNAVAILABLE', 'wasm');
    }
    return decodeWasmShapeJson(Map<String, dynamic>.from(decoded));
  }
}
