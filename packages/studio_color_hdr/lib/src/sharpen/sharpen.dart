/// Unsharp sharpen planner (Increment 28.03).
///
/// Plans a deterministic FFmpeg 7.1.5 `unsharp` filter from a
/// caller-supplied (or catalogued) luma / chroma matrix and amount.
/// It does not detect sharpening strength, invent a detection score,
/// emit `hqdn3d` / `nlmeans` / `eq` / `curves` / `colorbalance`, or
/// run look-match, LUT, tone-map, optical CPU looks, white-balance,
/// denoise, deflicker or broadcast legalize.
///
/// Filters were selected against this machine's FFmpeg 7.1.5 help
/// (`ffmpeg -h filter=unsharp`) and a live init probe:
///   * `lx` / `ly` / `cx` / `cy` 3–23 (default 5). Even sizes are
///     rejected natively (`Invalid even size`); this planner clamps
///     into `[3, 23]` and then snaps evens down to the previous odd.
///   * After odd-clamping, FFmpeg 7.1.5 still rejects a pair when
///     `(floor(x/2)+floor(y/2))*2 > 25`. The planner then shrinks
///     the larger side (Y when tied) by 2 until the span is legal.
///   * `la` / `ca` belong to `[-2, 5]` (defaults 1 and 0).
///   * `report_only` omits the filter entirely so no pixel path runs.
///   * A negative amount is mild soften on the same `unsharp` path,
///     not a new denoise planner.
///
/// This module does not run FFmpeg, does not import `dart:io`, and
/// does not replace or modify the existing denoise, deflicker,
/// broadcast legalize, scopes, look-match, white-balance, LUT or
/// tone-map paths.
library;

export 'sharpen_codes.dart';
export 'sharpen_models.dart';
export 'sharpen_planner.dart';
export 'sharpen_preset.dart';
