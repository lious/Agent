/// Shared validation and FFmpeg 7.1.5 unit notes for the Phase 29.04
/// standalone rumble highpass planner. Web-safe: no dart:io.
///
/// Verified with `ffmpeg -hide_banner -h filter=highpass` on FFmpeg
/// 7.1.5 (`Apply a high-pass filter with 3dB point frequency`) plus
/// isolated probes of `/usr/bin/ffmpeg` 7.1.5-0+deb13u1. These facts
/// are probe-locked on that binary, not guessed from older docs:
///   * `frequency` / `f` is `<double>` from 0 to 999999, default
///     **3000**. This rumble planner never uses that default, never
///     emits 3000 Hz as a rumble preset or compiled cutoff, and is
///     not a general EQ or speech-isolation high-pass. The inclusive
///     rumble apply range is [20, 200] Hz
///     ([rumbleHighpassCutoffHzMin] / [rumbleHighpassCutoffHzMax]).
///   * `poles` / `p` is `<int>` from 1 to 2, default 2.
///   * `mix` / `m` is `<double>` from 0 to 1, default 1.
///   * The filter also documents `width_type`/`t`, `width`/`w`,
///     `channels`/`c`, `normalize`/`n`, `transform`/`a`,
///     `precision`/`r`, `blocksize`/`b`, and timeline `enable`.
///     This planner never emits those (no `enable` expressions, no
///     width EQ knobs, no channel subset).
///   * Compiled strings always use the short name `f` and the long
///     names `poles` and `mix`, and always emit all three in that
///     fixed key order for determinism. Canonical filter numbers
///     use a trailing `.0` for exact integers (e.g. `f=40.0`,
///     `mix=1.0`). `poles` is an integer token (`poles=2`).
///   * Locked graph shape:
///     `[0:a]highpass=f=<Hz>:poles=<n>:mix=<mix>[rhp_out]`
///   * The output pad is always `rhp_out`. Highpass does not change
///     duration; expected output duration equals program duration.
///   * Cutoff policy (locked here, in the planner, and in tests):
///     a finite cutoff inside (0, 20) or (200, +inf) is clamped to
///     [20, 200] with warning `cutoff_clamped` and still produces a
///     graph. Zero cutoff (`<= 0`, including explicit 0), non-finite
///     (NaN/Inf), or an otherwise invalid custom cutoff produces an
///     empty graph and error `invalid_cutoff`. The planner never
///     silently clamps 0 up to 20 and never emits `highpass=f=0`
///     as a success path.
///   * This planner never emits `afftdn`, `adeclick`, `adeclip`,
///     `acrossfade`, `afade`, `loudnorm`, `adelay`, `lowpass`, a
///     room-tone bed, or a cascaded multi-stage highpass. It is a
///     single `highpass` with one output pad. It never forges
///     rumble-detection timestamps, never reads a dialogue-cleanup
///     diagnostic profile, and never reuses the occupied preset id
///     `outdoor_wind_rumble`.
library;

import '../fx_chain/fx_units.dart';
import '../loudness/canonical_json.dart';

export '../fx_chain/fx_units.dart';
export '../loudness/canonical_json.dart' show formatCanonicalDouble;

/// Comparison epsilon used for cutoff / mix decisions, in Hertz or
/// mix units as documented at the call site.
const rumbleHighpassEpsilon = 1e-6;

/// Default sample rate used when the caller does not supply one, in Hz.
const rumbleHighpassDefaultSampleRateHz = 48000;

/// Accepted sample-rate floor, in Hz.
const rumbleHighpassSampleRateMin = 8000;

/// Accepted sample-rate ceiling, in Hz.
const rumbleHighpassSampleRateMax = 192000;

/// Default channel count used when the caller does not supply one.
const rumbleHighpassDefaultChannelCount = 2;

/// Accepted channel-count floor.
const rumbleHighpassChannelCountMin = 1;

/// Accepted channel-count ceiling.
const rumbleHighpassChannelCountMax = 32;

/// Accepted program-duration floor, in seconds. Must be > 0; values
/// at or below this epsilon are rejected as invalid duration.
const rumbleHighpassTimeEpsilon = 1e-6;

/// Accepted program-duration ceiling, in seconds.
const rumbleHighpassTimeMax = 3600.0;

/// Inclusive rumble cutoff floor, in Hertz. This planner is not a
/// general EQ; finite cutoffs below this bound are clamped here.
const rumbleHighpassCutoffHzMin = 20.0;

/// Inclusive rumble cutoff ceiling, in Hertz. Finite cutoffs above
/// this bound are clamped here. FFmpeg's `highpass` default of
/// 3000 Hz sits far outside this rumble window and is never used.
const rumbleHighpassCutoffHzMax = 200.0;

/// Catalogued 40 Hz rumble cut, in Hertz.
const rumbleHighpassCut40Hz = 40.0;

/// Catalogued 80 Hz rumble cut, in Hertz. Also the documented
/// display default stored on the report-only preset.
const rumbleHighpassCut80Hz = 80.0;

/// Catalogued 120 Hz rumble cut, in Hertz.
const rumbleHighpassCut120Hz = 120.0;

/// Default / catalogued pole count (FFmpeg 7.1.5 `highpass` default).
const rumbleHighpassDefaultPoles = 2;

/// Legal pole counts on this 7.1.5 binary (`poles` / `p` from 1 to 2).
const rumbleHighpassLegalPoles = <int>{1, 2};

/// Default / catalogued mix (FFmpeg 7.1.5 `highpass` default).
const rumbleHighpassDefaultMix = 1.0;

/// Inclusive applied-mix floor.
const rumbleHighpassMixMin = 0.0;

/// Inclusive applied-mix ceiling.
const rumbleHighpassMixMax = 1.0;

/// Maximum FFmpeg input index accepted on a bed.
const rumbleHighpassInputIndexMax = 64;

/// JavaScript-safe inclusive cap for a sample count. This package
/// never uses a 64-bit signed-integer maximum literal.
const rumbleHighpassSampleCountMax = (1 << 53) - 1;

/// FFmpeg 7.1.5 `highpass` default frequency, in Hertz. Documented
/// only so this planner can refuse it; it is never a rumble preset
/// and never a compiled cutoff.
const rumbleHighpassFfmpegDefaultCutoffHz = 3000.0;

/// Occupied dialogue-cleanup preset id. This planner must never
/// reuse it as a rumble preset identifier.
const rumbleHighpassForbiddenDialogueCleanupPresetId = 'outdoor_wind_rumble';

/// Snap a finite double to the canonical JSON number grammar so a
/// value survives `toCanonicalJson` / `fromJson` with exact equality.
double canonicalizeRumbleHighpassDouble(double value) {
  requireFinite(value, 'canonical.double');
  return double.parse(formatCanonicalDouble(value));
}

/// Canonicalize [value] when it is finite; leave non-finite values
/// untouched so the planner can return a structured error instead of
/// throwing from the input constructor.
double canonicalizeIfFinite(double value) {
  if (!value.isFinite) return value;
  return canonicalizeRumbleHighpassDouble(value);
}

double? canonicalizeOptionalIfFinite(double? value) {
  if (value == null) return null;
  return canonicalizeIfFinite(value);
}

/// Format a finite or non-finite number for an error / warning
/// message without throwing on NaN or Infinity.
String formatDisplayNumber(double value) {
  if (value.isNaN) return 'NaN';
  if (value.isInfinite) {
    return value.isNegative ? '-Infinity' : 'Infinity';
  }
  return formatCanonicalDouble(value);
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

double? optionalJsonFiniteOrNonFiniteArg(
  Map<String, Object?> json,
  String key,
) {
  if (!json.containsKey(key) || json[key] == null) return null;
  final value = json[key];
  if (value is num) return value.toDouble();
  throw ArgumentError.value(value, key, 'must be a number');
}

double? optionalJsonFiniteArg(Map<String, Object?> json, String key) {
  if (!json.containsKey(key) || json[key] == null) return null;
  return requireJsonFiniteArg(json, key);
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

/// Format a `highpass` numeric token (`f` or `mix`).
String formatFilterOption(double value) => formatFilterNumber(value);

bool nearlyEqual(double a, double b, [double epsilon = rumbleHighpassEpsilon]) {
  return (a - b).abs() <= epsilon;
}

bool isValidSampleRate(int sampleRateHz) {
  return sampleRateHz >= rumbleHighpassSampleRateMin &&
      sampleRateHz <= rumbleHighpassSampleRateMax;
}

bool isValidChannelCount(int channelCount) {
  return channelCount >= rumbleHighpassChannelCountMin &&
      channelCount <= rumbleHighpassChannelCountMax;
}

bool isValidDurationSec(double durationSec) {
  return durationSec.isFinite &&
      durationSec >= rumbleHighpassTimeEpsilon &&
      durationSec <= rumbleHighpassTimeMax;
}

bool isValidInputIndex(int inputIndex) {
  return inputIndex >= 0 && inputIndex <= rumbleHighpassInputIndexMax;
}

bool isLegalPoles(int poles) => rumbleHighpassLegalPoles.contains(poles);

double clampCutoffHz(double cutoffHz) {
  if (cutoffHz < rumbleHighpassCutoffHzMin) {
    return rumbleHighpassCutoffHzMin;
  }
  if (cutoffHz > rumbleHighpassCutoffHzMax) {
    return rumbleHighpassCutoffHzMax;
  }
  return cutoffHz;
}

double clampMix(double mix) {
  if (mix < rumbleHighpassMixMin) return rumbleHighpassMixMin;
  if (mix > rumbleHighpassMixMax) return rumbleHighpassMixMax;
  return mix;
}
