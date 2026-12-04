/// Shared validation and FFmpeg 7.1.5 unit notes for the Phase 27.04
/// program-level bookend afade planner. Web-safe: no dart:io.
///
/// Verified with `ffmpeg -hide_banner -h filter=afade` on FFmpeg
/// 7.1.5 (`Fade in/out input audio`):
///   * `type` / `t` is the fade direction (`in` or `out`, default
///     `in`). Compiled strings always use the long name `type`.
///   * `start_time` / `st` is the time to start fading (duration,
///     default 0). Compiled strings always use the long name
///     `start_time` with seconds.
///   * `duration` / `d` is the fade duration (duration, default 0).
///     Compiled strings always use the long name `duration` with
///     seconds.
///   * `start_sample` / `ss` and `nb_samples` / `ns` are also
///     available; this planner prefers time-based options.
///   * `curve` / `c` includes `tri` (default), `hsin`, `exp`,
///     `qsin`, `log`, and others. Compiled strings always use the
///     long name `curve`.
///   * Parameter order inside every compiled `afade` stage is
///     fixed: `type`, `start_time`, `duration`, `curve`. Fade-in
///     always starts at 0; fade-out `start_time` is
///     programDuration - fadeOutDuration. This path never invents
///     fade-detection timestamps or `enable` expressions.
///   * This planner never emits `acrossfade`, `adeclick`,
///     `adeclip`, `loudnorm`, `limiter`, `adelay`, or room-tone bed
///     filters (`aloop`, room-fill `atrim`+`concat`). It only plans
///     program-level bookend fades, or reports without changing PCM.
library;

import '../fx_chain/fx_units.dart';
import '../loudness/canonical_json.dart';

export '../fx_chain/fx_units.dart';
export '../loudness/canonical_json.dart' show formatCanonicalDouble;

/// Comparison epsilon used for duration decisions, in seconds.
const bookendAfadeEpsilon = 1e-6;

/// Default sample rate used when the caller does not supply one, in Hz.
const bookendAfadeDefaultSampleRateHz = 48000;

/// Accepted sample-rate floor, in Hz.
const bookendAfadeSampleRateMin = 8000;

/// Accepted sample-rate ceiling, in Hz.
const bookendAfadeSampleRateMax = 192000;

/// Default channel count used when the caller does not supply one.
const bookendAfadeDefaultChannelCount = 1;

/// Accepted channel-count floor.
const bookendAfadeChannelCountMin = 1;

/// Accepted channel-count ceiling.
const bookendAfadeChannelCountMax = 32;

/// Accepted timeline / duration floor, in seconds.
const bookendAfadeTimeMin = 0.0;

/// Accepted timeline / duration ceiling, in seconds.
const bookendAfadeTimeMax = 3600.0;

/// Soft bookend duration used by the in/out presets, in seconds.
const bookendAfadeDefaultSoftSec = 0.5;

/// Longer music fade-out duration used by `music_exp_out`, in seconds.
const bookendAfadeMusicExpOutSec = 1.5;

/// Duration-error tolerance floor used by presets / E2E, in seconds.
const bookendAfadeToleranceAbsMin = 0.001;

/// Duration-error tolerance ceiling, in seconds.
const bookendAfadeToleranceAbsMax = 1.0;

/// Maximum FFmpeg input index accepted on a bed.
const bookendAfadeInputIndexMax = 64;

/// JavaScript-safe inclusive cap for a sample count. This package
/// never uses a 64-bit signed-integer maximum literal.
const bookendAfadeSampleCountMax = (1 << 53) - 1;

/// Snap a finite double to the canonical JSON number grammar so a
/// value survives `toCanonicalJson` / `fromJson` with exact equality.
double canonicalizeBookendAfadeDouble(double value) {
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

int? optionalJsonIntArg(Map<String, Object?> json, String key) {
  if (!json.containsKey(key) || json[key] == null) return null;
  return requireJsonIntArg(json, key);
}

double? optionalJsonFiniteArg(Map<String, Object?> json, String key) {
  if (!json.containsKey(key) || json[key] == null) return null;
  return requireJsonFiniteArg(json, key);
}

bool? optionalJsonBoolArg(Map<String, Object?> json, String key) {
  if (!json.containsKey(key) || json[key] == null) return null;
  return requireJsonBoolArg(json, key);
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

/// Format an `afade` numeric option (`start_time`, `duration`).
String formatFilterOption(double value) => formatFilterNumber(value);

bool nearlyEqual(double a, double b, [double epsilon = bookendAfadeEpsilon]) {
  return (a - b).abs() <= epsilon;
}

int requireSampleRate(int sampleRateHz) {
  if (sampleRateHz < bookendAfadeSampleRateMin ||
      sampleRateHz > bookendAfadeSampleRateMax) {
    throw ArgumentError.value(
      sampleRateHz,
      'sampleRateHz',
      'must be in $bookendAfadeSampleRateMin..$bookendAfadeSampleRateMax',
    );
  }
  return sampleRateHz;
}

int requireChannelCount(int channelCount) {
  if (channelCount < bookendAfadeChannelCountMin ||
      channelCount > bookendAfadeChannelCountMax) {
    throw ArgumentError.value(
      channelCount,
      'channelCount',
      'must be in $bookendAfadeChannelCountMin..$bookendAfadeChannelCountMax',
    );
  }
  return channelCount;
}

int requireInputIndex(int inputIndex) {
  if (inputIndex < 0 || inputIndex > bookendAfadeInputIndexMax) {
    throw ArgumentError.value(
      inputIndex,
      'inputIndex',
      'must be in 0..$bookendAfadeInputIndexMax',
    );
  }
  return inputIndex;
}
