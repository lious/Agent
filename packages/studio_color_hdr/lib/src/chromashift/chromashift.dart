/// Chroma-shift planner (Increment 33.03).
///
/// Plans a deterministic FFmpeg 7.1.5 `chromashift` filter from
/// caller-declared integer `cbh` / `cbv` / `crh` / `crv` shifts or
/// from one of the three catalog presets. It does not invent an
/// automatic chromatic-aberration detection, does not emit
/// `enable=`, and does not fake this path with `rgbashift`,
/// `lenscorrection`, `eq`, `hue`, `chromanr` or `hqdn3d`. It does
/// not modify the existing `chromanr/` or `denoise/` planners and
/// does not share state keys with `chromaNr*` or `denoise*`.
///
/// Filters were selected against this machine's FFmpeg 7.1.5 help
/// (`ffmpeg -h filter=chromashift`) and Phase 33 plan §33.03:
///   * Locked long-name key order (every key is written; a bare
///     `chromashift` and all-zero + `edge=smear` are bit-identical
///     identity and cannot count as "already shifted"):
///     `chromashift=cbh=…:cbv=…:crh=…:crv=…:edge=…`.
///   * `cbh` / `cbv` / `crh` / `crv` belong to `[-255, 255]`
///     (default `0`). Values are never clamped.
///   * `edge` is `smear` or `wrap` (default `smear`). Catalog
///     presets lock `smear`.
///   * `chroma_shift_mild`:
///     `[0:v]chromashift=cbh=2:cbv=0:crh=-2:crv=0:edge=smear[vout]`
///   * `chroma_shift_strong`:
///     `[0:v]chromashift=cbh=8:cbv=0:crh=-8:crv=0:edge=smear[vout]`
///   * `report_only` omits the filter entirely and echoes the four
///     shifts, `edge` and frame size.
///   * Missing all four shifts and no preset, or a zero vector,
///     returns [insufficientChromashiftSpec] plus an empty graph.
///   * An out-of-range shift, illegal `edge`, or unknown preset
///     returns [invalidChromashiftSpec] plus an empty graph.
///
/// This module does not run FFmpeg, does not import `dart:io`, and
/// does not replace or modify the existing chromanr, denoise,
/// deflicker, broadcast legalize, colorspace-matrix, deband,
/// deblock, sharpen, white-balance, optical, look-match,
/// color-match, tone-map or LUT paths. Workbench / state prefixes
/// are `chromaShift*` / `p33-chromashift-*`, never `chromaNr*` or
/// `denoise*`.
library;

export 'chromashift_codes.dart';
export 'chromashift_models.dart';
export 'chromashift_planner.dart';
export 'chromashift_preset.dart';
