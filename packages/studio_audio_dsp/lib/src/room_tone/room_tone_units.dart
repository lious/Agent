/// Shared validation and FFmpeg 7.1.5 unit notes for the Phase 22.01
/// room-tone / ambience heal planner. Web-safe: no dart:io.
///
/// Verified with `ffmpeg -hide_banner -h filter=...` on FFmpeg 7.1.5
/// and with live probes of `aloop` / `acrossfade`:
///   * `atrim` `start` / `end` / `duration` are time durations in
///     seconds (the FFmpeg duration grammar). `start_sample` /
///     `end_sample` count samples and are not used here.
///   * `afade` `type` / `t` is `in` or `out`. `start_time` / `st` and
///     `duration` / `d` are time durations in seconds; when `d` is
///     set it overrides `nb_samples`. `curve` / `c` defaults to
///     `tri` (linear slope). Compiled strings always use
///     `t`, `st`, `d`, `curve` in that order.
///   * `acrossfade` crossfades exactly two inputs on this 7.1.5
///     binary — the later `n` / `inputs` option is not present
///     (`Option not found`). `duration` / `d` is a time duration in
///     seconds and overrides `nb_samples` when set. `overlap` / `o`
///     is a boolean (default true); `o=1` overlaps the first
///     stream's end with the second stream's start, and the output
///     duration is `len0 + len1 - d`. `curve1` / `c1` and
///     `curve2` / `c2` default to `tri`. Compiled strings always
///     use `d`, `o`, `c1`, `c2` in that order.
///   * `aloop` `loop` is the number of *extra* repeats (0 keeps the
///     input once, 1 plays it twice, -1 is infinite). `size` is the
///     number of samples to loop and is required — with the default
///     `size=0`, extra loops produce no additional audio. `start`
///     is a sample index (default 0). `time` is a loop-start
///     timestamp in seconds, used only when `start=-1`. Compiled
///     strings always use `loop`, `size` in that order.
///   * `asetpts=PTS-STARTPTS` resets timestamps after every trim so
///     `concat` sees a continuous 0-based series.
///   * `concat` `n` is the segment count, `v` the video stream
///     count, and `a` the audio stream count. Compiled strings
///     always use `n`, `v`, `a` in that order, with `v=0:a=1`.
///   * `adelay` `delays` are milliseconds by default; append `s`
///     for seconds or `S` for samples. This planner inserts the
///     fill with `atrim` + `concat` instead, so it does not emit
///     `adelay`.
///   * `amix` `dropout_transition` is in seconds and `normalize`
///     defaults to true. This planner does not emit `amix`.
library;

import '../dsp_math.dart';
import '../fx_chain/fx_units.dart';
import '../loudness/canonical_json.dart';

export '../fx_chain/fx_units.dart';
export '../loudness/canonical_json.dart' show formatCanonicalDouble;

/// Comparison epsilon used for duration / energy decisions, in seconds
/// or dB.
const roomToneEpsilon = 1e-6;

/// Default sample rate used when the caller does not supply one, in Hz.
const roomToneDefaultSampleRateHz = 48000;

/// Accepted sample-rate floor, in Hz.
const roomToneSampleRateMin = 8000;

/// Accepted sample-rate ceiling, in Hz.
const roomToneSampleRateMax = 192000;

/// Accepted timeline / duration floor, in seconds.
const roomToneTimeMin = 0.0;

/// Accepted timeline / duration ceiling, in seconds.
const roomToneTimeMax = 3600.0;

/// Accepted measured energy floor, in dBFS.
const roomToneDbMin = -120.0;

/// Accepted measured energy ceiling, in dBFS.
const roomToneDbMax = 12.0;

/// Likelihood floor (speech / music), unitless.
const roomToneLikelihoodMin = 0.0;

/// Likelihood ceiling (speech / music), unitless.
const roomToneLikelihoodMax = 1.0;

/// Planner selection-weight floor.
const roomToneWeightMin = 0.0;

/// Planner selection-weight ceiling.
const roomToneWeightMax = 100.0;

/// Crossfade floor used as a hard clamp, in seconds (5 ms).
const roomToneCrossfadeAbsMin = 0.005;

/// Crossfade ceiling used as a hard clamp, in seconds (250 ms).
const roomToneCrossfadeAbsMax = 0.25;

/// Absolute minimum usable sample length, in seconds (50 ms).
const roomToneSampleAbsMin = 0.05;

/// Maximum extra `aloop` repeats. Comfortably covers the longest
/// catalogued gap at the shortest legal cycle; well below any
/// JavaScript-unsafe integer.
const roomToneMaxLoopCount = 64;

/// Snap a finite double to the canonical JSON number grammar so a
/// value survives `toCanonicalJson` / `fromJson` with exact equality.
double canonicalizeRoomToneDouble(double value) {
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

/// Format a time duration written into FFmpeg 7.1.5 duration options
/// (`atrim` `start` / `end`, `afade` `st` / `d`, `acrossfade` `d`).
String formatFilterTime(double seconds) => formatFilterNumber(seconds);

int clampLoopCount(int value) {
  if (value < 0) return 0;
  if (value > roomToneMaxLoopCount) return roomToneMaxLoopCount;
  return value;
}

int requireSampleRate(int sampleRateHz) {
  if (sampleRateHz < roomToneSampleRateMin ||
      sampleRateHz > roomToneSampleRateMax) {
    throw ArgumentError.value(
      sampleRateHz,
      'sampleRateHz',
      'must be in $roomToneSampleRateMin..$roomToneSampleRateMax',
    );
  }
  return sampleRateHz;
}

/// Convert a duration in seconds to a whole sample count at
/// [sampleRateHz], rounding to the nearest sample and rejecting a
/// non-positive result.
int durationToSamples(double seconds, int sampleRateHz) {
  requireFinite(seconds, 'durationSec');
  requireSampleRate(sampleRateHz);
  final samples = (seconds * sampleRateHz).round();
  if (samples < 1) {
    throw ArgumentError.value(
      seconds,
      'durationSec',
      'must convert to at least one sample at $sampleRateHz Hz',
    );
  }
  return samples;
}

double samplesToDuration(int samples, int sampleRateHz) {
  requireSampleRate(sampleRateHz);
  if (samples < 1) {
    throw ArgumentError.value(samples, 'samples', 'must be >= 1');
  }
  return canonicalizeRoomToneDouble(samples / sampleRateHz);
}

bool nearlyEqual(double a, double b, [double epsilon = roomToneEpsilon]) {
  return (a - b).abs() <= epsilon;
}

double clampDoubleTo(double value, double min, double max) {
  return clampDouble(value, min, max);
}
