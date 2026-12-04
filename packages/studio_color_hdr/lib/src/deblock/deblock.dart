/// Deblock planner (Increment 30.03).
///
/// Plans a deterministic FFmpeg 7.1.5 `deblock` filter from
/// caller-supplied (or catalogued) `filter` / `block` / `alpha` /
/// `beta` / `gamma` / `delta` and optional `planes`. It does not
/// detect blocking, invent a block-artifact strength, emit
/// `deband` / `hqdn3d` / `nlmeans` / `unsharp` / `eq` / `curves` /
/// `hue` / `colorbalance` / `deflicker`, run LUT / tone-map /
/// optical CPU looks / white-balance, or expand into `deband`.
///
/// Filters were selected against this machine's FFmpeg 7.1.5 help
/// (`ffmpeg -h filter=deblock`) and Phase 30 plan §2:
///   * `filter` is `weak` (0) or `strong` (1). The native default
///     is `strong`. This planner never emits the numeric alias.
///   * `block` belongs to `[4, 512]` (default `8`).
///   * `alpha` / `beta` / `gamma` / `delta` each belong to
///     `[0, 1]` (defaults `0.098` / `0.05` / `0.05` / `0.05`).
///   * `planes` belongs to `[0, 15]` (default `15`) and is omitted
///     from the graph when the resolved value is the default, so
///     FFmpeg keeps its native default.
///   * Locked long-name key order (never mixed with short aliases):
///     `deblock=filter=…:block=…:alpha=…:beta=…:gamma=…:delta=…`,
///     with `:planes=…` appended only when it is not `15`.
///   * `report_only` omits the filter entirely so no pixel path
///     runs.
///   * Catalog `strong_deblock` keeps `filter=strong:block=8` and
///     slightly raises thresholds to `alpha=0.15`,
///     `beta=gamma=delta=0.08`, still inside `[0, 1]`.
///
/// This module does not run FFmpeg, does not import `dart:io`, and
/// does not replace or modify the existing denoise, deflicker,
/// broadcast legalize, scopes, look-match, batch-match, color-match,
/// LUT, tone-map, optical, qualifier, white-balance, sharpen or
/// deband paths.
library;

export 'deblock_codes.dart';
export 'deblock_models.dart';
export 'deblock_planner.dart';
export 'deblock_preset.dart';
