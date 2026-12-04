/// Shared validation and FFmpeg 7.1.5 unit notes for the Phase 30.04
/// standalone hiss lowpass planner. Web-safe: no dart:io.
///
/// Verified with `ffmpeg -hide_banner -h filter=lowpass` on FFmpeg
/// 7.1.5 (`Apply a low-pass filter with 3dB point frequency`) plus
/// isolated probes of `/usr/bin/ffmpeg` 7.1.5-0+deb13u1. These facts
/// are probe-locked on that binary, not guessed from older docs:
///   * `frequency` / `f` is `<double>` from 0 to 999999, default
///     **500**. This hiss planner never uses that default, never
///     emits 500 Hz as a hiss preset or compiled cutoff, never
///     treats a telephone-bandwidth lowpass as a hiss preset, and
///     is not a general EQ. The inclusive hiss catalog range is
///     [6000, 20000] Hz ([hissLowpassCutoffHzMin] /
///     [hissLowpassCutoffHzMax]). Applied cutoffs are also capped
///     at a Nyquist-safe ceiling of `0.9 * (sampleRate / 2)`,
///     computed as `(9 * sampleRateHz) / 20` so integer session
///     rates stay exact (48000 → 21600, then min with 20000 is
///     20000; 44100 → 19845; 16000 → 7200; 8000 → 3600).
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
///     use a trailing `.0` for exact integers (e.g. `f=8000.0`,
///     `mix=1.0`). `poles` is an integer token (`poles=2`).
///   * Locked graph shape:
///     `[0:a]lowpass=f=<Hz>:poles=<n>:mix=<mix>[hlp_out]`
///   * The output pad is always `hlp_out`. Lowpass does not change
///     duration; expected output duration equals program duration.
///   * Cutoff policy (locked here, in the planner, and in tests):
///     applied min is always 6000 Hz. Applied max is
///     `min(20000, nyquistSafeCapHz(sampleRate))`. If applied max
///     is below applied min (Nyquist-safe cap below 6000 Hz, e.g.
///     a valid 8000 Hz session whose cap is 3600 Hz), the planner
///     returns an empty graph and error `nyquist_below_hiss_range`
///     and does not silently drop into telephone-bandwidth or the
///     500 Hz default. A finite cutoff inside (0, appliedMin) or
///     (appliedMax, +inf) is clamped into [appliedMin, appliedMax]
///     with warning `cutoff_clamped` and still produces a graph.
///     That includes clamping a 500 Hz request up to 6000 — the
///     planner never emits 500. Zero cutoff (`<= 0`, including
///     explicit 0), non-finite (NaN/Inf), or an otherwise invalid
///     custom cutoff produces an empty graph and error
///     `invalid_cutoff`. The planner never silently clamps 0 up to
///     6000 and never emits `lowpass=f=0` as a success path. A
///     missing custom cutoff uses the preset cutoff, then still
///     applies the same clamp / Nyquist rules. If a preset cutoff
///     (e.g. 12000) exceeds the session's Nyquist-safe cap, it is
///     clamped with `cutoff_clamped` unless the cap is below 6000.
///   * This planner never emits `highpass`, `afftdn`, `deesser`,
///     `adeclick`, `adeclip`, `acrossfade`, `afade`, `loudnorm`,
///     `adelay`, a room-tone bed, or a cascaded multi-stage
///     lowpass. It is a single `lowpass` with one output pad. It
///     never forges hiss-detection timestamps, never reads a
///     dialogue-cleanup diagnostic profile, never reuses the
///     occupied preset id `outdoor_wind_rumble`, and never reuses
///     the rumble preset ids `rumble_cut_40` / `rumble_cut_80` /
///     `rumble_cut_120`.
library;

import '../fx_chain/fx_units.dart';
import '../loudness/canonical_json.dart';

export '../fx_chain/fx_units.dart';
export '../loudness/canonical_json.dart' show formatCanonicalDouble;

/// Comparison epsilon used for cutoff / mix decisions, in Hertz or
/// mix units as documented at the call site.
const hissLowpassEpsilon = 1e-6;

/// Default sample rate used when the caller does not supply one, in Hz.
const hissLowpassDefaultSampleRateHz = 48000;

/// Accepted sample-rate floor, in Hz.
const hissLowpassSampleRateMin = 8000;

/// Accepted sample-rate ceiling, in Hz.
const hissLowpassSampleRateMax = 192000;

/// Default channel count used when the caller does not supply one.
const hissLowpassDefaultChannelCount = 2;

/// Accepted channel-count floor.
const hissLowpassChannelCountMin = 1;

/// Accepted channel-count ceiling.
const hissLowpassChannelCountMax = 32;

/// Accepted program-duration floor, in seconds. Must be > 0; values
/// at or below this epsilon are rejected as invalid duration.
const hissLowpassTimeEpsilon = 1e-6;

/// Accepted program-duration ceiling, in seconds.
const hissLowpassTimeMax = 3600.0;

/// Inclusive hiss cutoff floor, in Hertz. This planner is not a
/// general EQ; finite cutoffs below this bound are clamped here
/// when the session's Nyquist-safe cap is at least this floor.
const hissLowpassCutoffHzMin = 6000.0;

/// Inclusive hiss catalog cutoff ceiling, in Hertz. Finite cutoffs
/// above this bound are clamped here, then further limited by the
/// Nyquist-safe cap. FFmpeg's `lowpass` default of 500 Hz sits far
/// outside this hiss window and is never used.
const hissLowpassCutoffHzMax = 20000.0;

/// Fraction of Nyquist (`sampleRate / 2`) used as the safe cap.
/// Applied max is `min(20000, 0.9 * sr/2)`.
const hissLowpassNyquistSafeFraction = 0.9;

/// Catalogued 8 kHz hiss cut, in Hertz.
const hissLowpassCut8kHz = 8000.0;

/// Catalogued 10 kHz hiss cut, in Hertz. Also the documented
/// display default stored on the report-only preset.
const hissLowpassCut10kHz = 10000.0;

/// Catalogued 12 kHz hiss cut, in Hertz.
const hissLowpassCut12kHz = 12000.0;

/// Default / catalogued pole count (FFmpeg 7.1.5 `lowpass` default).
const hissLowpassDefaultPoles = 2;

/// Legal pole counts on this 7.1.5 binary (`poles` / `p` from 1 to 2).
const hissLowpassLegalPoles = <int>{1, 2};

/// Default / catalogued mix (FFmpeg 7.1.5 `lowpass` default).
const hissLowpassDefaultMix = 1.0;

/// Inclusive applied-mix floor.
const hissLowpassMixMin = 0.0;

/// Inclusive applied-mix ceiling.
const hissLowpassMixMax = 1.0;

/// Maximum FFmpeg input index accepted on a bed.
const hissLowpassInputIndexMax = 64;

/// JavaScript-safe inclusive cap for a sample count. This package
/// never uses a 64-bit signed-integer maximum literal.
const hissLowpassSampleCountMax = (1 << 53) - 1;

/// FFmpeg 7.1.5 `lowpass` default frequency, in Hertz. Documented
/// only so this planner can refuse it; it is never a hiss preset
/// and never a compiled cutoff.
const hissLowpassFfmpegDefaultCutoffHz = 500.0;

/// Occupied dialogue-cleanup preset id. This planner must never
/// reuse it as a hiss preset identifier.
const hissLowpassForbiddenDialogueCleanupPresetId = 'outdoor_wind_rumble';

/// Occupied standalone rumble highpass preset ids. This planner
/// must never reuse them as hiss preset identifiers.
const hissLowpassForbiddenRumblePresetIds = <String>{
  'rumble_cut_40',
  'rumble_cut_80',
  'rumble_cut_120',
};

/// Snap a finite double to the canonical JSON number grammar so a
/// value survives `toCanonicalJson` / `fromJson` with exact equality.
double canonicalizeHissLowpassDouble(double value) {
  requireFinite(value, 'canonical.double');
  return double.parse(formatCanonicalDouble(value));
}

/// Canonicalize [value] when it is finite; leave non-finite values
/// untouched so the planner can return a structured error instead of
/// throwing from the input constructor.
double canonicalizeIfFinite(double value) {
  if (!value.isFinite) return value;
  return canonicalizeHissLowpassDouble(value);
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

/// Format a `lowpass` numeric token (`f` or `mix`).
String formatFilterOption(double value) => formatFilterNumber(value);

bool nearlyEqual(double a, double b, [double epsilon = hissLowpassEpsilon]) {
  return (a - b).abs() <= epsilon;
}

bool isValidSampleRate(int sampleRateHz) {
  return sampleRateHz >= hissLowpassSampleRateMin &&
      sampleRateHz <= hissLowpassSampleRateMax;
}

bool isValidChannelCount(int channelCount) {
  return channelCount >= hissLowpassChannelCountMin &&
      channelCount <= hissLowpassChannelCountMax;
}

bool isValidDurationSec(double durationSec) {
  return durationSec.isFinite &&
      durationSec >= hissLowpassTimeEpsilon &&
      durationSec <= hissLowpassTimeMax;
}

bool isValidInputIndex(int inputIndex) {
  return inputIndex >= 0 && inputIndex <= hissLowpassInputIndexMax;
}

bool isLegalPoles(int poles) => hissLowpassLegalPoles.contains(poles);

/// Nyquist-safe cap in Hertz: `0.9 * (sampleRate / 2)`, computed
/// as `(9 * sampleRateHz) / 20` so common integer rates stay exact.
double nyquistSafeCapHz(int sampleRateHz) {
  return canonicalizeHissLowpassDouble((9 * sampleRateHz) / 20.0);
}

/// Inclusive applied-cutoff floor for a session. Always 6000 Hz;
/// when the Nyquist-safe cap is below this floor the planner
/// refuses the session instead of lowering the floor.
double appliedCutoffMinHz(int sampleRateHz) {
  return hissLowpassCutoffHzMin;
}

/// Inclusive applied-cutoff ceiling for a session:
/// `min(20000, nyquistSafeCapHz(sampleRate))`.
double appliedCutoffMaxHz(int sampleRateHz) {
  final cap = nyquistSafeCapHz(sampleRateHz);
  if (cap < hissLowpassCutoffHzMax) return cap;
  return hissLowpassCutoffHzMax;
}

/// True when the session's Nyquist-safe cap sits below the 6000 Hz
/// hiss floor, so no legal hiss cutoff exists.
bool nyquistBelowHissRange(int sampleRateHz) {
  return appliedCutoffMaxHz(sampleRateHz) < appliedCutoffMinHz(sampleRateHz);
}

/// Clamp a finite, already-validated cutoff into the session's
/// applied hiss range. [sampleRateHz] must already have a Nyquist
/// cap at or above [hissLowpassCutoffHzMin].
double clampCutoffHz(double cutoffHz, int sampleRateHz) {
  final min = appliedCutoffMinHz(sampleRateHz);
  final max = appliedCutoffMaxHz(sampleRateHz);
  if (cutoffHz < min) return min;
  if (cutoffHz > max) return max;
  return cutoffHz;
}

double clampMix(double mix) {
  if (mix < hissLowpassMixMin) return hissLowpassMixMin;
  if (mix > hissLowpassMixMax) return hissLowpassMixMax;
  return mix;
}

/// True when [graph] would emit the FFmpeg `lowpass` default of
/// 500 Hz as a frequency token. A bare `contains('f=500')` is
/// avoided because it would also match `f=5000`.
bool emitsFfmpegDefaultCutoff(String graph) {
  return graph.contains('f=500:') ||
      graph.contains('f=500.0') ||
      graph.contains('f=500]') ||
      graph.endsWith('f=500') ||
      graph.contains('frequency=500:') ||
      graph.contains('frequency=500.0') ||
      graph.contains('frequency=500]') ||
      graph.endsWith('frequency=500');
}
