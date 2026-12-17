import 'dart:js_interop';
import 'dart:typed_data';

/// Browser entry: expects `globalThis.studioMediaWasmHost` installed by
/// `native/studio_media/wasm/studio_media_wasm_host.js` after module init.
@JS('studioMediaWasmHost')
external JSObject? get _hostObject;

@JS('studioMediaWasmHost.abiVersion')
external int _abiVersion();

@JS('studioMediaWasmHost.mountBytes')
external void _mountBytes(String absPath, JSUint8Array bytes);

@JS('studioMediaWasmHost.unmountPath')
external void _unmountPath(String absPath);

@JS('studioMediaWasmHost.create')
external int _create(String namespace);

@JS('studioMediaWasmHost.close')
external int _close(int handle, String namespace);

@JS('studioMediaWasmHost.previewSync')
external String _previewSync(int handle, String namespace, String recipeJson);

@JS('studioMediaWasmHost.exportSync')
external String _exportSync(int handle, String namespace, String recipeJson);

@JS('studioMediaWasmHost.probeSync')
external String _probeSync(int handle, String namespace, String absPath);

@JS('JSON.stringify')
external String _jsonStringify(JSAny? value);

@JS('studioMediaWasmHost.capabilities')
external JSAny? _capabilities();

bool get wasmHostInstalled => _hostObject != null;

void _require() {
  if (_hostObject == null) {
    throw StateError('studioMediaWasmHost missing');
  }
}

int wasmAbiVersion() {
  _require();
  return _abiVersion();
}

void wasmMountBytes(String absPath, List<int> bytes) {
  _require();
  final u8 = bytes is Uint8List ? bytes : Uint8List.fromList(bytes);
  _mountBytes(absPath, u8.toJS);
}

void wasmUnmountPath(String absPath) {
  _require();
  _unmountPath(absPath);
}

int wasmCreate(String namespace) {
  _require();
  return _create(namespace);
}

int wasmClose(int handle, String namespace) {
  _require();
  return _close(handle, namespace);
}

String wasmCapabilitiesJson() {
  _require();
  return _jsonStringify(_capabilities());
}

String wasmPreviewSync(int handle, String namespace, String recipeJson) {
  _require();
  return _previewSync(handle, namespace, recipeJson);
}

String wasmExportSync(int handle, String namespace, String recipeJson) {
  _require();
  return _exportSync(handle, namespace, recipeJson);
}

String wasmProbeSync(int handle, String namespace, String absPath) {
  _require();
  return _probeSync(handle, namespace, absPath);
}
