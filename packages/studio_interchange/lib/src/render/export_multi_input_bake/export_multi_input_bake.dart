/// Web-safe multi-input finisher-bake homogeneity preflight (Phase 38.01).
///
/// Decides whether a non-empty Phase 36 bake graph may be hung on a
/// concat-demuxer multi-input encode. Does not invent filter semantics
/// and does not run FFmpeg / ffprobe (IO probing lives in media_cache).
library;

export 'export_multi_input_bake_models.dart';
export 'export_multi_input_bake_plan.dart';
export 'export_multi_input_bake_planner.dart';
