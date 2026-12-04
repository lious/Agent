/// Phase 28.04 generic A/V delay contracts, plus the deterministic
/// FFmpeg 7.1.5 `adelay` compiler.
/// Web-safe: no dart:io.
///
/// This library plans a caller-supplied millisecond audio delay on a
/// single program stream using FFmpeg `adelay`, with four catalogued
/// presets. It is not cut-point `acrossfade` / `afade`, not program
/// bookend `afade`, not pulse `adeclick`, not limiter-repair
/// `adeclip`, not loudness conformity (`loudnorm`), not a limiter,
/// not a rumble `highpass`, not a room-tone bed, and not the
/// embedded delay pads inside `multicam_sync` / `dub_conform` /
/// `retime` / `broll_insert`. The planner never forges A/V offset
/// detection timestamps, never silently emits a no-op `adelay=0`
/// as a successful "already aligned" path, and never runs FFmpeg.
///
/// Compensation direction (口播补偿方向): a **positive** audio delay
/// shifts audio later relative to picture by N ms. That is the
/// common talk-track compensation when the picture path is later
/// than the audio path (delay audio to wait for picture). It does
/// not pull already-late audio earlier. Negative delay (audio ahead
/// of picture) is out of scope for Phase 28: FFmpeg 7.1.5 `adelay`
/// rejects negative values, and this planner returns an empty graph
/// with `negative_delay_unsupported` rather than inventing an
/// `atrim`+pad substitute. Callers opt in by compiling an
/// [AvDelayPlan].
library;

export 'av_delay_error.dart';
export 'av_delay_filter.dart';
export 'av_delay_input.dart';
export 'av_delay_plan.dart';
export 'av_delay_planner.dart';
export 'av_delay_preset.dart';
export 'av_delay_preset_id.dart';
export 'av_delay_warning.dart';
