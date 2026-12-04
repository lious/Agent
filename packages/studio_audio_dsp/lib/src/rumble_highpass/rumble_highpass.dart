/// Phase 29.04 standalone rumble highpass contracts, plus the
/// deterministic FFmpeg 7.1.5 `highpass` compiler.
/// Web-safe: no dart:io.
///
/// This library plans a caller-supplied low-frequency cutoff on a
/// single program stream using one FFmpeg `highpass` stage, with four
/// catalogued presets. It is not dialogue-cleanup
/// (`outdoor_wind_rumble` or any other cleanup composite), not the
/// embedded highpass inside stems / voice_enhance / fx_chain, not
/// pulse `adeclick`, not limiter-repair `adeclip`, not cut-point
/// `acrossfade` / `afade`, not program bookend `afade`, not
/// `loudnorm`, not `adelay`, and not a room-tone bed. The planner
/// never forges rumble-detection timestamps, never reads a
/// dialogue-cleanup diagnostic profile, never treats FFmpeg's
/// default 3000 Hz or a speech-isolation high as a rumble preset,
/// and never runs FFmpeg.
///
/// Callers opt in by compiling a [RumbleHighpassPlan].
library;

export 'rumble_highpass_error.dart';
export 'rumble_highpass_filter.dart';
export 'rumble_highpass_input.dart';
export 'rumble_highpass_plan.dart';
export 'rumble_highpass_planner.dart';
export 'rumble_highpass_preset.dart';
export 'rumble_highpass_preset_id.dart';
export 'rumble_highpass_warning.dart';
