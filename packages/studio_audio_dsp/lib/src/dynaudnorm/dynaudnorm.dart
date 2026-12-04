/// Phase 34.04 standalone dynamic-loudness-normalization
/// contracts, plus the deterministic FFmpeg 7.1.5
/// `dynaudnorm` compiler.
/// Web-safe: no dart:io.
///
/// This library plans a caller-declared or catalogued
/// `framelen` / `gausssize` / `peak` / `maxgain` (and optional
/// `targetrms`) window on a single mono or stereo program
/// stream using FFmpeg `dynaudnorm`. Catalogued apply presets
/// cover a mild normalize (`maxgain=10`) and a strong
/// normalize (`maxgain=100`), both on the locked short window
/// `framelen=100:gausssize=3`. It is not program-level
/// `loudnorm` (a single `loudnorm=I=-16:LRA=11:TP=-1.5` on
/// this 7.1.5 binary raises 48 kHz to 192000 Hz), not
/// `alimiter` / `asoftclip` / `speechnorm` / `silenceremove`,
/// not `extrastereo`, not de-emphasis `aemphasis`, not rumble
/// `highpass`, not hiss `lowpass`, not mains-hum
/// `bandreject`, and not dialogue-cleanup. The planner
/// accepts mono and stereo and never changes sample rate or
/// channel count. It never treats a missing window or peak
/// specification with no preset as “already normalized”,
/// never treats a bare `dynaudnorm` or the binary default
/// window `framelen=500:gausssize=31` (bit-identical identity
/// on the official 3 s board because the default Gaussian
/// window is about 15.5 s) as `report_only` or as proof of
/// apply on that board, never emits `enable=` / `channels` /
/// `overlap` / `curve`, never emits short aliases, never
/// clamps an out-of-range or even window, and never runs
/// FFmpeg.
///
/// Callers opt in by compiling a [DynaudnormPlan].
library;

export 'dynaudnorm_error.dart';
export 'dynaudnorm_filter.dart';
export 'dynaudnorm_input.dart';
export 'dynaudnorm_plan.dart';
export 'dynaudnorm_planner.dart';
export 'dynaudnorm_preset.dart';
export 'dynaudnorm_preset_id.dart';
export 'dynaudnorm_warning.dart';
