/// Phase 33.04 standalone stereo-widening contracts, plus the
/// deterministic FFmpeg 7.1.5 `extrastereo` compiler.
/// Web-safe: no dart:io.
///
/// This library plans a caller-declared difference coefficient
/// `m` on a single stereo program stream using FFmpeg
/// `extrastereo`. Catalogued apply presets cover a mild widen
/// (`m=1.5`) and a strong widen (`m=2.5`). It is not
/// `dialoguenhance` (that filter turns stereo or mono into a 3.0
/// layout), not `stereowiden` / `crossfeed` / `bs2b` /
/// `stereotools`, not standalone de-emphasis `aemphasis`, not
/// rumble `highpass`, not hiss `lowpass`, not mains-hum
/// `bandreject`, not dialogue-cleanup, not pulse `adeclick`,
/// not limiter-repair `adeclip`, not program bookend `afade`,
/// not `loudnorm`, and not `adelay`. The planner only accepts
/// a 2-channel stereo layout: feeding mono into
/// `extrastereo=m=1.5:c=1` on this 7.1.5 binary silently
/// becomes 2 ch, so non-stereo layouts are rejected before
/// FFmpeg would change the layout. It never treats `m=1`
/// (bit-identical identity on this box) or a missing `m` with
/// no preset as “already widened”, never treats a bare
/// `extrastereo` (FFmpeg 7.1.5 defaults are `m=2.5` and
/// `c=1`, which change PCM: peak −30.060426 → −23.342636 dB)
/// as `report_only` or a no-op, never emits `enable=`, never
/// clamps an out-of-window `m`, and never runs FFmpeg.
///
/// Callers opt in by compiling an [ExtrastereoPlan].
library;

export 'extrastereo_error.dart';
export 'extrastereo_filter.dart';
export 'extrastereo_input.dart';
export 'extrastereo_plan.dart';
export 'extrastereo_planner.dart';
export 'extrastereo_preset.dart';
export 'extrastereo_preset_id.dart';
export 'extrastereo_warning.dart';
