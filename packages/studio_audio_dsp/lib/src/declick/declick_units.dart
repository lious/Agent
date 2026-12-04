/// Shared validation and FFmpeg 7.1.5 unit notes for the Phase 25.04
/// impulse declick planner. Web-safe: no dart:io.
///
/// Verified with `ffmpeg -hide_banner -h filter=adeclick` on FFmpeg
/// 7.1.5 (`Remove impulsive noise from input audio`):
///   * `window` / `w` is the analysis window size, in milliseconds
///     (from 10 to 100, default 55). Compiled strings always use
///     the long name `window`.
///   * `overlap` / `o` is the window overlap, in percent of the
///     window size (from 50 to 95, default 75). Compiled strings
///     always use the long name `overlap`.
///   * `arorder` / `a` is the autoregression order, in percent of
///     the window size (from 0 to 25, default 2). Compiled strings
///     always use the long name `arorder`.
///   * `threshold` / `t` is the impulse-detection threshold (from
///     1 to 100, default 2). Compiled strings always use the long
///     name `threshold`.
///   * `burst` / `b` is burst fusion, in percent of the window
///     size (from 0 to 10, default 2). Compiled strings always use
///     the long name `burst`.
///   * `method` / `m` is the overlap method (from 0 to 1, default
///     `add`). Named values are `add` / `a` (overlap-add) and
///     `save` / `s` (overlap-save). Compiled strings always use
///     the long name `method` with `add` or `save`.
///   * Parameter order inside every compiled `adeclick` stage is
///     fixed: `window`, `overlap`, `arorder`, `threshold`,
///     `burst`, `method`, and `enable` only when the caller
///     supplied already-located impulse points that scope the
///     repair. `enable` is the documented timeline option on this
///     7.1.5 binary; the expression is one or more merged
///     `between(t,start,end)` terms joined with `+`.
///   * This planner never emits `adeclip`, `acrossfade`, `afade`,
///     `deesser`, a de-plosive filter, `loudnorm`, `alimiter`, or
///     any room-tone / ambience fill. It only removes impulsive
///     clicks / pops / crackle, or reports already-measured peaks.
library;

import '../fx_chain/fx_units.dart';
import '../loudness/canonical_json.dart';

export '../fx_chain/fx_units.dart';
export '../loudness/canonical_json.dart' show formatCanonicalDouble;

/// Comparison epsilon used for duration and scope decisions, in seconds.
const declickEpsilon = 1e-6;

/// Default sample rate used when the caller does not supply one, in Hz.
const declickDefaultSampleRateHz = 48000;

/// Accepted sample-rate floor, in Hz.
const declickSampleRateMin = 8000;

/// Accepted sample-rate ceiling, in Hz.
const declickSampleRateMax = 192000;

/// Default channel count used when the caller does not supply one.
const declickDefaultChannelCount = 1;

/// Accepted channel-count floor.
const declickChannelCountMin = 1;

/// Accepted channel-count ceiling.
const declickChannelCountMax = 32;

/// Accepted timeline / duration floor, in seconds.
const declickTimeMin = 0.0;

/// Accepted timeline / duration ceiling, in seconds.
const declickTimeMax = 3600.0;

/// Inclusive floor for FFmpeg 7.1.5 `adeclick` `window`, in milliseconds.
const declickWindowMsMin = 10.0;

/// Inclusive ceiling for FFmpeg 7.1.5 `adeclick` `window`, in milliseconds.
const declickWindowMsMax = 100.0;

/// Inclusive floor for FFmpeg 7.1.5 `adeclick` `overlap`, in percent.
const declickOverlapPercentMin = 50.0;

/// Inclusive ceiling for FFmpeg 7.1.5 `adeclick` `overlap`, in percent.
const declickOverlapPercentMax = 95.0;

/// Inclusive floor for FFmpeg 7.1.5 `adeclick` `arorder`, in percent.
const declickArOrderPercentMin = 0.0;

/// Inclusive ceiling for FFmpeg 7.1.5 `adeclick` `arorder`, in percent.
const declickArOrderPercentMax = 25.0;

/// Inclusive floor for FFmpeg 7.1.5 `adeclick` `threshold`.
const declickThresholdMin = 1.0;

/// Inclusive ceiling for FFmpeg 7.1.5 `adeclick` `threshold`.
const declickThresholdMax = 100.0;

/// Inclusive floor for FFmpeg 7.1.5 `adeclick` `burst`, in percent.
const declickBurstPercentMin = 0.0;

/// Inclusive ceiling for FFmpeg 7.1.5 `adeclick` `burst`, in percent.
const declickBurstPercentMax = 10.0;

/// Inclusive floor for a scope / inspection half-window, in seconds.
const declickScopeHalfWindowAbsMin = 0.010;

/// Inclusive ceiling for a scope / inspection half-window, in seconds.
const declickScopeHalfWindowAbsMax = 1.0;

/// Duration-error tolerance floor used by presets / E2E, in seconds.
const declickToleranceAbsMin = 0.001;

/// Duration-error tolerance ceiling, in seconds.
const declickToleranceAbsMax = 1.0;

/// Inclusive floor for a reported linear impulse peak.
const declickPeakAbsMin = 0.0;

/// Inclusive ceiling for a reported linear impulse peak.
const declickPeakAbsMax = 4.0;

/// Maximum FFmpeg input index accepted on a bed.
const declickInputIndexMax = 64;

/// JavaScript-safe inclusive cap for a sample count. This package
/// never uses a 64-bit signed-integer maximum literal.
const declickSampleCountMax = (1 << 53) - 1;

/// Snap a finite double to the canonical JSON number grammar so a
/// value survives `toCanonicalJson` / `fromJson` with exact equality.
double canonicalizeDeclickDouble(double value) {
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

/// Format a time duration written into FFmpeg 7.1.5 `enable`
/// `between(t,start,end)` arguments, or any other time field.
String formatFilterTime(double seconds) => formatFilterNumber(seconds);

/// Format an `adeclick` numeric option (`window`, `overlap`,
/// `arorder`, `threshold`, `burst`).
String formatFilterOption(double value) => formatFilterNumber(value);

bool nearlyEqual(double a, double b, [double epsilon = declickEpsilon]) {
  return (a - b).abs() <= epsilon;
}

int requireSampleRate(int sampleRateHz) {
  if (sampleRateHz < declickSampleRateMin ||
      sampleRateHz > declickSampleRateMax) {
    throw ArgumentError.value(
      sampleRateHz,
      'sampleRateHz',
      'must be in $declickSampleRateMin..$declickSampleRateMax',
    );
  }
  return sampleRateHz;
}

int requireChannelCount(int channelCount) {
  if (channelCount < declickChannelCountMin ||
      channelCount > declickChannelCountMax) {
    throw ArgumentError.value(
      channelCount,
      'channelCount',
      'must be in $declickChannelCountMin..$declickChannelCountMax',
    );
  }
  return channelCount;
}

int requireInputIndex(int inputIndex) {
  if (inputIndex < 0 || inputIndex > declickInputIndexMax) {
    throw ArgumentError.value(
      inputIndex,
      'inputIndex',
      'must be in 0..$declickInputIndexMax',
    );
  }
  return inputIndex;
}
