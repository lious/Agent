/// Phase 31.04 standalone mains-hum notch contracts, plus the
/// deterministic FFmpeg 7.1.5 `bandreject` compiler.
/// Web-safe: no dart:io.
///
/// This library plans a caller-supplied mains-hum notch on a single
/// program stream using one or more FFmpeg `bandreject` stages, with
/// catalogued 50 Hz / 60 Hz presets and an optional odd-harmonics
/// chain. It is not dialogue-cleanup (`outdoor_wind_rumble` or any
/// other cleanup composite), not the embedded EQ inside stems /
/// voice_enhance / fx_chain, not standalone rumble `highpass`
/// (`rumble_cut_40` / `rumble_cut_80` / `rumble_cut_120`), not
/// standalone hiss `lowpass` (`hiss_cut_8k` / `hiss_cut_10k` /
/// `hiss_cut_12k`), not `deesser`, not pulse `adeclick`, not
/// limiter-repair `adeclip`, not cut-point `acrossfade` / `afade`,
/// not program bookend `afade`, not `loudnorm`, not `adelay`, not
/// a room-tone bed, and not a general mid-frequency notch. The
/// planner never forges hum-detection timestamps, never reads a
/// dialogue-cleanup diagnostic profile, never treats FFmpeg's
/// default 3000 Hz `bandreject` or any mid-frequency notch as a
/// mains preset, and never runs FFmpeg.
///
/// Callers opt in by compiling a [MainsHumNotchPlan].
library;

export 'mains_hum_notch_error.dart';
export 'mains_hum_notch_filter.dart';
export 'mains_hum_notch_input.dart';
export 'mains_hum_notch_plan.dart';
export 'mains_hum_notch_planner.dart';
export 'mains_hum_notch_preset.dart';
export 'mains_hum_notch_preset_id.dart';
export 'mains_hum_notch_warning.dart';
