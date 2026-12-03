/// Core silence / jump-cut data models. Web-safe: no dart:io.
library;

import 'jump_cut_json.dart';

/// One RMS / peak envelope sample used by
/// [SilenceJumpCutPlanner.planFromLevelEnvelope].
final class AudioLevelSample {
  AudioLevelSample({
    required double timeMs,
    required double rmsDb,
    required double peakDb,
  }) : timeMs = _validateTime(timeMs),
       rmsDb = _validateLevel(rmsDb, 'rmsDb'),
       peakDb = _validateLevel(peakDb, 'peakDb');

  static const jsonKeys = <String>['timeMs', 'rmsDb', 'peakDb'];

  /// Sample time from the clip origin, in milliseconds.
  final double timeMs;

  /// Short-window RMS level, in dBFS.
  final double rmsDb;

  /// Short-window true-peak (or sample-peak) level, in dBFS.
  final double peakDb;

  static const levelDbMin = -200.0;
  static const levelDbMax = 20.0;

  static double _validateTime(double timeMs) {
    requireNonNegative(timeMs, 'timeMs');
    return canonicalDouble(timeMs, 'timeMs');
  }

  static double _validateLevel(double value, String name) {
    requireInRange(value, name, levelDbMin, levelDbMax);
    return canonicalDouble(value, name);
  }

  Map<String, Object?> toJson() => {
    'timeMs': timeMs,
    'rmsDb': rmsDb,
    'peakDb': peakDb,
  };

  String toCanonicalJson() => encodeCanonicalJson(toJson());

  factory AudioLevelSample.fromJson(Map<String, Object?> json) =>
      AudioLevelSample(
        timeMs: requireJsonFinite(json, 'timeMs'),
        rmsDb: requireJsonFinite(json, 'rmsDb'),
        peakDb: requireJsonFinite(json, 'peakDb'),
      );

  @override
  bool operator ==(Object other) =>
      other is AudioLevelSample &&
      other.timeMs == timeMs &&
      other.rmsDb == rmsDb &&
      other.peakDb == peakDb;

  @override
  int get hashCode => Object.hash(timeMs, rmsDb, peakDb);

  @override
  String toString() =>
      'AudioLevelSample(timeMs: $timeMs, rmsDb: $rmsDb, peakDb: $peakDb)';
}

/// A half-open-feeling closed interval `[startMs, endMs]` on a
/// millisecond timeline (`endMs` is exclusive in spirit for adjoining
/// ranges, but stored as an inclusive end timestamp so duration is
/// `endMs - startMs`).
final class TimeRangeMs {
  TimeRangeMs({required double startMs, required double endMs})
    : startMs = _validateStart(startMs),
      endMs = _validateEnd(startMs, endMs);

  /// Convenience constructor taking the range in seconds.
  factory TimeRangeMs.seconds({
    required double startSec,
    required double endSec,
  }) {
    requireFinite(startSec, 'startSec');
    requireFinite(endSec, 'endSec');
    return TimeRangeMs(startMs: startSec * 1000.0, endMs: endSec * 1000.0);
  }

  static const jsonKeys = <String>['startMs', 'endMs', 'durationMs'];

  final double startMs;
  final double endMs;

  double get durationMs => canonicalDouble(endMs - startMs, 'durationMs');

  static double _validateStart(double startMs) {
    requireNonNegative(startMs, 'startMs');
    return canonicalDouble(startMs, 'startMs');
  }

  static double _validateEnd(double startMs, double endMs) {
    requireFinite(endMs, 'endMs');
    final start = canonicalDouble(startMs, 'startMs');
    final end = canonicalDouble(endMs, 'endMs');
    if (end <= start) {
      throw ArgumentError.value(endMs, 'endMs', 'must be > startMs ($startMs)');
    }
    return end;
  }

  TimeRangeMs clamp(double minMs, double maxMs) {
    requireFinite(minMs, 'minMs');
    requireFinite(maxMs, 'maxMs');
    final start = startMs < minMs ? minMs : startMs;
    final end = endMs > maxMs ? maxMs : endMs;
    return TimeRangeMs(startMs: start, endMs: end);
  }

  bool contains(double timeMs) {
    requireFinite(timeMs, 'timeMs');
    return timeMs >= startMs && timeMs <= endMs;
  }

  bool overlaps(TimeRangeMs other) =>
      startMs < other.endMs && endMs > other.startMs;

  Map<String, Object?> toJson() => {
    'startMs': startMs,
    'endMs': endMs,
    'durationMs': durationMs,
  };

  String toCanonicalJson() => encodeCanonicalJson(toJson());

  factory TimeRangeMs.fromJson(Map<String, Object?> json) {
    final range = TimeRangeMs(
      startMs: requireJsonFinite(json, 'startMs'),
      endMs: requireJsonFinite(json, 'endMs'),
    );
    if (json.containsKey('durationMs')) {
      final duration = requireJsonFinite(json, 'durationMs');
      if ((duration - range.durationMs).abs() > 1e-9) {
        throw ArgumentError.value(
          duration,
          'durationMs',
          'does not match endMs - startMs (${range.durationMs})',
        );
      }
    }
    return range;
  }

  @override
  bool operator ==(Object other) =>
      other is TimeRangeMs && other.startMs == startMs && other.endMs == endMs;

  @override
  int get hashCode => Object.hash(startMs, endMs);

  @override
  String toString() =>
      'TimeRangeMs(startMs: $startMs, endMs: $endMs, durationMs: $durationMs)';
}

/// A forced-remove interval for a filler / hesitation word such as
/// “嗯” or “uh”. These cuts are applied after breath padding so the
/// filler itself is not padded back in.
final class FillerWordRegion {
  FillerWordRegion({
    required double startMs,
    required double endMs,
    String word = '',
  }) : range = TimeRangeMs(startMs: startMs, endMs: endMs),
       word = _validateWord(word);

  factory FillerWordRegion.seconds({
    required double startSec,
    required double endSec,
    String word = '',
  }) {
    requireFinite(startSec, 'startSec');
    requireFinite(endSec, 'endSec');
    return FillerWordRegion(
      startMs: startSec * 1000.0,
      endMs: endSec * 1000.0,
      word: word,
    );
  }

  static const jsonKeys = <String>['startMs', 'endMs', 'durationMs', 'word'];

  final TimeRangeMs range;
  final String word;

  double get startMs => range.startMs;
  double get endMs => range.endMs;
  double get durationMs => range.durationMs;

  static String _validateWord(String word) {
    for (final unit in word.codeUnits) {
      if (unit < 0x20) {
        throw ArgumentError.value(
          word,
          'word',
          'must not contain control characters',
        );
      }
    }
    return word;
  }

  Map<String, Object?> toJson() => {
    'startMs': startMs,
    'endMs': endMs,
    'durationMs': durationMs,
    'word': word,
  };

  String toCanonicalJson() => encodeCanonicalJson(toJson());

  factory FillerWordRegion.fromJson(Map<String, Object?> json) =>
      FillerWordRegion(
        startMs: requireJsonFinite(json, 'startMs'),
        endMs: requireJsonFinite(json, 'endMs'),
        word: json.containsKey('word') ? requireJsonString(json, 'word') : '',
      );

  @override
  bool operator ==(Object other) =>
      other is FillerWordRegion && other.range == range && other.word == word;

  @override
  int get hashCode => Object.hash(range, word);

  @override
  String toString() =>
      'FillerWordRegion(startMs: $startMs, endMs: $endMs, word: $word)';
}

/// Why a source interval was dropped from the compact timeline.
enum RemovalReason {
  /// Dropped because it was detected (or supplied) silence.
  silence,

  /// Dropped because it intersected a filler-word region.
  filler;

  String get wireName => name;

  static RemovalReason fromWire(String raw) {
    for (final value in RemovalReason.values) {
      if (value.wireName == raw) return value;
    }
    throw ArgumentError.value(raw, 'reason', 'unknown removal reason');
  }

  static RemovalReason fromJson(Object? json) {
    if (json is! String) {
      throw ArgumentError.value(json, 'reason', 'must be a string');
    }
    return fromWire(json);
  }
}

/// A source interval that was not retained, tagged with a removal
/// reason.
final class RemovedRange {
  RemovedRange({
    required double startMs,
    required double endMs,
    required this.reason,
  }) : range = TimeRangeMs(startMs: startMs, endMs: endMs);

  static const jsonKeys = <String>['startMs', 'endMs', 'durationMs', 'reason'];

  final TimeRangeMs range;
  final RemovalReason reason;

  double get startMs => range.startMs;
  double get endMs => range.endMs;
  double get durationMs => range.durationMs;

  Map<String, Object?> toJson() => {
    'startMs': startMs,
    'endMs': endMs,
    'durationMs': durationMs,
    'reason': reason.wireName,
  };

  String toCanonicalJson() => encodeCanonicalJson(toJson());

  factory RemovedRange.fromJson(Map<String, Object?> json) => RemovedRange(
    startMs: requireJsonFinite(json, 'startMs'),
    endMs: requireJsonFinite(json, 'endMs'),
    reason: RemovalReason.fromJson(json['reason']),
  );

  @override
  bool operator ==(Object other) =>
      other is RemovedRange && other.range == range && other.reason == reason;

  @override
  int get hashCode => Object.hash(range, reason);

  @override
  String toString() =>
      'RemovedRange(startMs: $startMs, endMs: $endMs, reason: ${reason.wireName})';
}

/// One kept clip on both the source and compact output timelines,
/// including the anti-click fade durations actually applied.
final class RetainedClipSegment {
  RetainedClipSegment({
    required this.index,
    required double sourceStartMs,
    required double sourceEndMs,
    required double outputStartMs,
    required double outputEndMs,
    required double fadeInMs,
    required double fadeOutMs,
  }) : sourceStartMs = _validateEdge(sourceStartMs, 'sourceStartMs'),
       sourceEndMs = _validateEnd(sourceStartMs, sourceEndMs, 'sourceEndMs'),
       outputStartMs = _validateEdge(outputStartMs, 'outputStartMs'),
       outputEndMs = _validateEnd(outputStartMs, outputEndMs, 'outputEndMs'),
       fadeInMs = _validateFade(fadeInMs, 'fadeInMs'),
       fadeOutMs = _validateFade(fadeOutMs, 'fadeOutMs') {
    requireNonNegativeInt(index, 'index');
    final duration = durationMs;
    if (fadeInMs + fadeOutMs - duration > 1e-9) {
      throw ArgumentError(
        'fadeInMs ($fadeInMs) + fadeOutMs ($fadeOutMs) must be <= durationMs ($duration)',
      );
    }
    final outputDuration = canonicalDouble(
      this.outputEndMs - this.outputStartMs,
      'outputDurationMs',
    );
    if ((outputDuration - duration).abs() > 1e-9) {
      throw ArgumentError(
        'output duration ($outputDuration) must equal source duration ($duration)',
      );
    }
  }

  static const jsonKeys = <String>[
    'index',
    'sourceStartMs',
    'sourceEndMs',
    'outputStartMs',
    'outputEndMs',
    'durationMs',
    'fadeInMs',
    'fadeOutMs',
  ];

  final int index;
  final double sourceStartMs;
  final double sourceEndMs;
  final double outputStartMs;
  final double outputEndMs;
  final double fadeInMs;
  final double fadeOutMs;

  double get durationMs =>
      canonicalDouble(sourceEndMs - sourceStartMs, 'durationMs');

  static double _validateEdge(double value, String name) {
    requireNonNegative(value, name);
    return canonicalDouble(value, name);
  }

  static double _validateEnd(double start, double end, String name) {
    requireFinite(end, name);
    final s = canonicalDouble(start, 'start');
    final e = canonicalDouble(end, name);
    if (e <= s) {
      throw ArgumentError.value(end, name, 'must be > start ($start)');
    }
    return e;
  }

  static double _validateFade(double value, String name) {
    requireNonNegative(value, name);
    return canonicalDouble(value, name);
  }

  Map<String, Object?> toJson() => {
    'index': index,
    'sourceStartMs': sourceStartMs,
    'sourceEndMs': sourceEndMs,
    'outputStartMs': outputStartMs,
    'outputEndMs': outputEndMs,
    'durationMs': durationMs,
    'fadeInMs': fadeInMs,
    'fadeOutMs': fadeOutMs,
  };

  String toCanonicalJson() => encodeCanonicalJson(toJson());

  factory RetainedClipSegment.fromJson(Map<String, Object?> json) {
    final segment = RetainedClipSegment(
      index: requireJsonInt(json, 'index'),
      sourceStartMs: requireJsonFinite(json, 'sourceStartMs'),
      sourceEndMs: requireJsonFinite(json, 'sourceEndMs'),
      outputStartMs: requireJsonFinite(json, 'outputStartMs'),
      outputEndMs: requireJsonFinite(json, 'outputEndMs'),
      fadeInMs: requireJsonFinite(json, 'fadeInMs'),
      fadeOutMs: requireJsonFinite(json, 'fadeOutMs'),
    );
    if (json.containsKey('durationMs')) {
      final duration = requireJsonFinite(json, 'durationMs');
      if ((duration - segment.durationMs).abs() > 1e-9) {
        throw ArgumentError.value(
          duration,
          'durationMs',
          'does not match sourceEndMs - sourceStartMs (${segment.durationMs})',
        );
      }
    }
    return segment;
  }

  @override
  bool operator ==(Object other) =>
      other is RetainedClipSegment &&
      other.index == index &&
      other.sourceStartMs == sourceStartMs &&
      other.sourceEndMs == sourceEndMs &&
      other.outputStartMs == outputStartMs &&
      other.outputEndMs == outputEndMs &&
      other.fadeInMs == fadeInMs &&
      other.fadeOutMs == fadeOutMs;

  @override
  int get hashCode => Object.hash(
    index,
    sourceStartMs,
    sourceEndMs,
    outputStartMs,
    outputEndMs,
    fadeInMs,
    fadeOutMs,
  );

  @override
  String toString() =>
      'RetainedClipSegment(index: $index, source: $sourceStartMs..$sourceEndMs, '
      'output: $outputStartMs..$outputEndMs, fadeIn: $fadeInMs, fadeOut: $fadeOutMs)';
}
