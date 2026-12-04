/// Phase 26.04 limiter-repair / clip-restore contracts, plus the
/// deterministic FFmpeg 7.1.5 `adeclip` compiler.
/// Web-safe: no dart:io.
///
/// This library plans a full-segment `adeclip` pass that repairs
/// clipped dialogue or location-sound waveforms, using one of four
/// catalogued presets. It is not pulse `adeclick`, not an editorial
/// cut-point `acrossfade` / `afade`, not loudness conformity
/// (`loudnorm`), and not a limiter ceiling. When the caller does not
/// supply an already-measured true peak the planner still runs a
/// full-segment repair and emits `clip_peak_unmeasured`; it never
/// forges clip-detection timestamps. It does not run FFmpeg and does
/// not import dart:io. Callers opt in by compiling an [AdeclipPlan].
library;

export 'adeclip_filter.dart';
export 'adeclip_input.dart';
export 'adeclip_overlap_method.dart';
export 'adeclip_plan.dart';
export 'adeclip_planner.dart';
export 'adeclip_preset.dart';
export 'adeclip_preset_id.dart';
export 'adeclip_warning.dart';
