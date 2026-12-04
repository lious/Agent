/// Shared validation and FFmpeg 7.1.5 unit notes for the Phase 26.04
/// limiter-repair (adeclip) planner. Web-safe: no dart:io.
///
/// Verified with `ffmpeg -hide_banner -h filter=adeclip` on FFmpeg
/// 7.1.5 (`Remove clipping from input audio`):
///   * `window` / `w` is the analysis window size, in milliseconds
///     (from 10 to 100, default 55). Compiled strings always use
///     the long name `window`.
///   * `overlap` / `o` is the window overlap, in percent of the
///     window size (from 50 to 95, default 75). Compiled strings
///     always use the long name `overlap`.
///   * `arorder` / `a` is the autoregression order, in percent of
///     the window size (from 0 to 25, default 8). Compiled strings
///     always use the long name `arorder`.
///   * `threshold` / `t` is the clip-detection threshold (from
///     1 to 100, default 10). Higher values make detection more
///     sensitive / the repair more aggressive. Compiled strings
///     always use the long name `threshold`.
///   * `hsize` / `n` is the histogram size (from 100 to 9999,
///     default 1000). Compiled strings always use the long name
///     `hsize`.
///   * `method` / `m` is the overlap method (from 0 to 1, default
///     `add`). Named values are `add` / `a` (overlap-add) and
///     `save` / `s` (overlap-save). Compiled strings always use
///     the long name `method` with `add` or `save`.
///   * Parameter order inside every compiled `adeclip` stage is
///     fixed: `window`, `overlap`, `arorder`, `threshold`,
///     `hsize`, `method`. This path is always full-segment; it
///     never invents clip-detection timestamps or `enable`
///     expressions from forged times.
///   * This planner never emits `adeclick`, `acrossfade`, `afade`,
///     `loudnorm`, `limiter`, `alimiter`, de-essing, de-plosive,
///     or any room-tone / ambience fill. It only repairs clipped
///     waveforms, or reports already-measured peaks.
library;

import '../fx_chain/fx_units.dart';
import '../loudness/canonical_json.dart';

export '../fx_chain/fx_units.dart';
export '../loudness/canonical_json.dart' show formatCanonicalDouble;

/// Comparison epsilon used for duration decisions, in seconds.
const adeclipEpsilon = 1e-6;

/// Default sample rate used when the caller does not supply one, in Hz.
const adeclipDefaultSampleRateHz = 48000;

/// Accepted sample-rate floor, in Hz.
const adeclipSampleRateMin = 8000;

/// Accepted sample-rate ceiling, in Hz.
const adeclipSampleRateMax = 192000;

/// Default channel count used when the caller does not supply one.
const adeclipDefaultChannelCount = 1;

/// Accepted channel-count floor.
const adeclipChannelCountMin = 1;

/// Accepted channel-count ceiling.
const adeclipChannelCountMax = 32;

/// Accepted timeline / duration floor, in seconds.
const adeclipTimeMin = 0.0;

/// Accepted timeline / duration ceiling, in seconds.
const adeclipTimeMax = 3600.0;

/// Inclusive floor for FFmpeg 7.1.5 `adeclip` `window`, in milliseconds.
const adeclipWindowMsMin = 10.0;

/// Inclusive ceiling for FFmpeg 7.1.5 `adeclip` `window`, in milliseconds.
const adeclipWindowMsMax = 100.0;

/// Inclusive floor for FFmpeg 7.1.5 `adeclip` `overlap`, in percent.
const adeclipOverlapPercentMin = 50.0;

/// Inclusive ceiling for FFmpeg 7.1.5 `adeclip` `overlap`, in percent.
const adeclipOverlapPercentMax = 95.0;

/// Inclusive floor for FFmpeg 7.1.5 `adeclip` `arorder`, in percent.
const adeclipArOrderPercentMin = 0.0;

/// Inclusive ceiling for FFmpeg 7.1.5 `adeclip` `arorder`, in percent.
const adeclipArOrderPercentMax = 25.0;

/// Inclusive floor for FFmpeg 7.1.5 `adeclip` `threshold`.
const adeclipThresholdMin = 1.0;

/// Inclusive ceiling for FFmpeg 7.1.5 `adeclip` `threshold`.
const adeclipThresholdMax = 100.0;

/// Inclusive floor for FFmpeg 7.1.5 `adeclip` `hsize`.
const adeclipHsizeMin = 100;

/// Inclusive ceiling for FFmpeg 7.1.5 `adeclip` `hsize`.
const adeclipHsizeMax = 9999;

/// Duration-error tolerance floor used by presets / E2E, in seconds.
const adeclipToleranceAbsMin = 0.001;

/// Duration-error tolerance ceiling, in seconds.
const adeclipToleranceAbsMax = 1.0;

/// Inclusive floor for a reported linear true peak.
const adeclipPeakAbsMin = 0.0;

/// Inclusive ceiling for a reported linear true peak.
const adeclipPeakAbsMax = 4.0;

/// Maximum FFmpeg input index accepted on a bed.
const adeclipInputIndexMax = 64;

/// JavaScript-safe inclusive cap for a sample count. This package
/// never uses a 64-bit signed-integer maximum literal.
const adeclipSampleCountMax = (1 << 53) - 1;

/// Snap a finite double to the canonical JSON number grammar so a
/// value survives `toCanonicalJson` / `fromJson` with exact equality.
double canonicalizeAdeclipDouble(double value) {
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

/// Format an `adeclip` numeric option (`window`, `overlap`,
/// `arorder`, `threshold`).
String formatFilterOption(double value) => formatFilterNumber(value);

bool nearlyEqual(double a, double b, [double epsilon = adeclipEpsilon]) {
  return (a - b).abs() <= epsilon;
}

int requireSampleRate(int sampleRateHz) {
  if (sampleRateHz < adeclipSampleRateMin ||
      sampleRateHz > adeclipSampleRateMax) {
    throw ArgumentError.value(
      sampleRateHz,
      'sampleRateHz',
      'must be in $adeclipSampleRateMin..$adeclipSampleRateMax',
    );
  }
  return sampleRateHz;
}

int requireChannelCount(int channelCount) {
  if (channelCount < adeclipChannelCountMin ||
      channelCount > adeclipChannelCountMax) {
    throw ArgumentError.value(
      channelCount,
      'channelCount',
      'must be in $adeclipChannelCountMin..$adeclipChannelCountMax',
    );
  }
  return channelCount;
}

int requireInputIndex(int inputIndex) {
  if (inputIndex < 0 || inputIndex > adeclipInputIndexMax) {
    throw ArgumentError.value(
      inputIndex,
      'inputIndex',
      'must be in 0..$adeclipInputIndexMax',
    );
  }
  return inputIndex;
}

int requireHsize(int hsize) {
  if (hsize < adeclipHsizeMin || hsize > adeclipHsizeMax) {
    throw ArgumentError.value(
      hsize,
      'hsize',
      'must be in $adeclipHsizeMin..$adeclipHsizeMax',
    );
  }
  return hsize;
}
