/// Shared validation and FFmpeg 7.1.5 unit notes for the Phase 24.04
/// editorial edit-join crossfade planner. Web-safe: no dart:io.
///
/// Verified with `ffmpeg -hide_banner -h filter=...` on FFmpeg 7.1.5:
///   * `acrossfade` crossfades exactly two inputs on this binary
///     (`crossfade0`, `crossfade1`). There is no `n` / `inputs`
///     option. `duration` / `d` is a time duration in seconds and
///     overrides `nb_samples` / `ns` when set. `overlap` / `o` is a
///     boolean (default true); `o=1` overlaps the first stream's
///     end with the second stream's start, and the output duration
///     is `len0 + len1 - d`. `curve1` / `c1` and `curve2` / `c2`
///     default to `tri` (linear slope). `hsin` is the half-of-sine
///     (equal-power) curve. Compiled fade strings always use
///     `d`, `o`, `c1`, `c2` in that order, with `o=1`.
///   * A live probe on this 7.1.5 binary confirmed: two 1.000 s
///     inputs with `d=0.01:o=1` produce 1.990 s; `d` equal to both
///     input lengths is accepted; `d` greater than an input length
///     can emit an empty file. The planner therefore never writes a
///     duration longer than `min(incoming, outgoing)`, and never a
///     negative duration.
///   * `afade` `type` / `t` is `in` or `out`. `start_time` / `st`
///     and `duration` / `d` are time durations in seconds; when `d`
///     is set it overrides `nb_samples`. `curve` / `c` defaults to
///     `tri`. This compiler prefers `acrossfade` for the overlap
///     itself and does not emit `afade` on the default path.
///   * `concat` `n` is the segment count, `v` the video stream
///     count, and `a` the audio stream count. Compiled hard-join
///     strings always use `n`, `v`, `a` in that order, with
///     `v=0:a=1`.
///   * `atrim` `start` / `end` are time durations in seconds.
///     Compiled strings always use `start`, `end` in that order.
///     `start_sample` / `end_sample` are not used here.
///   * `asetpts=PTS-STARTPTS` resets timestamps after every trim so
///     `concat` / `acrossfade` see a continuous 0-based series.
///   * `asplit` `outputs` is the number of copies (default 2).
///     Compiled strings always use `asplit=outputs=<n>`.
///   * This planner does not emit `aloop`, `amix`, `apad`, `adelay`,
///     or any room-tone / ambience fill. It only smooths editorial
///     seams (or reports a hard cut).
library;

import '../fx_chain/fx_units.dart';
import '../loudness/canonical_json.dart';

export '../fx_chain/fx_units.dart';
export '../loudness/canonical_json.dart' show formatCanonicalDouble;

/// Comparison epsilon used for duration decisions, in seconds.
const editJoinSmoothEpsilon = 1e-6;

/// Default sample rate used when the caller does not supply one, in Hz.
const editJoinSmoothDefaultSampleRateHz = 48000;

/// Accepted sample-rate floor, in Hz.
const editJoinSmoothSampleRateMin = 8000;

/// Accepted sample-rate ceiling, in Hz.
const editJoinSmoothSampleRateMax = 192000;

/// Accepted timeline / duration floor, in seconds.
const editJoinSmoothTimeMin = 0.0;

/// Accepted timeline / duration ceiling, in seconds.
const editJoinSmoothTimeMax = 3600.0;

/// Inclusive floor for a requested or applied crossfade, in seconds.
const editJoinSmoothCrossfadeAbsMin = 0.0;

/// Inclusive ceiling for a requested or applied crossfade, in seconds
/// (1 s). Well above the catalogued 80 ms music-edit cap.
const editJoinSmoothCrossfadeAbsMax = 1.0;

/// Duration-error tolerance floor used by presets / E2E, in seconds.
const editJoinSmoothToleranceAbsMin = 0.001;

/// Duration-error tolerance ceiling, in seconds.
const editJoinSmoothToleranceAbsMax = 1.0;

/// Default window used to inspect an unsmoothed seam, in seconds.
const editJoinSmoothDefaultSeamWindowSec = 0.010;

/// Inclusive floor for a seam-inspection window, in seconds.
const editJoinSmoothSeamWindowAbsMin = 0.001;

/// Inclusive ceiling for a seam-inspection window, in seconds.
const editJoinSmoothSeamWindowAbsMax = 0.100;

/// Inclusive floor for a reported linear peak or click.
const editJoinSmoothPeakAbsMin = 0.0;

/// Inclusive ceiling for a reported linear peak or click (a
/// worst-case polarity flip at full scale is a click of 2.0).
const editJoinSmoothPeakAbsMax = 4.0;

/// Maximum FFmpeg input index accepted on a segment.
const editJoinSmoothInputIndexMax = 64;

/// JavaScript-safe inclusive cap for a sample count. This package
/// never uses a 64-bit signed-integer maximum literal.
const editJoinSmoothSampleCountMax = (1 << 53) - 1;

/// Snap a finite double to the canonical JSON number grammar so a
/// value survives `toCanonicalJson` / `fromJson` with exact equality.
double canonicalizeEditJoinSmoothDouble(double value) {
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

List<double?> requireJsonNullableDoubleListArg(
  Map<String, Object?> json,
  String key,
) {
  final raw = requireJsonListArg(json, key);
  final values = <double?>[];
  for (final item in raw) {
    if (item == null) {
      values.add(null);
      continue;
    }
    if (item is num && item.toDouble().isFinite) {
      values.add(item.toDouble());
      continue;
    }
    throw ArgumentError.value(
      item,
      key,
      'each entry must be a finite number or null',
    );
  }
  return values;
}

/// Format a time duration written into FFmpeg 7.1.5 duration options
/// (`atrim` `start` / `end`, `acrossfade` `d`).
String formatFilterTime(double seconds) => formatFilterNumber(seconds);

bool nearlyEqual(double a, double b, [double epsilon = editJoinSmoothEpsilon]) {
  return (a - b).abs() <= epsilon;
}

int requireSampleRate(int sampleRateHz) {
  if (sampleRateHz < editJoinSmoothSampleRateMin ||
      sampleRateHz > editJoinSmoothSampleRateMax) {
    throw ArgumentError.value(
      sampleRateHz,
      'sampleRateHz',
      'must be in $editJoinSmoothSampleRateMin..$editJoinSmoothSampleRateMax',
    );
  }
  return sampleRateHz;
}

/// Convert a duration in seconds to a whole, non-negative sample
/// count at [sampleRateHz], rounding toward zero so a fade can never
/// exceed the available handle. Zero is allowed (a hard join).
int durationToSamples(double seconds, int sampleRateHz) {
  requireFinite(seconds, 'durationSec');
  requireSampleRate(sampleRateHz);
  if (seconds <= 0) return 0;
  final samples = (seconds * sampleRateHz).floor();
  if (samples <= 0) return 0;
  if (samples > editJoinSmoothSampleCountMax) {
    return editJoinSmoothSampleCountMax;
  }
  return samples;
}

double samplesToDuration(int samples, int sampleRateHz) {
  requireSampleRate(sampleRateHz);
  if (samples < 0) {
    throw ArgumentError.value(samples, 'samples', 'must be >= 0');
  }
  if (samples == 0) return 0.0;
  return canonicalizeEditJoinSmoothDouble(samples / sampleRateHz);
}

int requireInputIndex(int inputIndex) {
  if (inputIndex < 0 || inputIndex > editJoinSmoothInputIndexMax) {
    throw ArgumentError.value(
      inputIndex,
      'inputIndex',
      'must be in 0..$editJoinSmoothInputIndexMax',
    );
  }
  return inputIndex;
}
