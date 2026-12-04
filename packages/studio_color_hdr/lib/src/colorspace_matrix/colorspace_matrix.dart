/// SDR colorspace-matrix planner (Increment 31.03).
///
/// Plans a deterministic FFmpeg 7.1.5 `colorspace` filter from a
/// caller-declared input/output matrix and range, or from one of the
/// four catalog presets. It does not read container `colorspace` /
/// `color_primaries` tags, invent an "auto-detect 601" path or shot
/// profile, emit a bare `colorspace` (local FFmpeg fails with
/// `Please specify output colorspace`), emit `enable=`, or fake this
/// path with `colormatrix`, `zscale`, `tonemap`, `limiter`, `eq` /
/// `curves` / `hue` / `colorbalance`, LUT, optical CPU looks or
/// white-balance. It does not expand into broadcast legalize or HDR
/// tone-map, and this increment does not provide a TV↔PC range-stretch
/// preset (not proven on local lavfi plates).
///
/// Filters were selected against this machine's FFmpeg 7.1.5 help
/// (`ffmpeg -h filter=colorspace`) and Phase 31 plan §2 / §31.03:
///   * Locked long-name key order (never mixed with `space` /
///     `ispace` or short aliases):
///     `colorspace=all=…:iall=…:range=…:irange=…:format=yuv420p`.
///   * Apply presets keep `irange=tv:range=tv`.
///   * `matrix_601_525_to_709`:
///     `colorspace=all=bt709:iall=smpte170m:range=tv:irange=tv:format=yuv420p`
///   * `matrix_601_625_to_709` nails `iall=bt601-6-625` (FFmpeg 7.1.5
///     accepts this `all`/`iall` token). `bt470bg` is a documented
///     equivalent that the catalog does not emit.
///   * `matrix_709_to_601_525`:
///     `colorspace=all=smpte170m:iall=bt709:range=tv:irange=tv:format=yuv420p`
///   * `report_only` omits the filter entirely and echoes the
///     declared matrix and range.
///   * An incomplete declaration returns
///     [insufficientColorspaceSpec] plus an empty graph.
///
/// This module does not run FFmpeg, does not import `dart:io`, and
/// does not replace or modify the existing denoise, deflicker,
/// broadcast legalize, scopes, look-match, batch-match, color-match
/// (including `ColorSpaceTransformSpec`), LUT, tone-map, optical,
/// qualifier, white-balance, sharpen, deband or deblock paths.
library;

export 'colorspace_matrix_codes.dart';
export 'colorspace_matrix_models.dart';
export 'colorspace_matrix_planner.dart';
export 'colorspace_matrix_preset.dart';
