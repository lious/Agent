/// Phase 23.01 dub / VO timing-conform contracts, plus the
/// deterministic FFmpeg 7.1.5 segmented `atempo` compiler.
/// Web-safe: no dart:io.
///
/// This library plans a pitch-preserving tempo change that fits an
/// already-measured dub or voice-over into a picture or subtitle
/// window, using one of four catalogued presets. When the caller
/// supplies segmented cue windows it distributes stretch and squeeze
/// so later cue ends stay on their target landings; it never invents
/// ASR or word-level timings. It does not run FFmpeg, does not import
/// dart:io, and does not perform loudness conformity. Callers opt in
/// by compiling a [DubConformPlan].
library;

export 'dub_conform_atempo.dart';
export 'dub_conform_cue.dart';
export 'dub_conform_filter.dart';
export 'dub_conform_input.dart';
export 'dub_conform_plan.dart';
export 'dub_conform_planner.dart';
export 'dub_conform_preset.dart';
export 'dub_conform_preset_id.dart';
export 'dub_conform_segment_plan.dart';
export 'dub_conform_units.dart';
export 'dub_conform_warning.dart';
