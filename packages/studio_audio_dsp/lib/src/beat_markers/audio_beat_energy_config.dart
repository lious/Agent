/// Validated detector configuration. Web-safe: no dart:io.
library;

import 'dart:convert';

import 'beat_markers_units.dart';
import 'beat_time_signature.dart';

/// Analysis parameters for [AudioBeatEnergyDetector].
///
/// [sensitivity] is a unit interval: `0.0` is strict (fewer markers),
/// `1.0` is generous (more markers). [windowSize] is the analysis
/// frame length in samples and does not have to be a power of two
/// (the spectral-flux FFT is zero-padded). [hopSize] must sit in
/// `1..=windowSize`. [minBpm] / [maxBpm] bound the BPM search and
/// the octave-fold of the estimated tempo.
final class AudioBeatEnergyConfig {
  AudioBeatEnergyConfig({
    this.windowSize = beatMarkerDefaultWindowSize,
    this.hopSize = beatMarkerDefaultHopSize,
    this.sensitivity = beatMarkerDefaultSensitivity,
    this.minBeatIntervalMs = beatMarkerDefaultMinBeatIntervalMs,
    this.timeSignature = BeatTimeSignature.fourFour,
    this.minBpm = beatMarkerDefaultMinBpm,
    this.maxBpm = beatMarkerDefaultMaxBpm,
  }) {
    _validate();
  }

  static const jsonKeys = <String>[
    'windowSize',
    'hopSize',
    'sensitivity',
    'minBeatIntervalMs',
    'timeSignature',
    'minBpm',
    'maxBpm',
  ];

  final int windowSize;
  final int hopSize;
  final double sensitivity;
  final double minBeatIntervalMs;
  final BeatTimeSignature timeSignature;
  final double minBpm;
  final double maxBpm;

  void _validate() {
    if (windowSize < beatMarkerWindowSizeMin ||
        windowSize > beatMarkerWindowSizeMax) {
      throw ArgumentError.value(
        windowSize,
        'windowSize',
        'must be in $beatMarkerWindowSizeMin..$beatMarkerWindowSizeMax',
      );
    }
    if (hopSize < 1 || hopSize > windowSize) {
      throw ArgumentError.value(
        hopSize,
        'hopSize',
        'must be in 1..=windowSize',
      );
    }
    requireInRange(
      sensitivity,
      'sensitivity',
      beatMarkerSensitivityMin,
      beatMarkerSensitivityMax,
    );
    requireInRange(
      minBeatIntervalMs,
      'minBeatIntervalMs',
      beatMarkerMinBeatIntervalMsMin,
      beatMarkerMinBeatIntervalMsMax,
    );
    requireInRange(minBpm, 'minBpm', beatMarkerBpmAbsMin, beatMarkerBpmAbsMax);
    requireInRange(maxBpm, 'maxBpm', beatMarkerBpmAbsMin, beatMarkerBpmAbsMax);
    if (minBpm > maxBpm) {
      throw ArgumentError.value(
        minBpm,
        'minBpm',
        'must be <= maxBpm ($maxBpm)',
      );
    }
  }

  Map<String, Object?> toJson() => {
    'windowSize': windowSize,
    'hopSize': hopSize,
    'sensitivity': sensitivity,
    'minBeatIntervalMs': minBeatIntervalMs,
    'timeSignature': timeSignature.id,
    'minBpm': minBpm,
    'maxBpm': maxBpm,
  };

  String toCanonicalJsonString() => encodeCanonicalBeatJson(toJson());

  static AudioBeatEnergyConfig fromJson(Map<String, Object?> json) {
    return AudioBeatEnergyConfig(
      windowSize: requireJsonPositiveIntArg(json, 'windowSize'),
      hopSize: requireJsonPositiveIntArg(json, 'hopSize'),
      sensitivity: requireJsonFiniteArg(json, 'sensitivity'),
      minBeatIntervalMs: requireJsonFiniteArg(json, 'minBeatIntervalMs'),
      timeSignature: BeatTimeSignature.fromId(
        requireJsonStringArg(json, 'timeSignature'),
      ),
      minBpm: requireJsonFiniteArg(json, 'minBpm'),
      maxBpm: requireJsonFiniteArg(json, 'maxBpm'),
    );
  }

  static AudioBeatEnergyConfig fromCanonicalJsonString(String encoded) {
    return AudioBeatEnergyConfig.fromJson(
      asStringKeyedMap(jsonDecode(encoded), 'config'),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is AudioBeatEnergyConfig &&
        other.windowSize == windowSize &&
        other.hopSize == hopSize &&
        other.sensitivity == sensitivity &&
        other.minBeatIntervalMs == minBeatIntervalMs &&
        other.timeSignature == timeSignature &&
        other.minBpm == minBpm &&
        other.maxBpm == maxBpm;
  }

  @override
  int get hashCode => Object.hash(
    windowSize,
    hopSize,
    sensitivity,
    minBeatIntervalMs,
    timeSignature,
    minBpm,
    maxBpm,
  );
}
