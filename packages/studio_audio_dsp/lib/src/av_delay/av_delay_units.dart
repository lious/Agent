/// Shared validation and FFmpeg 7.1.5 unit notes for the Phase 28.04
/// generic A/V delay planner. Web-safe: no dart:io.
///
/// Verified with `ffmpeg -hide_banner -h filter=adelay` on FFmpeg
/// 7.1.5 (`Delay one or more audio channels`) plus isolated probes
/// of `/usr/bin/ffmpeg` 7.1.5-0+deb13u1:
///   * Short help documents `delays` `<string>` ("set list of delays
///     for each channel") and `all` `<boolean>` ("use last available
///     delay for remained channels", default false). It does not
///     document `|` separators or an `ms` suffix; those were locked
///     by probe and E2E, not by older docs.
///   * Bare numbers are milliseconds: `adelay=40` shifted a 48 kHz
///     impulse by exactly 40.0000 ms (1920 samples).
///   * An `ms` suffix is optional and also milliseconds:
///     `delays=40ms` produced the same 40.0000 ms shift. This
///     planner always writes the `ms` suffix so the unit is
///     unambiguous. Compiled strings always use the long name
///     `delays`.
///   * `S` is samples (`40S` → 40 samples). `s` is seconds
///     (`40s` → 40 s). This planner never emits `S` or `s`.
///   * Channel lists use `|`: `delays=40ms|80ms` delayed a stereo
///     impulse by 40 ms / 80 ms on ch0 / ch1.
///   * `all=1` applies the last listed delay to remaining
///     unspecified channels (verified on stereo and 5.1). Without
///     `all=1`, a single `delays=40ms` on stereo delayed only
///     channel 0; channel 1 stayed at 0. Compiled strings always
///     use the long name `all` when the flag is set, after
///     `delays`. Parameter order is fixed: `delays`, then `all`
///     when present.
///   * Uniform presets therefore emit
///     `adelay=delays=40.0ms:all=1` (canonical filter numbers use a
///     trailing `.0` for exact integers). Per-channel lists whose
///     length equals the channel count omit `all`.
///   * Output duration grows by the maximum applied delay (`adelay`
///     pads the start and keeps the original samples).
///   * Negative delays are rejected by this 7.1.5 binary
///     ("Delay must be non negative number."). Phase 28 does not
///     invent an `atrim`+pad substitute.
///   * This planner never emits `acrossfade`, `afade`, `adeclick`,
///     `adeclip`, `loudnorm`, `highpass`, `limiter`, or room-tone
///     bed filters. It never forges A/V offset detection timestamps
///     or `enable` expressions. It only applies delays the caller
///     already provided, or reports without changing PCM.
library;

import '../fx_chain/fx_units.dart';
import '../loudness/canonical_json.dart';

export '../fx_chain/fx_units.dart';
export '../loudness/canonical_json.dart' show formatCanonicalDouble;

/// Comparison epsilon used for delay decisions, in milliseconds.
const avDelayEpsilonMs = 1e-6;

/// Default sample rate used when the caller does not supply one, in Hz.
const avDelayDefaultSampleRateHz = 48000;

/// Accepted sample-rate floor, in Hz.
const avDelaySampleRateMin = 8000;

/// Accepted sample-rate ceiling, in Hz.
const avDelaySampleRateMax = 192000;

/// Default channel count used when the caller does not supply one.
const avDelayDefaultChannelCount = 2;

/// Accepted channel-count floor.
const avDelayChannelCountMin = 1;

/// Accepted channel-count ceiling.
const avDelayChannelCountMax = 32;

/// Accepted program-duration floor, in seconds. Must be > 0.
const avDelayTimeEpsilon = 1e-6;

/// Accepted program-duration ceiling, in seconds.
const avDelayTimeMax = 3600.0;

/// Inclusive applied-delay floor, in milliseconds. Negative delays
/// are out of scope and are not clamped to this floor.
const avDelayMsMin = 0.0;

/// Inclusive applied-delay ceiling, in milliseconds. Finite values
/// above this bound are clamped here with a `delay_clamped`
/// warning. 10 s is far above typical talk-track compensation
/// (40–80 ms) and is the documented out-of-range policy.
const avDelayMsMax = 10000.0;

/// Shift-error tolerance floor used by presets / E2E, in seconds.
const avDelayToleranceAbsMin = 0.0001;

/// Shift-error tolerance ceiling, in seconds.
const avDelayToleranceAbsMax = 0.05;

/// Default first-peak / zero-crossing shift tolerance, in seconds
/// (1.0 ms). At 48 kHz this is 48 samples, well above the exact
/// sample-accurate shifts measured on this 7.1.5 binary.
const avDelayDefaultToleranceSec = 0.001;

/// Catalogued talk-track compensation, in milliseconds.
const avDelayAudioLag40Ms = 40.0;

/// Stronger talk-track compensation, in milliseconds.
const avDelayAudioLag80Ms = 80.0;

/// Uniform stereo (or `all=1`) compensation, in milliseconds.
const avDelayStereoUniform20Ms = 20.0;

/// Maximum FFmpeg input index accepted on a bed.
const avDelayInputIndexMax = 64;

/// JavaScript-safe inclusive cap for a sample count. This package
/// never uses a 64-bit signed-integer maximum literal.
const avDelaySampleCountMax = (1 << 53) - 1;

/// Snap a finite double to the canonical JSON number grammar so a
/// value survives `toCanonicalJson` / `fromJson` with exact equality.
double canonicalizeAvDelayDouble(double value) {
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

List<double>? optionalJsonFiniteListArg(
  Map<String, Object?> json,
  String key,
) {
  if (!json.containsKey(key) || json[key] == null) return null;
  final raw = requireJsonListArg(json, key);
  final values = <double>[];
  for (final item in raw) {
    if (item is num && item.isFinite) {
      values.add(item.toDouble());
      continue;
    }
    throw ArgumentError.value(item, key, 'each entry must be a finite number');
  }
  return values;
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

/// Format an `adelay` `delays` numeric token (milliseconds, before
/// the locked `ms` suffix).
String formatFilterOption(double value) => formatFilterNumber(value);

bool nearlyEqualMs(double a, double b, [double epsilon = avDelayEpsilonMs]) {
  return (a - b).abs() <= epsilon;
}

bool nearlyEqualSec(double a, double b, [double epsilon = avDelayTimeEpsilon]) {
  return (a - b).abs() <= epsilon;
}

int requireSampleRate(int sampleRateHz) {
  if (sampleRateHz < avDelaySampleRateMin ||
      sampleRateHz > avDelaySampleRateMax) {
    throw ArgumentError.value(
      sampleRateHz,
      'sampleRateHz',
      'must be in $avDelaySampleRateMin..$avDelaySampleRateMax',
    );
  }
  return sampleRateHz;
}

int requireChannelCount(int channelCount) {
  if (channelCount < avDelayChannelCountMin ||
      channelCount > avDelayChannelCountMax) {
    throw ArgumentError.value(
      channelCount,
      'channelCount',
      'must be in $avDelayChannelCountMin..$avDelayChannelCountMax',
    );
  }
  return channelCount;
}

int requireInputIndex(int inputIndex) {
  if (inputIndex < 0 || inputIndex > avDelayInputIndexMax) {
    throw ArgumentError.value(
      inputIndex,
      'inputIndex',
      'must be in 0..$avDelayInputIndexMax',
    );
  }
  return inputIndex;
}

List<double> canonicalizeDelayList(List<double> delaysMs, String name) {
  if (delaysMs.isEmpty) {
    throw ArgumentError.value(delaysMs, name, 'must not be empty');
  }
  final values = <double>[];
  for (final delay in delaysMs) {
    requireFinite(delay, name);
    values.add(canonicalizeAvDelayDouble(delay));
  }
  return values;
}
