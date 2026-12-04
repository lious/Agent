/// Deband planner (Increment 29.03).
///
/// Plans a deterministic FFmpeg 7.1.5 `deband` filter from
/// caller-supplied (or catalogued) plane thresholds, `range`, `blur`
/// and `coupling`. It does not detect banding, invent a banding
/// strength, emit `hqdn3d` / `nlmeans` / `unsharp` / `eq` / `curves`
/// / `hue` / `colorbalance` / `deflicker`, run LUT / tone-map /
/// optical CPU looks / white-balance, or expand into `deblock`.
///
/// Filters were selected against this machine's FFmpeg 7.1.5 help
/// (`ffmpeg -h filter=deband`) and a live init probe:
///   * `1thr`–`4thr` belong to `[3e-05, 0.5]` (default `0.02`).
///   * `range` is accepted natively from `INT_MIN` to `INT_MAX`
///     (default `16`). This planner clamps into the dart2js-safe,
///     frame-bounded window `[-65535, 65535]`, a verified-accepted
///     subset. A positive value is FFmpeg's random-within-range
///     distance; a negative value is an exact pixel distance. This
///     planner does not invent an automatic range.
///   * `blur` and `coupling` are booleans (defaults true and false)
///     and are emitted as `1` / `0`.
///   * `direction` is not a caller input of Increment 29.03 and is
///     omitted from the graph so FFmpeg keeps its native `2*PI`
///     default. The help text displays that bound as `6.28319`,
///     which this machine rejects as slightly above `2*PI`.
///   * Locked long-name key order (help order of caller-controlled
///     options, never mixed with short aliases `r` / `b` / `c`):
///     `deband=1thr=…:2thr=…:3thr=…:4thr=…:range=…:blur=…:coupling=…`.
///   * `report_only` omits the filter entirely so no pixel path runs.
///
/// This module does not run FFmpeg, does not import `dart:io`, and
/// does not replace or modify the existing denoise, deflicker,
/// broadcast legalize, scopes, look-match, batch-match, color-match,
/// LUT, tone-map, optical, qualifier, white-balance or sharpen paths.
library;

export 'deband_codes.dart';
export 'deband_models.dart';
export 'deband_planner.dart';
export 'deband_preset.dart';
