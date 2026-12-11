import 'dart:convert';
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';

import 'src/wasm_host_stub.dart'
    if (dart.library.js_interop) 'src/wasm_host_web.dart' as host;

/// Web/wasm binding to the SAME `native/studio_media` C++ program compositor
/// (`sm_preview` / `sm_export`), loaded via Emscripten + MEMFS.
///
/// This is not WebCodecs, not ffmpeg.wasm-as-compositor, and not a simplified
/// Dart compositor. Media bytes must be [mountBytes] into an absolute virtual
/// path before recipes reference that path.
///
/// Requires `studioMediaWasmHost` on `globalThis` (see
/// `native/studio_media/wasm/studio_media_wasm_host.js`). Official Linux VM
/// checks drive that host under Node; a real browser still needs the page to
/// load the module — absence of a browser run must not be recorded as browser
/// verification.
final class WasmStudioMedia {
  WasmStudioMedia._(this.namespace, this.handle);

  final Namespace namespace;
  final int handle;
  bool _closed = false;

  static bool get isHostInstalled => host.wasmHostInstalled;

  static WasmStudioMedia create(Namespace namespace) {
    if (!host.wasmHostInstalled) {
      throw const StudioException('ENGINE_BACKEND_UNAVAILABLE', 'wasm');
    }
    if (host.wasmAbiVersion() != 1) {
      throw const StudioException('NATIVE_ABI_MISMATCH', 'wasm');
    }
    final h = host.wasmCreate(namespace.key);
    if (h == 0) {
      throw const StudioException('NATIVE_ENGINE_CREATE', 'wasm');
    }
    return WasmStudioMedia._(namespace, h);
  }

  /// Write media bytes into the wasm MEMFS at [absoluteVirtualPath].
  static void mountBytes(String absoluteVirtualPath, Uint8List bytes) {
    if (!absoluteVirtualPath.startsWith('/')) {
      throw const StudioException('LOCAL_FILE_REQUIRED', 'wasm');
    }
    host.wasmMountBytes(absoluteVirtualPath, bytes);
  }

  static void unmountPath(String absoluteVirtualPath) {
    host.wasmUnmountPath(absoluteVirtualPath);
  }

  Map<String, dynamic> get capabilities {
    final raw = host.wasmCapabilitiesJson();
    final decoded = jsonDecode(raw);
    if (decoded is! Map) {
      throw const StudioException('NATIVE_ERROR', 'wasm');
    }
    return Map<String, dynamic>.from(decoded);
  }

  Map<String, dynamic> preview(Map<String, dynamic> recipe) =>
      _call(host.wasmPreviewSync, recipe);

  Map<String, dynamic> exportProgram(Map<String, dynamic> recipe) =>
      _call(host.wasmExportSync, recipe);

  Map<String, dynamic> probe(String absoluteVirtualPath) {
    _ensureOpen();
    final raw = host.wasmProbeSync(handle, namespace.key, absoluteVirtualPath);
    return _consume(raw);
  }

  Map<String, dynamic> _call(
    String Function(int, String, String) fn,
    Map<String, dynamic> recipe,
  ) {
    _ensureOpen();
    return _consume(fn(handle, namespace.key, jsonEncode(recipe)));
  }

  Map<String, dynamic> _consume(String raw) {
    final decoded = jsonDecode(raw);
    if (decoded is! Map) {
      throw const StudioException('NATIVE_ERROR', 'wasm');
    }
    final map = Map<String, dynamic>.from(decoded);
    if (map['ok'] != true) {
      throw StudioException(map['code'] as String? ?? 'NATIVE_ERROR', 'wasm');
    }
    final value = map['value'];
    if (value is! Map) {
      throw const StudioException('NATIVE_ERROR', 'wasm');
    }
    return Map<String, dynamic>.from(value);
  }

  void _ensureOpen() {
    if (_closed) throw const StudioException('NATIVE_ENGINE_CLOSED', 'wasm');
  }

  void close() {
    if (_closed) return;
    host.wasmClose(handle, namespace.key);
    _closed = true;
  }
}
