/// Shared validation and FFmpeg 7.1.5 unit notes for the Phase 31.04
/// standalone mains-hum notch planner. Web-safe: no dart:io.
///
/// Verified with `ffmpeg -hide_banner -h filter=bandreject` on
/// FFmpeg 7.1.5 plus isolated probes of `/usr/bin/ffmpeg`
/// 7.1.5-0+deb13u1. These facts are probe-locked on that binary,
/// not guessed from older docs:
///   * `frequency` / `f` is `<double>` from 0 to 999999, default
///     **3000**. This mains planner never uses that default, never
///     emits 3000 Hz as a mains preset or compiled notch, never
///     treats a mid-frequency notch as a mains preset, and is not
///     a general EQ. A default-3000 graph knocks out mid-highs
///     and leaves 50 Hz almost untouched.
///   * `width_type` / `t` defaults to `q` (values h/q/o/s/k).
///     Compiled strings always emit the long name `width_type=q`.
///   * `width` / `w` is `<double>` from 0 to 99999, default **0.5**.
///     This increment locks Q=5 and always emits `width=5.0`
///     explicitly; it never relies on the 0.5 default. Q and mix
///     are locked constants, not caller knobs.
///   * `mix` / `m` is `<double>` from 0 to 1, default 1. Compiled
///     strings always emit the long name `mix=1.0`.
///   * The filter also documents `channels`/`c`, `normalize`/`n`,
///     `transform`/`a`, `precision`/`r`, `blocksize`/`b`, and
///     timeline `enable`. This planner never emits those (no
///     `enable` expressions, no channel subset, no extra EQ knobs).
///   * Compiled strings always use the short name `f` and the long
///     names `width_type`, `width`, and `mix`, and always emit all
///     four in that fixed key order for determinism. Canonical
///     filter numbers use a trailing `.0` for exact integers
///     (e.g. `f=50.0`, `width=5.0`, `mix=1.0`).
///   * Locked graph shapes:
///     `[0:a]bandreject=f=50.0:width_type=q:width=5.0:mix=1.0[mhn_out]`
///     `[0:a]bandreject=f=60.0:width_type=q:width=5.0:mix=1.0[mhn_out]`
///     50 Hz + odd harmonics, comma-chained on one stream with a
///     single output pad:
///     `[0:a]bandreject=f=50.0:width_type=q:width=5.0:mix=1.0,bandreject=f=150.0:width_type=q:width=5.0:mix=1.0,bandreject=f=250.0:width_type=q:width=5.0:mix=1.0[mhn_out]`
///     60 Hz + odd harmonics uses the same shape at 60 / 180 / 300.
///   * The output pad is always `mhn_out`. It is never `rhp_out` or
///     `hlp_out`. `bandreject` does not change duration; expected
///     output duration equals program duration.
///   * Frequency policy (locked here, in the planner, and in tests).
///     Documented mains fundamentals are only 50 Hz and 60 Hz, with
///     very narrow inclusive windows:
///       - [49, 51] resolves to 50.0
///       - [59, 61] resolves to 60.0
///       - Exact 50.0 or 60.0: no clamp warning
///       - Finite values inside a window but not exact: clamp to
///         50.0 or 60.0 and warn `frequency_clamped`
///       - Finite values outside both windows — including 0, 40,
///         55, 80, 500, 3000, or any mid-notch — empty graph plus
///         error `invalid_mains_frequency`. The planner never
///         silently clamps 3000 (or anything else outside the
///         windows) into the mains range, never emits
///         `bandreject=f=3000` as a success path, and never emits
///         a bare default `bandreject`.
///       - Non-finite fundamental: empty graph plus
///         `invalid_mains_frequency`
///     After resolving the fundamental F, every emitted notch
///     frequency must be strictly less than Nyquist (`sr/2`). If
///     the fundamental itself is >= Nyquist: empty graph plus
///     error `frequency_above_nyquist`. If harmonics are requested
///     and a harmonic is >= Nyquist: omit that harmonic stage and
///     warn `harmonic_above_nyquist`; if the fundamental still
///     qualifies, still emit the remaining stages (the fundamental
///     and any in-band harmonics). Do not drop into a mid-frequency
///     notch or the 3000 Hz default. Invalid poles / width / mix
///     are not caller inputs in this increment.
///   * This planner never emits a default bare `bandreject`,
///     `highpass`, `lowpass`, `afftdn`, `deesser`, `equalizer`
///     (this phase does not use equalizer for harmonics),
///     `adeclick`, `adeclip`, `loudnorm`, `adelay`, a room-tone
///     bed, or any pad other than `mhn_out`. It never forges
///     hum-detection timestamps, never reads a dialogue-cleanup
///     diagnostic profile, never reuses the occupied preset id
///     `outdoor_wind_rumble`, never reuses the rumble preset ids
///     `rumble_cut_40` / `rumble_cut_80` / `rumble_cut_120`, and
///     never reuses the hiss preset ids `hiss_cut_8k` /
///     `hiss_cut_10k` / `hiss_cut_12k`.
library;

import '../fx_chain/fx_units.dart';
import '../loudness/canonical_json.dart';

export '../fx_chain/fx_units.dart';
export '../loudness/canonical_json.dart' show formatCanonicalDouble;

/// Comparison epsilon used for fundamental / frequency decisions,
/// in Hertz as documented at the call site.
const mainsHumNotchEpsilon = 1e-6;

/// Default sample rate used when the caller does not supply one, in Hz.
const mainsHumNotchDefaultSampleRateHz = 48000;

/// Accepted sample-rate floor, in Hz. Any positive rate is accepted
/// so Nyquist rejection can be tested against 50 / 60 Hz and their
/// odd harmonics; non-positive rates are `invalid_sample_rate`.
const mainsHumNotchSampleRateMin = 1;

/// Accepted sample-rate ceiling, in Hz.
const mainsHumNotchSampleRateMax = 192000;

/// Default channel count used when the caller does not supply one.
const mainsHumNotchDefaultChannelCount = 2;

/// Accepted channel-count floor.
const mainsHumNotchChannelCountMin = 1;

/// Accepted channel-count ceiling.
const mainsHumNotchChannelCountMax = 32;

/// Accepted program-duration floor, in seconds. Must be > 0; values
/// at or below this epsilon are rejected as invalid duration.
const mainsHumNotchTimeEpsilon = 1e-6;

/// Accepted program-duration ceiling, in seconds.
const mainsHumNotchTimeMax = 3600.0;

/// Catalogued / resolved 50 Hz mains fundamental, in Hertz.
const mainsHumNotchHz50 = 50.0;

/// Catalogued / resolved 60 Hz mains fundamental, in Hertz.
const mainsHumNotchHz60 = 60.0;

/// Inclusive lower bound of the 50 Hz mains window, in Hertz.
const mainsHumNotchWindow50MinHz = 49.0;

/// Inclusive upper bound of the 50 Hz mains window, in Hertz.
const mainsHumNotchWindow50MaxHz = 51.0;

/// Inclusive lower bound of the 60 Hz mains window, in Hertz.
const mainsHumNotchWindow60MinHz = 59.0;

/// Inclusive upper bound of the 60 Hz mains window, in Hertz.
const mainsHumNotchWindow60MaxHz = 61.0;

/// Locked `bandreject` width (Q) for this increment. Not a caller
/// knob. Must be emitted explicitly; FFmpeg's width default is 0.5.
const mainsHumNotchWidth = 5.0;

/// Locked `bandreject` mix for this increment. Not a caller knob.
const mainsHumNotchMix = 1.0;

/// Maximum FFmpeg input index accepted on a bed.
const mainsHumNotchInputIndexMax = 64;

/// JavaScript-safe inclusive cap for a sample count. This package
/// never uses a 64-bit signed-integer maximum literal.
const mainsHumNotchSampleCountMax = (1 << 53) - 1;

/// Odd-harmonic multipliers stacked on the resolved fundamental
/// when harmonics are requested (F, 3F, 5F).
const mainsHumNotchOddHarmonicMultipliers = <int>[1, 3, 5];

/// Legal compiled notch frequencies for this increment. Harmonics
/// are always computed from the resolved 50.0 / 60.0 catalog
/// values, never from a pre-clamp request such as 49.2.
const mainsHumNotchLegalNotchHz = <double>[
  50.0,
  150.0,
  250.0,
  60.0,
  180.0,
  300.0,
];

/// FFmpeg 7.1.5 `bandreject` default frequency, in Hertz.
/// Documented only so this planner can refuse it; it is never a
/// mains preset and never a compiled notch.
const mainsHumNotchFfmpegDefaultFrequencyHz = 3000.0;

/// Occupied dialogue-cleanup preset id. This planner must never
/// reuse it as a mains-hum preset identifier.
const mainsHumNotchForbiddenDialogueCleanupPresetId = 'outdoor_wind_rumble';

/// Occupied standalone rumble highpass preset ids.
const mainsHumNotchForbiddenRumblePresetIds = <String>{
  'rumble_cut_40',
  'rumble_cut_80',
  'rumble_cut_120',
};

/// Occupied standalone hiss lowpass preset ids.
const mainsHumNotchForbiddenHissPresetIds = <String>{
  'hiss_cut_8k',
  'hiss_cut_10k',
  'hiss_cut_12k',
};

/// Snap a finite double to the canonical JSON number grammar so a
/// value survives `toCanonicalJson` / `fromJson` with exact equality.
double canonicalizeMainsHumNotchDouble(double value) {
  requireFinite(value, 'canonical.double');
  return double.parse(formatCanonicalDouble(value));
}

/// Canonicalize [value] when it is finite; leave non-finite values
/// untouched so the planner can return a structured error instead of
/// throwing from the input constructor.
double canonicalizeIfFinite(double value) {
  if (!value.isFinite) return value;
  return canonicalizeMainsHumNotchDouble(value);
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

bool? optionalJsonBoolArg(Map<String, Object?> json, String key) {
  if (!json.containsKey(key) || json[key] == null) return null;
  return requireJsonBoolArg(json, key);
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

List<double> requireJsonFiniteDoubleList(
  Map<String, Object?> json,
  String key,
) {
  final raw = requireJsonListArg(json, key);
  final values = <double>[];
  for (final item in raw) {
    if (item is! num) {
      throw ArgumentError.value(item, key, 'each entry must be a number');
    }
    final number = item.toDouble();
    if (!number.isFinite) {
      throw ArgumentError.value(item, key, 'each entry must be finite');
    }
    values.add(number);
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

/// Format a `bandreject` numeric token (`f`, `width`, or `mix`).
String formatFilterOption(double value) => formatFilterNumber(value);

bool nearlyEqual(double a, double b, [double epsilon = mainsHumNotchEpsilon]) {
  return (a - b).abs() <= epsilon;
}

bool isValidSampleRate(int sampleRateHz) {
  return sampleRateHz >= mainsHumNotchSampleRateMin &&
      sampleRateHz <= mainsHumNotchSampleRateMax;
}

bool isValidChannelCount(int channelCount) {
  return channelCount >= mainsHumNotchChannelCountMin &&
      channelCount <= mainsHumNotchChannelCountMax;
}

bool isValidDurationSec(double durationSec) {
  return durationSec.isFinite &&
      durationSec >= mainsHumNotchTimeEpsilon &&
      durationSec <= mainsHumNotchTimeMax;
}

bool isValidInputIndex(int inputIndex) {
  return inputIndex >= 0 && inputIndex <= mainsHumNotchInputIndexMax;
}

/// Nyquist frequency in Hertz: `sampleRate / 2`. Emitted notches
/// must be strictly below this value.
double nyquistHz(int sampleRateHz) {
  return canonicalizeMainsHumNotchDouble(sampleRateHz / 2.0);
}

/// True when [frequencyHz] is strictly less than Nyquist (`sr/2`).
bool isStrictlyBelowNyquist(double frequencyHz, int sampleRateHz) {
  return frequencyHz < nyquistHz(sampleRateHz);
}

/// Resolve a caller-supplied or preset fundamental into 50.0 or
/// 60.0 when it sits in a documented mains window; otherwise null.
double? resolvedMainsFundamentalHz(double requestedHz) {
  if (!requestedHz.isFinite) return null;
  if (requestedHz >= mainsHumNotchWindow50MinHz &&
      requestedHz <= mainsHumNotchWindow50MaxHz) {
    return mainsHumNotchHz50;
  }
  if (requestedHz >= mainsHumNotchWindow60MinHz &&
      requestedHz <= mainsHumNotchWindow60MaxHz) {
    return mainsHumNotchHz60;
  }
  return null;
}

/// True when a resolved fundamental was already exact 50.0 or 60.0
/// and therefore must not raise `frequency_clamped`.
bool isExactResolvedFundamental(double requestedHz, double appliedHz) {
  return nearlyEqual(requestedHz, appliedHz);
}

/// Catalog odd-harmonic notch list for a resolved 50.0 or 60.0
/// fundamental: `[F, 3F, 5F]`.
List<double> catalogOddHarmonicNotches(double fundamentalHz) {
  requireFinite(fundamentalHz, 'fundamentalHz');
  if (!nearlyEqual(fundamentalHz, mainsHumNotchHz50) &&
      !nearlyEqual(fundamentalHz, mainsHumNotchHz60)) {
    throw ArgumentError.value(
      fundamentalHz,
      'fundamentalHz',
      'harmonics are only catalogued for 50.0 or 60.0 Hz',
    );
  }
  return [
    for (final multiplier in mainsHumNotchOddHarmonicMultipliers)
      canonicalizeMainsHumNotchDouble(multiplier * fundamentalHz),
  ];
}

/// Keep notches that are strictly below Nyquist, preserving order.
List<double> notchesBelowNyquist(List<double> notchHz, int sampleRateHz) {
  return [
    for (final frequency in notchHz)
      if (isStrictlyBelowNyquist(frequency, sampleRateHz)) frequency,
  ];
}

bool isLegalNotchFrequency(double frequencyHz) {
  for (final legal in mainsHumNotchLegalNotchHz) {
    if (nearlyEqual(frequencyHz, legal)) return true;
  }
  return false;
}

bool isLegalNotchSet(List<double> notchHz) {
  if (notchHz.isEmpty) return false;
  final applied = [
    for (final frequency in notchHz) canonicalizeMainsHumNotchDouble(frequency),
  ];
  const legalSets = <List<double>>[
    [50.0],
    [50.0, 150.0],
    [50.0, 150.0, 250.0],
    [60.0],
    [60.0, 180.0],
    [60.0, 180.0, 300.0],
  ];
  for (final legal in legalSets) {
    if (applied.length != legal.length) continue;
    var matches = true;
    for (var i = 0; i < legal.length; i++) {
      if (!nearlyEqual(applied[i], legal[i])) {
        matches = false;
        break;
      }
    }
    if (matches) return true;
  }
  return false;
}

/// True when [graph] would emit the FFmpeg `bandreject` default of
/// 3000 Hz as a frequency token. A bare `contains('f=3000')` is
/// avoided because it would also match a hypothetical `f=30000`.
bool emitsFfmpegDefaultFrequency(String graph) {
  return graph.contains('f=3000:') ||
      graph.contains('f=3000.0') ||
      graph.contains('f=3000]') ||
      graph.endsWith('f=3000') ||
      graph.contains('frequency=3000:') ||
      graph.contains('frequency=3000.0') ||
      graph.contains('frequency=3000]') ||
      graph.endsWith('frequency=3000');
}

/// True when [graph] contains a `bandreject` stage that relies on
/// the implicit 3000 Hz default (bare `bandreject` or a stage
/// whose first option is not `f=`).
bool emitsBareDefaultBandreject(String graph) {
  if (graph.isEmpty) return false;
  var start = 0;
  while (true) {
    final index = graph.indexOf('bandreject', start);
    if (index < 0) return false;
    if (!graph.startsWith('bandreject=f=', index)) return true;
    start = index + 'bandreject=f='.length;
  }
}

bool isForbiddenPresetId(String id) {
  return id == mainsHumNotchForbiddenDialogueCleanupPresetId ||
      mainsHumNotchForbiddenRumblePresetIds.contains(id) ||
      mainsHumNotchForbiddenHissPresetIds.contains(id);
}
