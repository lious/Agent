/// Chroma-denoise planner (Increment 32.03).
///
/// Plans a deterministic FFmpeg 7.1.5 `chromanr` filter from a
/// caller-supplied `thres` or from one of the four catalog presets.
/// It does not invent a chroma-noise detection intensity, does not
/// read denoise diagnostic sidecars, emit `enable=`, or fake this
/// path with `hqdn3d`, `nlmeans`, `atadenoise`, `fftdnoiz`,
/// `dctdnoiz`, `vaguedenoiser`, `removegrain`, `median`, `cas`,
/// `fspp`, `gradfun`, `deband`, `deblock`, `unsharp` or `eq`. It
/// does not modify the existing `denoise/` planner and does not
/// share state keys with `denoise*`.
///
/// Filters were selected against this machine's FFmpeg 7.1.5 help
/// (`ffmpeg -h filter=chromanr`) and Phase 32 plan §2 / §32.03:
///   * Locked long-name key order (every key is written, even though
///     a bare `chromanr` is bit-identical to the defaults today):
///     `chromanr=thres=…:sizew=…:sizeh=…:stepw=…:steph=…:threy=…:threu=…:threv=…:distance=…`.
///   * `thres` belongs to `[1, 200]` (default `30`). Higher `thres`
///     is stronger chroma suppression.
///   * `sizew` / `sizeh` belong to `[1, 100]` (default `5`).
///   * `stepw` / `steph` belong to `[1, 50]` (default `1`).
///   * `threy` / `threu` / `threv` belong to `[1, 200]` (default `200`).
///   * `distance` is `manhattan` or `euclidean` (default `manhattan`).
///   * `chromanr_medium`:
///     `chromanr=thres=30:sizew=5:sizeh=5:stepw=1:steph=1:threy=200:threu=200:threv=200:distance=manhattan`
///   * `chromanr_mild`: same except `thres=20`.
///   * `chromanr_strong`: same except `thres=50`.
///   * `report_only` omits the filter entirely and echoes threshold
///     and size.
///   * An illegal threshold or unknown preset returns
///     [invalidChromanrSpec] plus an empty graph.
///
/// This module does not run FFmpeg, does not import `dart:io`, and
/// does not replace or modify the existing denoise, deflicker,
/// broadcast legalize, scopes, look-match, batch-match, color-match
/// (including `ColorSpaceTransformSpec`), LUT, tone-map, optical,
/// qualifier, white-balance, sharpen, deband, deblock or
/// colorspace-matrix paths. Workbench / state prefixes are
/// `chromaNr*` / `p32-chromanr-*`, never `denoise*`.
library;

export 'chromanr_codes.dart';
export 'chromanr_models.dart';
export 'chromanr_planner.dart';
export 'chromanr_preset.dart';
