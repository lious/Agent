/// Kelvin white-balance apply planner (Increment 27.03).
///
/// Plans a deterministic FFmpeg 7.1.5 `colortemperature` filter that
/// applies a caller-supplied (or catalogued) Kelvin white point with
/// optional `mix` / `pl`. It does not detect AWB, invent detection
/// timestamps, emit `colorbalance` / LUT / `eq`, or run look-match,
/// optical CPU looks, denoise, deflicker or broadcast legalize.
///
/// Filters were selected against this machine's FFmpeg 7.1.5 help
/// (`ffmpeg -h filter=colortemperature`):
///   * `temperature` 1000–40000 (default 6500)
///   * `mix` 0–1 (default 1)
///   * `pl` 0–1 (default 0)
///   * `report_only` omits the filter entirely so no pixel path runs.
///
/// This module does not run FFmpeg, does not import `dart:io`, and
/// does not replace or modify the existing denoise, deflicker,
/// broadcast legalize, scopes, look-match, LUT or tone-map paths.
library;

export 'white_balance_codes.dart';
export 'white_balance_models.dart';
export 'white_balance_planner.dart';
export 'white_balance_preset.dart';
