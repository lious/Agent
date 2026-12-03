/// Speech / dialogue activity interval used as a ducking sidechain
/// window. Web-safe: no dart:io.
library;

import 'ducking_units.dart';

/// Inclusive-start, exclusive-feeling half-open activity window on the
/// music bed, in seconds. [endSec] must be strictly greater than
/// [startSec], and the interval must lie inside `[0, musicDurationSec]`.
final class DuckingSpeechRegion {
  DuckingSpeechRegion({required this.startSec, required this.endSec}) {
    _validateSelf();
  }

  static const jsonKeys = <String>['startSec', 'endSec'];

  final double startSec;
  final double endSec;

  double get durationSec => endSec - startSec;

  void _validateSelf() {
    requireFinite(startSec, 'startSec');
    requireFinite(endSec, 'endSec');
    if (startSec < 0) {
      throw ArgumentError.value(startSec, 'startSec', 'must be >= 0');
    }
    if (endSec <= startSec) {
      throw ArgumentError.value(
        endSec,
        'endSec',
        'must be greater than startSec',
      );
    }
  }

  /// Confirm this region lies inside `[0, musicDurationSec]`.
  void validateAgainstDuration(double musicDurationSec) {
    requireFinite(musicDurationSec, 'musicDurationSec');
    if (musicDurationSec <= 0 ||
        musicDurationSec > duckingMusicDurationSecMax) {
      throw ArgumentError.value(
        musicDurationSec,
        'musicDurationSec',
        'must be in (0, $duckingMusicDurationSecMax]',
      );
    }
    if (startSec > musicDurationSec) {
      throw ArgumentError.value(
        startSec,
        'startSec',
        'must be <= musicDurationSec',
      );
    }
    if (endSec > musicDurationSec + duckingTimeEpsilonSec) {
      throw ArgumentError.value(
        endSec,
        'endSec',
        'must be <= musicDurationSec',
      );
    }
  }

  Map<String, Object?> toJson() => {'startSec': startSec, 'endSec': endSec};

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static DuckingSpeechRegion fromJson(Map<String, Object?> json) {
    return DuckingSpeechRegion(
      startSec: requireJsonFiniteArg(json, 'startSec'),
      endSec: requireJsonFiniteArg(json, 'endSec'),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is DuckingSpeechRegion &&
        other.startSec == startSec &&
        other.endSec == endSec;
  }

  @override
  int get hashCode => Object.hash(startSec, endSec);
}
