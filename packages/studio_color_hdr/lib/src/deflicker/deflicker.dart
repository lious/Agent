/// Frame-to-frame deflicker planner (Increment 25.03).
///
/// Plans a deterministic FFmpeg 7.1.5 `deflicker` filter that removes
/// temporal luminance flicker (interview lights, timelapse exposure
/// pumping, archival lamp flicker). It does not legalize a range,
/// apply a LUT, tone-map, or run a spatial denoiser.
///
/// Filters were selected against this machine's FFmpeg 7.1.5 help
/// (`ffmpeg -h filter=deflicker`):
///   * `deflicker` is the only filter this planner emits.
///   * `size` / `s` is the sliding window, inclusive range 2–129
///     (FFmpeg default 5).
///   * `mode` / `m` is one of `am`, `gm`, `hm`, `qm`, `cm`, `pm`,
///     `median` (FFmpeg default `am`).
///   * `bypass` exists and would leave frames unchanged, but
///     `report_only` and weak-flicker paths omit the filter
///     entirely so no pixel path is invoked.
///
/// This module does not run FFmpeg, does not import `dart:io`, and
/// does not replace or modify the existing scopes analyzer, broadcast
/// legalize, look-match, LUT or tone-map paths. Optional per-frame
/// luma summaries are consumed read-only.
library;

export 'deflicker_codes.dart';
export 'deflicker_models.dart';
export 'deflicker_planner.dart';
export 'deflicker_preset.dart';
