/// Non-JS backends cannot call the browser/Node Emscripten host.
bool get wasmHostInstalled => false;

int wasmAbiVersion() =>
    throw UnsupportedError('studioMediaWasmHost unavailable');

void wasmMountBytes(String absPath, List<int> bytes) =>
    throw UnsupportedError('studioMediaWasmHost unavailable');

void wasmUnmountPath(String absPath) =>
    throw UnsupportedError('studioMediaWasmHost unavailable');

int wasmCreate(String namespace) =>
    throw UnsupportedError('studioMediaWasmHost unavailable');

int wasmClose(int handle, String namespace) =>
    throw UnsupportedError('studioMediaWasmHost unavailable');

String wasmCapabilitiesJson() =>
    throw UnsupportedError('studioMediaWasmHost unavailable');

String wasmPreviewSync(int handle, String namespace, String recipeJson) =>
    throw UnsupportedError('studioMediaWasmHost unavailable');

String wasmExportSync(int handle, String namespace, String recipeJson) =>
    throw UnsupportedError('studioMediaWasmHost unavailable');

String wasmProbeSync(int handle, String namespace, String absPath) =>
    throw UnsupportedError('studioMediaWasmHost unavailable');
