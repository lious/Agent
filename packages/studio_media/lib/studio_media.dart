/// Conditional native media binding.
///
/// VM/desktop (default): DynamicLibrary + FFmpeg adapter (`studio_media_io.dart`).
/// Web (`dart.library.js_interop`): honest [ENGINE_BACKEND_UNAVAILABLE] stub —
/// no `dart:ffi` / `dart:io`. Product Web compose/export uses wasm
/// `WasmStudioMedia`, not [NativeMedia].
library;

export 'stream_document.dart';
export 'studio_media_io.dart'
    if (dart.library.js_interop) 'studio_media_stub.dart';
