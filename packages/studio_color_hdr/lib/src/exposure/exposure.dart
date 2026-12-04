/// Exposure-compensation planner (Increment 34.03).
///
/// Plans a deterministic FFmpeg 7.1.5 `exposure` filter from a
/// caller-declared `exposure` EV (`[-3, 3]`) and optional `black`
/// (`[-1, 1]`, default 0) or from one of the four catalog presets.
/// It does not invent an automatic exposure meter, does not emit
/// `enable=`, and does not fake this path with `eq`, `vibrance`,
/// `curves`, `hue` or `colorbalance`. It does not modify the
/// existing `chromashift/` or `chromanr/` planners and does not
/// share state keys with `chromaShift*`, `chromaNr*` or
/// `denoise*`.
///
/// Filters were selected against this machine's FFmpeg 7.1.5 help
/// (`ffmpeg -h filter=exposure`) and Phase 34 plan §34.03:
///   * Locked long-name key order (every key is written; a bare
///     `exposure` and `exposure=0:black=0` are *not* identity and
///     cannot count as "already compensated with an unchanged
///     picture"):
///     `exposure=exposure=…:black=…`.
///   * `exposure` belongs to `[-3, 3]`. `black` belongs to
///     `[-1, 1]` (default `0`). Values are never clamped.
///   * `exposure_plus_half`:
///     `[0:v]exposure=exposure=0.5:black=0[vout]`
///   * `exposure_plus_1`:
///     `[0:v]exposure=exposure=1:black=0[vout]`
///   * `exposure_minus_1`:
///     `[0:v]exposure=exposure=-1:black=0[vout]`
///   * `report_only` omits the filter entirely and echoes the
///     declared exposure / black and frame size.
///   * Missing declaration and no preset, or `exposure=0` and
///     `black=0`, returns [insufficientExposureSpec] plus an empty
///     graph. That path is not `report_only`.
///   * An out-of-range or non-finite value, or an unknown preset,
///     returns [invalidExposureSpec] plus an empty graph.
///
/// This module does not run FFmpeg, does not import `dart:io`, and
/// does not replace or modify the existing chromashift, chromanr,
/// denoise, deflicker, broadcast legalize, colorspace-matrix,
/// deband, deblock, sharpen, white-balance, optical, look-match,
/// color-match, tone-map or LUT paths. Workbench / state prefixes
/// are `exposureComp*` / `p34-exposure-*`, never `chromaShift*`,
/// `chromaNr*` or `denoise*`. The workbench default suggestion is
/// `exposure_plus_half`.
library;

export 'exposure_codes.dart';
export 'exposure_models.dart';
export 'exposure_planner.dart';
export 'exposure_preset.dart';
