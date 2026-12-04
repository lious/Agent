/// Phase 30.04 standalone hiss lowpass contracts, plus the
/// deterministic FFmpeg 7.1.5 `lowpass` compiler.
/// Web-safe: no dart:io.
///
/// This library plans a caller-supplied high-frequency cutoff on a
/// single program stream using one FFmpeg `lowpass` stage, with four
/// catalogued presets. It is not dialogue-cleanup
/// (`outdoor_wind_rumble` or any other cleanup composite), not the
/// embedded lowpass inside stems / voice_enhance / fx_chain, not
/// standalone rumble `highpass` (`rumble_cut_40` / `rumble_cut_80` /
/// `rumble_cut_120`), not `deesser`, not pulse `adeclick`, not
/// limiter-repair `adeclip`, not cut-point `acrossfade` / `afade`,
/// not program bookend `afade`, not `loudnorm`, not `adelay`, and
/// not a room-tone bed. The planner never forges hiss-detection
/// timestamps, never reads a dialogue-cleanup diagnostic profile,
/// never treats FFmpeg's default 500 Hz or a telephone-bandwidth
/// lowpass as a hiss preset, and never runs FFmpeg.
///
/// Callers opt in by compiling a [HissLowpassPlan].
library;

export 'hiss_lowpass_error.dart';
export 'hiss_lowpass_filter.dart';
export 'hiss_lowpass_input.dart';
export 'hiss_lowpass_plan.dart';
export 'hiss_lowpass_planner.dart';
export 'hiss_lowpass_preset.dart';
export 'hiss_lowpass_preset_id.dart';
export 'hiss_lowpass_warning.dart';
