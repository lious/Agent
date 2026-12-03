/// Shared validation, dB/linear conversion, and deterministic FFmpeg
/// number formatting for the Phase 13.01 audio FX chain.
/// Web-safe: no dart:io.
///
/// FFmpeg 7.1.5 units, verified with `ffmpeg -h filter=...`:
///   * `acompressor` `threshold` is linear amplitude (0.000976563..1),
///     not dB. Default 0.125 is about -18 dBFS. `makeup` is a linear
///     gain (1..64). `knee` is a linear ratio (1..8). Attack/release
///     are milliseconds. `ratio` is a unitless ratio (1..20).
///   * `agate` `threshold` and `range` are linear amplitudes (0..1).
///     `range` is the closed-gate gain (0 = mute, 1 = no reduction).
///   * `alimiter` `limit` is linear (0.0625..1). Attack/release are
///     milliseconds.
///   * `deesser` uses 0..1 intensity (`i`), max de-essing (`m`), and
///     "frequency content to keep" (`f`) — `f` is not a Hertz value.
///   * EQ filters (`highpass` / `lowshelf` / `equalizer` / `highshelf`
///     / `lowpass`) take Hertz, Q (`width_type=q`), and dB gain.
library;

import '../dsp_math.dart';
import '../loudness/canonical_json.dart';

/// Linear amplitude floor of FFmpeg 7.1.5 `acompressor` `threshold`.
const ffmpegCompressorThresholdLinearMin = 0.000976563;

/// Linear amplitude ceiling of FFmpeg 7.1.5 `acompressor` `threshold`.
const ffmpegCompressorThresholdLinearMax = 1.0;

/// Linear makeup floor of FFmpeg 7.1.5 `acompressor` `makeup` (0 dB).
const ffmpegCompressorMakeupLinearMin = 1.0;

/// Linear makeup ceiling of FFmpeg 7.1.5 `acompressor` `makeup`.
const ffmpegCompressorMakeupLinearMax = 64.0;

/// Linear knee floor of FFmpeg 7.1.5 `acompressor` / `agate` `knee`.
const ffmpegKneeLinearMin = 1.0;

/// Linear knee ceiling of FFmpeg 7.1.5 `acompressor` / `agate` `knee`.
const ffmpegKneeLinearMax = 8.0;

/// Linear ceiling of FFmpeg 7.1.5 `alimiter` `limit` (0 dBFS).
const ffmpegLimiterLimitLinearMin = 0.0625;

/// Linear floor of FFmpeg 7.1.5 `alimiter` `limit`.
const ffmpegLimiterLimitLinearMax = 1.0;

/// Convert a finite decibel value to a strictly positive linear
/// amplitude. Unlike [dbToLinear], non-finite inputs are rejected.
double dbToLinearAmplitude(double db, String name) {
  requireFinite(db, name);
  final linear = dbToLinear(db);
  if (!linear.isFinite || linear <= 0) {
    throw ArgumentError.value(db, name, 'must convert to a positive linear amplitude');
  }
  return linear;
}

/// Convert a strictly positive finite linear amplitude to decibels.
double linearAmplitudeToDb(double linear, String name) {
  requireFinite(linear, name);
  if (linear <= 0) {
    throw ArgumentError.value(linear, name, 'must be a positive linear amplitude');
  }
  return linearToDb(linear);
}

/// Deterministic FFmpeg filter-graph number (no scientific notation).
String formatFilterNumber(double value) {
  requireFinite(value, 'filter.number');
  return formatCanonicalDouble(value);
}

void requireFinite(double value, String name) {
  if (!value.isFinite) {
    throw ArgumentError.value(value, name, 'must be a finite number');
  }
}

void requireInRange(double value, String name, double min, double max) {
  requireFinite(value, name);
  if (value < min || value > max) {
    throw ArgumentError.value(value, name, 'must be in $min..$max');
  }
}

void requireNonEmpty(String value, String name) {
  if (value.isEmpty) {
    throw ArgumentError.value(value, name, 'must not be empty');
  }
}

bool requireJsonBoolArg(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is! bool) {
    throw ArgumentError.value(value, key, 'must be a boolean');
  }
  return value;
}

String requireJsonStringArg(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is! String) {
    throw ArgumentError.value(value, key, 'must be a string');
  }
  return value;
}

double requireJsonFiniteArg(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is! num) {
    throw ArgumentError.value(value, key, 'must be a finite number');
  }
  final number = value.toDouble();
  if (!number.isFinite) {
    throw ArgumentError.value(value, key, 'must be a finite number');
  }
  return number;
}

Map<String, Object?> requireJsonMapArg(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is Map<String, Object?>) return value;
  if (value is Map) {
    return {
      for (final entry in value.entries) entry.key.toString(): entry.value,
    };
  }
  throw ArgumentError.value(value, key, 'must be an object');
}

List<Object?> requireJsonListArg(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is List<Object?>) return value;
  if (value is List) return List<Object?>.from(value);
  throw ArgumentError.value(value, key, 'must be a list');
}

String encodeCanonicalFxJson(Map<String, Object?> json) =>
    encodeCanonicalJson(json);
