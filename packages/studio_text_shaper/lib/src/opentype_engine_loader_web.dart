import 'opentype_engine_api.dart';
import 'opentype_wasm_engine_web.dart';

/// On the Web, the default engine is the C.6 WASM module.
OpenTypeEngine defaultOpenTypeEngine() => OpenTypeWasmEngineWeb.instance();
