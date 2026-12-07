/// Phase 35.04 standalone program-silence-pad contracts, plus
/// the deterministic FFmpeg 7.1.5 `apad` compiler.
/// Web-safe: no dart:io.
///
/// This library plans a caller-declared or catalogued
/// `pad_dur` / `whole_dur` silence pad on a single mono or
/// stereo program stream using FFmpeg `apad`. Catalogued apply
/// presets cover a one-second append (`pad_dur=1`) and a
/// four-second whole-duration target (`whole_dur=4`). It is
/// not ducking's internal fixed `apad=pad_dur=1.0`, not
/// `loudnorm` / `dynaudnorm` / `alimiter` / `atrim`, not
/// `extrastereo`, and not a bare `apad` (this 7.1.5 binary
/// pads forever until an outer `-t`). The planner accepts mono
/// and stereo and never changes sample rate or channel count.
/// It never treats a missing pad declaration or `pad_dur=0`
/// (bit-identical identity on this box) as “already padded”,
/// never emits `enable=` / `pad_len` / `whole_len` /
/// `packet_size`, never mixes `pad_dur` and `whole_dur` in
/// one graph, never clamps an out-of-range value, and never
/// runs FFmpeg.
///
/// Callers opt in by compiling an [ApadPlan].
library;

export 'apad_error.dart';
export 'apad_filter.dart';
export 'apad_input.dart';
export 'apad_plan.dart';
export 'apad_planner.dart';
export 'apad_preset.dart';
export 'apad_preset_id.dart';
export 'apad_warning.dart';
