/// Phase 32.04 standalone de-emphasis contracts, plus the
/// deterministic FFmpeg 7.1.5 `aemphasis` compiler.
/// Web-safe: no dart:io.
///
/// This library plans a caller-declared de-emphasis curve on a
/// single program stream using FFmpeg `aemphasis` with
/// `mode=reproduction`. Catalogued apply presets cover CD, RIAA,
/// 75 µs FM, and 50 µs FM. It is not dialogue-cleanup
/// (`outdoor_wind_rumble` or any other cleanup composite), not
/// the embedded EQ inside stems / voice_enhance / fx_chain, not
/// standalone rumble `highpass` (`rumble_cut_40` /
/// `rumble_cut_80` / `rumble_cut_120`), not standalone hiss
/// `lowpass` (`hiss_cut_8k` / `hiss_cut_10k` / `hiss_cut_12k`),
/// not standalone mains-hum `bandreject` (`hum_notch_50` /
/// `hum_notch_60` / `hum_notch_50_harmonics`), not `treble` /
/// `bass` / `equalizer` / `firequalizer` / `asubcut`, not
/// `dialoguenhance` (that filter turns stereo or mono into a
/// 3.0 layout), not `deesser`, not pulse `adeclick`, not
/// limiter-repair `adeclip`, not cut-point `acrossfade` /
/// `afade`, not program bookend `afade`, not `loudnorm`, not
/// `adelay`, and not a room-tone bed. The planner never forges
/// emphasis-detection timestamps, never reads a
/// dialogue-cleanup or loudness profile to guess the curve,
/// never treats a bare `aemphasis` (FFmpeg 7.1.5 defaults are
/// `mode=reproduction` and `type=cd`, which change PCM) as
/// `report_only` or a no-op, never emits `mode=production`
/// pre-emphasis as an apply preset, and never runs FFmpeg.
///
/// Callers opt in by compiling an [AemphasisPlan].
library;

export 'aemphasis_error.dart';
export 'aemphasis_filter.dart';
export 'aemphasis_input.dart';
export 'aemphasis_plan.dart';
export 'aemphasis_planner.dart';
export 'aemphasis_preset.dart';
export 'aemphasis_preset_id.dart';
export 'aemphasis_warning.dart';
