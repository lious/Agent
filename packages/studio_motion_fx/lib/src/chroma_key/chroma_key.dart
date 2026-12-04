/// Deterministic chroma-key / despill planner.
///
/// Compiles screen color, similarity, blend, edge shrink and despill
/// strength into reproducible FFmpeg `chromakey` / `colorkey` graphs
/// with a `despill` + `colorchannelmixer` spill-suppression chain,
/// canonical JSON and a Markdown summary. This module is not a
/// substitute for SAM / BiRefNet portrait matting. Web-safe: no
/// `dart:io`.
library;

export 'chroma_key_color.dart';
export 'chroma_key_enums.dart';
export 'chroma_key_exceptions.dart';
export 'chroma_key_plan.dart';
export 'chroma_key_planner.dart';
export 'chroma_key_preset.dart';
export 'chroma_key_request.dart';
