/// Video denoise planner (Increment 26.03).
///
/// Plans a deterministic FFmpeg 7.1.5 denoiser filter that removes
/// capture noise on interview, run-and-gun, and archival footage.
/// It does not legalize a range, apply a LUT, tone-map, or run
/// frame-to-frame deflicker.
///
/// Filters were selected against this machine's FFmpeg 7.1.5 help
/// (`ffmpeg -h filter=hqdn3d` / `ffmpeg -h filter=nlmeans`):
///   * Default repair path emits `hqdn3d` with
///     `luma_spatial` / `chroma_spatial` / `luma_tmp` / `chroma_tmp`
///     (each a double from 0 to DBL_MAX; FFmpeg default 0).
///   * `archival_nlmeans` emits the heavier `nlmeans` with
///     `s` 1–30 (default 1), `p`/`pc` 0–99 (default 7/0),
///     `r`/`rc` 0–99 (default 15/0).
///   * `report_only` and weak-noise paths omit the filter entirely
///     so no pixel path is invoked.
///
/// This module does not run FFmpeg, does not import `dart:io`, and
/// does not replace or modify the existing deflicker, broadcast
/// legalize, scopes, look-match, LUT or tone-map paths. An optional
/// noise-intensity hint is consumed read-only.
library;

export 'denoise_codes.dart';
export 'denoise_models.dart';
export 'denoise_planner.dart';
export 'denoise_preset.dart';
