/// Selective color-hold planner (Increment 35.03).
///
/// Plans a deterministic FFmpeg 7.1.5 `colorhold` sandwich from a
/// caller-declared key color, `similarity` (`(0, 1]`) and `blend`
/// (`[0, 1]`) or from one of the three catalog presets. It does not
/// invent an automatic key-color detector, does not emit `enable=`,
/// and does not fake this path with `selectivecolor`, `eq`, `hue`,
/// `vibrance`, `colorbalance` or `chromashift`. It does not modify
/// the existing `exposure/` or `chromashift/` planners and does not
/// share state keys with `exposureComp*`, `chromaShift*`,
/// `chromaNr*` or `denoise*`.
///
/// Filters were selected against this machine's FFmpeg 7.1.5 help
/// (`ffmpeg -h filter=colorhold`) and Phase 35 plan §35.03:
///   * Locked sandwich (every key is written; a bare `colorhold`
///     and `color=black:similarity=1:blend=1` are *not* identity
///     and cannot count as "already applied with an unchanged
///     picture"):
///     `format=gbrp,colorhold=color=…:similarity=…:blend=…,format=yuv420p`.
///   * `similarity` belongs to `(0, 1]`. `blend` belongs to
///     `[0, 1]`. Values are never clamped. Omitting `format=gbrp`
///     yields a different SHA than the locked sandwich.
///   * `colorhold_red`:
///     `[0:v]format=gbrp,colorhold=color=red:similarity=0.3:blend=0.0,format=yuv420p[vout]`
///   * `colorhold_blue`:
///     `[0:v]format=gbrp,colorhold=color=blue:similarity=0.3:blend=0.0,format=yuv420p[vout]`
///   * `report_only` omits the filter entirely and echoes the
///     declared color / similarity / blend and frame size.
///   * Missing key color and no preset returns
///     [insufficientColorholdSpec] plus an empty graph. That path
///     is not `report_only`.
///   * An out-of-range or non-finite value, empty color, or an
///     unknown preset returns [invalidColorholdSpec] plus an empty
///     graph.
///
/// This module does not run FFmpeg, does not import `dart:io`, and
/// does not replace or modify the existing exposure, chromashift,
/// chromanr, denoise, deflicker, broadcast legalize,
/// colorspace-matrix, deband, deblock, sharpen, white-balance,
/// optical, look-match, color-match, tone-map or LUT paths.
/// Workbench / state prefixes are `colorHold*` /
/// `p35-colorhold-*`, never `exposureComp*`, `chromaShift*` or
/// `chromaNr*`. The workbench default suggestion is
/// `colorhold_red`.
library;

export 'colorhold_codes.dart';
export 'colorhold_models.dart';
export 'colorhold_planner.dart';
export 'colorhold_preset.dart';
