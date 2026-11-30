/// Shared I-010 text-shaping and glyph path.
///
/// Increment C.4 is a bounded cmap + metrics shaper plus CPU scanline
/// rasterization. Increment C.5 attaches a Linux FreeType + HarfBuzz
/// backend (FriBidi itemizes bidirectional runs) and a CPU/GPU SDF
/// path for sharp glyphs, stroke, blur, and shadow. Increment C.6
/// attaches a wasm32 FreeType + HarfBuzz + FriBidi engine to the same
/// Dart contract so Web can exercise the same shaping APIs. Font
/// loading and rasterization still own outlines, composites, and
/// curve flattening; HarfBuzz owns OpenType GSUB/GPOS, ligatures, and
/// marks.
///
/// I-010 stays partial. Source-interval crop and MP4/preview burn-in
/// stay closed. Determinism is claimed only for the same inputs and
/// the same recorded engine/fonts (including the recorded WASM
/// versions on the C.6 path), not for bit-identical GPU rasters or
/// lossless arbitrary ASS effects.
library;

export 'src/font_loader.dart';
export 'src/opentype_engine.dart';
export 'src/opentype_engine_api.dart';
export 'src/opentype_shaper.dart';
export 'src/opentype_wasm_engine.dart';
export 'src/raster.dart';
export 'src/sdf.dart';
export 'src/shaper.dart';
export 'src/text_graph.dart';
export 'src/types.dart';
