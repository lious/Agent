/// Shared validation and canonical JSON helpers for Phase 19.01
/// multicam timecode / audio-envelope alignment. Web-safe: no dart:io.
///
/// Offset sign convention (documented once, used everywhere):
/// [CameraSyncAlignment.relativeOffsetMs] is the start of a camera
/// on the *reference camera's* native timeline. A secondary camera
/// that began recording 650 ms *later* than the reference has
/// `relativeOffsetMs = +650` — its first sample lands at t = +650 ms
/// on the reference timeline (the clap that is at 1.200 s on the
/// reference is at 0.550 s on that secondary camera). A camera that
/// started 350 ms *earlier* has `relativeOffsetMs = -350`.
///
/// The unified timeline is then shifted so the earliest camera starts
/// at `0.0` ms. [CameraSyncAlignment.timelineStartMs] is always
/// `>= 0` and is the FFmpeg `adelay` (milliseconds) needed to place
/// that camera onto the unified timeline.
library;

import '../fx_chain/fx_units.dart';
import '../loudness/canonical_json.dart';

export '../fx_chain/fx_units.dart';
export '../loudness/canonical_json.dart' show formatCanonicalDouble;

/// Default maximum absolute audio / timecode search offset, in ms.
const multicamDefaultMaxSearchOffsetMs = 5000.0;

/// Inclusive floor for [multicamDefaultMaxSearchOffsetMs] range.
const multicamMaxSearchOffsetMsMin = 1.0;

/// Inclusive ceiling (10 minutes) for the search offset, in ms.
const multicamMaxSearchOffsetMsMax = 600000.0;

/// Default peak-NCC confidence threshold in `0..1`.
const multicamDefaultMinConfidence = 0.55;

/// Default envelope hop / RMS window, in milliseconds.
const multicamDefaultEnvelopeHopMs = 5.0;

/// Inclusive floor for the envelope hop, in milliseconds.
const multicamEnvelopeHopMsMin = 0.5;

/// Inclusive ceiling for the envelope hop, in milliseconds.
const multicamEnvelopeHopMsMax = 100.0;

/// Default hybrid / clock-drift warning threshold, in milliseconds.
const multicamDefaultDriftWarningThresholdMs = 40.0;

/// Inclusive floor for the drift warning threshold, in milliseconds.
const multicamDriftWarningThresholdMsMin = 0.1;

/// Inclusive ceiling for the drift warning threshold, in milliseconds.
const multicamDriftWarningThresholdMsMax = 600000.0;

/// Inclusive frame-rate floor, in frames per second.
const multicamFrameRateMin = 1.0;

/// Inclusive frame-rate ceiling, in frames per second.
const multicamFrameRateMax = 240.0;

/// Minimum number of camera tracks accepted by the engine.
const multicamCameraCountMin = 2;

/// Maximum number of camera tracks accepted by the engine.
const multicamCameraCountMax = 8;

/// Minimum accepted PCM sample rate, in Hertz.
const multicamSampleRateHzMin = 1;

/// Maximum accepted PCM sample rate, in Hertz (384 kHz).
const multicamSampleRateHzMax = 384000;

/// Maximum accepted track duration (24 hours), in milliseconds.
const multicamDurationMsMax = 86400000.0;

/// Denominator floor used by the normalized cross-correlation so a
/// silent overlap cannot produce NaN / Infinity.
const multicamNccDenominatorEpsilon = 1e-12;

/// Treat values this close to zero as exact zero.
const multicamUnitEpsilon = 1e-12;

/// Minimum overlap length, in envelope hops, required to accept an
/// NCC lag. Shorter edges are skipped so tiny overlaps cannot
/// inflate the coefficient.
const multicamMinNccOverlapHops = 8;

/// Encode a map with insertion-order keys and canonical numbers.
String encodeCanonicalSyncJson(Map<String, Object?> json) =>
    encodeCanonicalJson(json);

/// Snap a finite value onto the canonical JSON number grid so an
/// in-memory model equals its `toJson` / `fromJson` reconstruction.
double canonicalizeSyncDouble(double value, String name) {
  requireFinite(value, name);
  return double.parse(formatCanonicalDouble(value));
}

/// Snap a unit-interval value onto the canonical grid and clamp to
/// `[0, 1]`.
double canonicalizeUnitInterval(double value, String name) {
  requireInRange(value, name, 0.0, 1.0);
  return canonicalizeSyncDouble(value, name);
}

int requirePositiveInt(int value, String name) {
  if (value <= 0) {
    throw ArgumentError.value(value, name, 'must be a positive integer');
  }
  return value;
}

int requireJsonIntArg(Map<String, Object?> json, String key) {
  final value = json[key];
  if (value is int) return value;
  if (value is num && value.isFinite && value == value.roundToDouble()) {
    return value.toInt();
  }
  throw ArgumentError.value(value, key, 'must be an integer');
}

int requireJsonPositiveIntArg(Map<String, Object?> json, String key) {
  return requirePositiveInt(requireJsonIntArg(json, key), key);
}

int? requireJsonNullableIntArg(Map<String, Object?> json, String key) {
  if (!json.containsKey(key)) {
    throw ArgumentError.value(json, key, 'missing key');
  }
  final value = json[key];
  if (value == null) return null;
  if (value is int) return value;
  if (value is num && value.isFinite && value == value.roundToDouble()) {
    return value.toInt();
  }
  throw ArgumentError.value(value, key, 'must be an integer or null');
}

String? requireJsonNullableStringArg(Map<String, Object?> json, String key) {
  if (!json.containsKey(key)) {
    throw ArgumentError.value(json, key, 'missing key');
  }
  final value = json[key];
  if (value == null) return null;
  if (value is String) return value;
  throw ArgumentError.value(value, key, 'must be a string or null');
}

double? requireJsonNullableFiniteArg(Map<String, Object?> json, String key) {
  if (!json.containsKey(key)) {
    throw ArgumentError.value(json, key, 'missing key');
  }
  final value = json[key];
  if (value == null) return null;
  if (value is num) {
    final number = value.toDouble();
    if (number.isFinite) return number;
  }
  throw ArgumentError.value(value, key, 'must be a finite number or null');
}

Map<String, Object?> asStringKeyedMap(Object? value, String name) {
  if (value is Map<String, Object?>) return value;
  if (value is Map) {
    return {
      for (final entry in value.entries) entry.key.toString(): entry.value,
    };
  }
  throw ArgumentError.value(value, name, 'must be a JSON object');
}

Map<String, Object?>? requireJsonNullableMapArg(
  Map<String, Object?> json,
  String key,
) {
  if (!json.containsKey(key)) {
    throw ArgumentError.value(json, key, 'missing key');
  }
  final value = json[key];
  if (value == null) return null;
  return asStringKeyedMap(value, key);
}

List<double> requireJsonFiniteListArg(Map<String, Object?> json, String key) {
  final raw = requireJsonListArg(json, key);
  final values = <double>[];
  for (var i = 0; i < raw.length; i++) {
    final item = raw[i];
    if (item is! num || !item.toDouble().isFinite) {
      throw ArgumentError.value(item, '$key[$i]', 'must be a finite number');
    }
    values.add(item.toDouble());
  }
  return values;
}

bool listEquals<T>(List<T> a, List<T> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// Nominal (integer) frame count per second for SMPTE math.
///
/// NTSC family rates such as `23.976`, `29.97`, and `59.94` map to
/// 24, 30, and 60. Exact integers (`24`, `25`, `30`, `60`) map to
/// themselves. Any other finite rate in the accepted range must be
/// within `1e-3` of an integer or of `integer / 1.001`.
int nominalSmpteFrameRate(double frameRate, String name) {
  requireInRange(frameRate, name, multicamFrameRateMin, multicamFrameRateMax);
  final exact = frameRate.round();
  if ((frameRate - exact).abs() <= 1e-3 &&
      exact >= 1 &&
      exact <= multicamFrameRateMax.round()) {
    return exact;
  }
  final ntsc = (frameRate * 1.001).round();
  if (ntsc >= 1 &&
      ntsc <= multicamFrameRateMax.round() &&
      (frameRate * 1.001 - ntsc).abs() <= 0.02) {
    return ntsc;
  }
  throw ArgumentError.value(
    frameRate,
    name,
    'must be an integer fps or an NTSC family rate '
    '(e.g. 23.976, 24, 25, 29.97, 30, 50, 59.94, 60)',
  );
}
