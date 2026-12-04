/// Shared validation and FFmpeg 7.1.5 unit notes for the Phase 23.01
/// dub / VO timing-conform planner. Web-safe: no dart:io.
///
/// Verified with `ffmpeg -hide_banner -h filter=...` on FFmpeg 7.1.5:
///   * `atempo` `tempo` is a unitless scale factor. On this 7.1.5
///     binary the documented range is 0.5..100 (default 1). Values
///     greater than 1 play faster and shorten the output; values
///     below 1 play slower and lengthen it. Pitch is preserved
///     (tempo-only — this is not `asetrate` / `aresample`).
///   * Historically, and in prior Studio speed-ramp work, a single
///     `atempo` stage is treated as 0.5..2.0. This compiler always
///     splits requested rates into factors inside `[0.5, 2.0]` so
///     the graph stays portable. Factors below 0.5 still MUST be
///     chained even on 7.1.5 (the lower bound is unchanged). Factors
///     above 2.0 are also chained, even though 7.1.5 would accept a
///     single stage up to 100.
///   * Compiled `atempo` stages are always `atempo=<factor>` with
///     [formatFilterNumber] (no explicit `tempo=` key, no scientific
///     notation). Chained stages are comma-separated in split order.
///     A rate of `1.0` (within `1e-12`) compiles to `anull`.
///   * `atrim` `start` / `end` are time durations in seconds (the
///     FFmpeg duration grammar). Compiled strings always use
///     `start`, `end` in that order. `start_sample` / `end_sample`
///     are not used here.
///   * `asetpts=PTS-STARTPTS` resets timestamps after every trim or
///     delay so `concat` sees a continuous 0-based series.
///   * `asplit` `outputs` is the number of copies (default 2).
///     Compiled strings always use `asplit=outputs=<n>`.
///   * `concat` `n` is the segment count, `v` the video stream
///     count, and `a` the audio stream count. Compiled strings
///     always use `n`, `v`, `a` in that order, with `v=0:a=1`.
///   * `adelay` `delays` are milliseconds by default; append `s`
///     for seconds or `S` for samples. `all` is a boolean (default
///     false) that applies the last delay to remaining channels.
///     Compiled pad-before stages always use `delays`, `all` in
///     that order, with a seconds suffix and `all=1`. `adelay` is
///     applied *after* `atempo` so the pad itself is not stretched.
///   * `apad` `pad_dur` is a time duration in seconds of silence
///     appended at the end. This planner prefers end-anchored
///     `adelay` for landing-point preservation and does not emit
///     `apad` or any `atrim` that would crop dialogue.
library;

import '../dsp_math.dart';
import '../fx_chain/fx_units.dart';
import '../loudness/canonical_json.dart';

export '../fx_chain/fx_units.dart';
export '../loudness/canonical_json.dart' show formatCanonicalDouble;

/// Comparison epsilon used for duration / rate decisions, in seconds
/// or as a unitless rate difference.
const dubConformEpsilon = 1e-6;

/// Product-equality tolerance for a split `atempo` chain.
const dubConformAtempoProductTolerance = 1e-6;

/// Single-stage portable `atempo` floor (also the 7.1.5 lower bound).
const dubConformAtempoStageMin = 0.5;

/// Single-stage portable `atempo` ceiling. 7.1.5 accepts up to 100,
/// but stages above 2.0 are still split for portability.
const dubConformAtempoStageMax = 2.0;

/// Absolute caller-override / compiler floor for a tempo rate.
/// Covers a 0.5×0.5×0.5×0.4 chain; stays far above zero.
const dubConformRateAbsMin = 0.05;

/// Absolute caller-override / compiler ceiling for a tempo rate
/// (2.0^6 = 64). Comfortably inside the 7.1.5 single-stage max of
/// 100 once split, and matches prior speed-ramp work.
const dubConformRateAbsMax = 64.0;

/// Accepted picture / VO duration floor, in seconds.
const dubConformTimeMin = 0.0;

/// Accepted picture / VO duration ceiling, in seconds.
const dubConformTimeMax = 3600.0;

/// Duration-error tolerance floor used by presets / E2E, in seconds.
const dubConformToleranceAbsMin = 0.001;

/// Duration-error tolerance ceiling, in seconds.
const dubConformToleranceAbsMax = 1.0;

/// Inclusive floor for a compiled `atempo` chain length.
const dubConformChainLengthMin = 1;

/// Inclusive ceiling for a compiled `atempo` chain length. Well
/// below any JavaScript-unsafe integer; 8 covers 0.05..64.
const dubConformChainLengthMax = 16;

/// Default compiled-chain cap used by every catalogued preset.
const dubConformDefaultMaxChainLength = 8;

/// Snap a finite double to the canonical JSON number grammar so a
/// value survives `toCanonicalJson` / `fromJson` with exact equality.
double canonicalizeDubConformDouble(double value) {
  requireFinite(value, 'canonical.double');
  return double.parse(formatCanonicalDouble(value));
}

int requireJsonIntArg(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is int) return value;
  if (value is num && value == value.roundToDouble()) {
    return value.toInt();
  }
  throw ArgumentError.value(value, key, 'must be an integer');
}

double? optionalJsonFiniteArg(Map<String, Object?> json, String key) {
  if (!json.containsKey(key) || json[key] == null) return null;
  return requireJsonFiniteArg(json, key);
}

bool? optionalJsonBoolArg(Map<String, Object?> json, String key) {
  if (!json.containsKey(key) || json[key] == null) return null;
  return requireJsonBoolArg(json, key);
}

String? optionalJsonStringArg(Map<String, Object?> json, String key) {
  if (!json.containsKey(key) || json[key] == null) return null;
  return requireJsonStringArg(json, key);
}

List<T> mapJsonObjectList<T>(
  Map<String, Object?> json,
  String key,
  T Function(Map<String, Object?> json) decode,
) {
  final raw = requireJsonListArg(json, key);
  final values = <T>[];
  for (final item in raw) {
    if (item is Map<String, Object?>) {
      values.add(decode(item));
      continue;
    }
    if (item is Map) {
      values.add(
        decode({
          for (final entry in item.entries) entry.key.toString(): entry.value,
        }),
      );
      continue;
    }
    throw ArgumentError.value(item, key, 'each entry must be an object');
  }
  return values;
}

List<double> requireJsonDoubleListArg(Map<String, Object?> json, String key) {
  final raw = requireJsonListArg(json, key);
  final values = <double>[];
  for (final item in raw) {
    if (item is num && item.toDouble().isFinite) {
      values.add(item.toDouble());
      continue;
    }
    throw ArgumentError.value(item, key, 'each entry must be a finite number');
  }
  return values;
}

/// Format a time duration written into FFmpeg 7.1.5 duration options
/// (`atrim` `start` / `end`, `adelay` `delays` with an `s` suffix).
String formatFilterTime(double seconds) => formatFilterNumber(seconds);

bool nearlyEqual(double a, double b, [double epsilon = dubConformEpsilon]) {
  return (a - b).abs() <= epsilon;
}

double clampDoubleTo(double value, double min, double max) {
  return clampDouble(value, min, max);
}

/// Tempo rate needed to fit [sourceDurationSec] into [targetDurationSec].
/// Greater than 1 shortens the VO; less than 1 lengthens it.
double requiredRateFor({
  required double sourceDurationSec,
  required double targetDurationSec,
}) {
  requireFinite(sourceDurationSec, 'sourceDurationSec');
  requireFinite(targetDurationSec, 'targetDurationSec');
  if (sourceDurationSec <= dubConformEpsilon) {
    throw ArgumentError.value(
      sourceDurationSec,
      'sourceDurationSec',
      'must be > 0',
    );
  }
  if (targetDurationSec <= dubConformEpsilon) {
    throw ArgumentError.value(
      targetDurationSec,
      'targetDurationSec',
      'must be > 0',
    );
  }
  return canonicalizeDubConformDouble(sourceDurationSec / targetDurationSec);
}

double outputDurationFor({
  required double sourceDurationSec,
  required double appliedRate,
}) {
  requireFinite(sourceDurationSec, 'sourceDurationSec');
  requireFinite(appliedRate, 'appliedRate');
  if (appliedRate <= dubConformEpsilon) {
    throw ArgumentError.value(appliedRate, 'appliedRate', 'must be > 0');
  }
  return canonicalizeDubConformDouble(sourceDurationSec / appliedRate);
}
