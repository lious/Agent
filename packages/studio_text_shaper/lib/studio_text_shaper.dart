/// Shared I-010 text-shaping and glyph path (increment C.4).
///
/// Font loading and rasterization own outlines, composite glyphs, and
/// curve flattening. Shaping maps Unicode to glyph runs with advances
/// and licensed fallback. This package does not vendor FreeType or
/// HarfBuzz, does not claim deterministic OpenType / bidirectional
/// shaping, and does not open source-interval crop or MP4/preview
/// burn-in.
library;

export 'src/font_loader.dart';
export 'src/raster.dart';
export 'src/shaper.dart';
export 'src/text_graph.dart';
export 'src/types.dart';
