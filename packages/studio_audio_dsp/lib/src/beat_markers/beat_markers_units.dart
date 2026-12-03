/// Shared validation and canonical JSON helpers for Phase 16.01
/// beat-energy markers. Web-safe: no dart:io.
library;

import '../fx_chain/fx_units.dart';
import '../loudness/canonical_json.dart';

export '../fx_chain/fx_units.dart';
export '../loudness/canonical_json.dart' show formatCanonicalDouble;

/// Minimum accepted sample rate, in Hertz.
const beatMarkerSampleRateHzMin = 1;

/// Maximum accepted sample rate, in Hertz (384 kHz).
const beatMarkerSampleRateHzMax = 384000;

/// Minimum analysis window length, in samples.
const beatMarkerWindowSizeMin = 16;

/// Maximum analysis window length, in samples.
const beatMarkerWindowSizeMax = 16384;

/// Inclusive sensitivity floor.
const beatMarkerSensitivityMin = 0.0;

/// Inclusive sensitivity ceiling.
const beatMarkerSensitivityMax = 1.0;

/// Default analysis window length, in samples.
const beatMarkerDefaultWindowSize = 1024;

/// Default hop length, in samples.
const beatMarkerDefaultHopSize = 256;

/// Default onset sensitivity in `0..1` (higher = more detections).
const beatMarkerDefaultSensitivity = 0.5;

/// Default minimum interval between accepted beats, in milliseconds.
const beatMarkerDefaultMinBeatIntervalMs = 200.0;

/// Default inclusive lower BPM bound.
const beatMarkerDefaultMinBpm = 60.0;

/// Default inclusive upper BPM bound.
const beatMarkerDefaultMaxBpm = 200.0;

/// Absolute BPM floor accepted by [AudioBeatEnergyConfig].
const beatMarkerBpmAbsMin = 20.0;

/// Absolute BPM ceiling accepted by [AudioBeatEnergyConfig].
const beatMarkerBpmAbsMax = 400.0;

/// Minimum allowed [AudioBeatEnergyConfig.minBeatIntervalMs].
const beatMarkerMinBeatIntervalMsMin = 1.0;

/// Maximum allowed [AudioBeatEnergyConfig.minBeatIntervalMs] (10 s).
const beatMarkerMinBeatIntervalMsMax = 10000.0;

/// Maximum track duration accepted by the detector (24 hours), in ms.
const beatMarkerDurationMsMax = 86400000.0;

/// Canonical millisecond quantization (1 microsecond).
const beatMarkerMsQuantum = 1e-3;

/// Energy / confidence comparison epsilon.
const beatMarkerUnitEpsilon = 1e-12;

/// Encode a map with insertion-order keys and canonical number formatting.
String encodeCanonicalBeatJson(Map<String, Object?> json) =>
    encodeCanonicalJson(json);

/// Snap a finite millisecond value to a stable microsecond grid.
double quantizeMs(double ms, String name) {
  requireFinite(ms, name);
  if (ms.abs() < beatMarkerUnitEpsilon) return 0.0;
  return (ms / beatMarkerMsQuantum).roundToDouble() * beatMarkerMsQuantum;
}

/// Snap a finite unit-interval value to 8 decimal places and clamp to
/// `[0, 1]`.
double quantizeUnitInterval(double value, String name) {
  requireInRange(value, name, 0.0, 1.0);
  if (value.abs() < beatMarkerUnitEpsilon) return 0.0;
  if ((1.0 - value).abs() < beatMarkerUnitEpsilon) return 1.0;
  final scaled = (value * 1e8).roundToDouble() / 1e8;
  if (scaled <= 0.0) return 0.0;
  if (scaled >= 1.0) return 1.0;
  return scaled;
}

/// Snap a finite BPM value, mapping a true zero onto `0.0`.
double quantizeBpm(double bpm, String name) {
  requireFinite(bpm, name);
  if (bpm.abs() < beatMarkerUnitEpsilon) return 0.0;
  return (bpm * 1e8).roundToDouble() / 1e8;
}

int requirePositiveInt(int value, String name) {
  if (value <= 0) {
    throw ArgumentError.value(value, name, 'must be a positive integer');
  }
  return value;
}

int requireJsonPositiveIntArg(Map<String, Object?> json, String key) {
  final value = json[key];
  int? number;
  if (value is int) {
    number = value;
  } else if (value is num && value == value.roundToDouble()) {
    number = value.toInt();
  }
  if (number == null) {
    throw ArgumentError.value(value, key, 'must be an integer');
  }
  return requirePositiveInt(number, key);
}

int? requireJsonNullableIntArg(Map<String, Object?> json, String key) {
  if (!json.containsKey(key)) {
    throw ArgumentError.value(json, key, 'missing key');
  }
  final value = json[key];
  if (value == null) return null;
  if (value is int) return value;
  if (value is num && value == value.roundToDouble()) {
    return value.toInt();
  }
  throw ArgumentError.value(value, key, 'must be an integer or null');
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
