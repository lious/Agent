/// Web entry for the I-010 text-shaping path.
///
/// Increment C.6 attaches a wasm32 FreeType + HarfBuzz + FriBidi engine
/// to the same Dart contract as the Linux backend. This library avoids
/// `dart:ffi` / `dart:io` so it can be compiled with dart2js. Official
/// Linux tests exercise the same wasm module through the Node host in
/// `studio_text_shaper.dart` rather than through this barrel.
///
/// I-010 stays partial. Source-interval crop and MP4/preview burn-in
/// stay closed. Determinism is claimed only for the same inputs and
/// the same recorded WASM/engine versions.
library;

export 'src/font_loader.dart';
export 'src/opentype_engine_api.dart';
export 'src/opentype_shaper.dart';
export 'src/opentype_wasm_engine_web.dart';
export 'src/raster.dart';
export 'src/sdf.dart';
export 'src/shaper.dart';
export 'src/text_graph.dart';
export 'src/types.dart';
