/// Phase durations, playback phases, and stagger granularity.
/// Web-safe pure Dart: no dart IO imports.
library;

import 'title_exceptions.dart';
import 'title_json.dart';

/// Enter / hold / exit playback phase of a title or of a single unit.
enum TitlePlaybackPhase {
  /// Current time is before the enter window (including a negative
  /// timestamp).
  beforeEnter,

  /// Current time is inside the enter animation window.
  entering,

  /// Current time is inside the hold / rest window.
  holding,

  /// Current time is inside the exit animation window.
  exiting,

  /// Current time is at or past the end of the exit window.
  afterExit,
}

/// Stagger granularity used when offsetting unit enter / exit times.
enum TitleStaggerUnit {
  /// One unit per Unicode rune (emoji and other non-BMP code points
  /// stay intact; surrogate pairs are never split).
  glyph,

  /// One unit per whitespace-delimited word block, with additional
  /// splits at Latin / CJK / emoji script boundaries.
  word,
}

/// Integer-microsecond enter / hold / exit durations for a title.
///
/// Every component must be `>= 0`, and the total
/// `enter + hold + exit` must be strictly greater than zero. Using
/// integer microseconds avoids floating-point drift in phase math.
final class TitlePhaseDurations {
  /// Creates a duration triple, rejecting negatives and a zero total.
  factory TitlePhaseDurations({
    required int enterDurationUs,
    required int holdDurationUs,
    required int exitDurationUs,
  }) {
    if (enterDurationUs < 0) {
      throw const KineticTitleException(
        KineticTitleErrorCode.invalidDuration,
        'enterDurationUs must be >= 0',
      );
    }
    if (holdDurationUs < 0) {
      throw const KineticTitleException(
        KineticTitleErrorCode.invalidDuration,
        'holdDurationUs must be >= 0',
      );
    }
    if (exitDurationUs < 0) {
      throw const KineticTitleException(
        KineticTitleErrorCode.invalidDuration,
        'exitDurationUs must be >= 0',
      );
    }
    final total = enterDurationUs + holdDurationUs + exitDurationUs;
    if (total <= 0) {
      throw const KineticTitleException(
        KineticTitleErrorCode.invalidDuration,
        'totalDurationUs must be > 0',
      );
    }
    return TitlePhaseDurations._(
      enterDurationUs: enterDurationUs,
      holdDurationUs: holdDurationUs,
      exitDurationUs: exitDurationUs,
    );
  }

  const TitlePhaseDurations._({
    required this.enterDurationUs,
    required this.holdDurationUs,
    required this.exitDurationUs,
  });

  /// Enter (in) duration in microseconds. Always `>= 0`.
  final int enterDurationUs;

  /// Hold (rest) duration in microseconds. Always `>= 0`.
  final int holdDurationUs;

  /// Exit (out) duration in microseconds. Always `>= 0`.
  final int exitDurationUs;

  /// `enter + hold + exit`, always `> 0`.
  int get totalDurationUs => enterDurationUs + holdDurationUs + exitDurationUs;

  /// Timestamp (inclusive start) of the hold window.
  int get holdStartUs => enterDurationUs;

  /// Timestamp (inclusive start) of the exit window.
  int get exitStartUs => enterDurationUs + holdDurationUs;

  /// Global playback phase for a title-level clock [timeUs].
  TitlePlaybackPhase phaseAt(int timeUs) {
    if (timeUs < 0) {
      return TitlePlaybackPhase.beforeEnter;
    }
    if (enterDurationUs > 0 && timeUs < enterDurationUs) {
      return TitlePlaybackPhase.entering;
    }
    if (holdDurationUs > 0 && timeUs < exitStartUs) {
      return TitlePlaybackPhase.holding;
    }
    if (exitDurationUs > 0 && timeUs < totalDurationUs) {
      return TitlePlaybackPhase.exiting;
    }
    if (timeUs >= totalDurationUs) {
      return TitlePlaybackPhase.afterExit;
    }
    // Zero-length prefix phases collapse onto the first remaining
    // window; a non-negative time inside a zero-enter / zero-hold
    // title lands here only when every remaining window was skipped
    // because we already handled totals above. Treat as holding when
    // time is exactly at 0 and enter is 0 (covered by hold branch),
    // otherwise afterExit.
    return TitlePlaybackPhase.afterExit;
  }

  /// Global 0–1 progress over [totalDurationUs]. Values before 0 map
  /// to `0`; values at or past the end map to `1`.
  double globalProgress(int timeUs) {
    if (timeUs <= 0) {
      return 0.0;
    }
    final total = totalDurationUs;
    if (timeUs >= total) {
      return 1.0;
    }
    return canonicalDouble(timeUs / total, 'globalProgress');
  }

  /// Returns a copy with the provided fields replaced (then re-validated).
  TitlePhaseDurations copyWith({
    int? enterDurationUs,
    int? holdDurationUs,
    int? exitDurationUs,
  }) {
    return TitlePhaseDurations(
      enterDurationUs: enterDurationUs ?? this.enterDurationUs,
      holdDurationUs: holdDurationUs ?? this.holdDurationUs,
      exitDurationUs: exitDurationUs ?? this.exitDurationUs,
    );
  }

  /// Canonical JSON object.
  Map<String, dynamic> toJson() => {
    'enterDurationUs': enterDurationUs,
    'exitDurationUs': exitDurationUs,
    'holdDurationUs': holdDurationUs,
    'totalDurationUs': totalDurationUs,
    'version': 1,
  };

  /// Canonical pretty-printed JSON encoding of [toJson].
  String toCanonicalJson() => canonicalJson(toJson());

  /// Parses a duration object. Rejects negatives and a zero total.
  factory TitlePhaseDurations.fromJson(Object? json) {
    final map = requireObject(json, 'durations');
    final version = requireInt(requireField(map, 'version'), 'version');
    if (version != 1) {
      throw KineticTitleException(
        KineticTitleErrorCode.invalidField,
        'Unsupported durations version: $version',
      );
    }
    return TitlePhaseDurations(
      enterDurationUs: requireInt(
        requireField(map, 'enterDurationUs'),
        'enterDurationUs',
      ),
      holdDurationUs: requireInt(
        requireField(map, 'holdDurationUs'),
        'holdDurationUs',
      ),
      exitDurationUs: requireInt(
        requireField(map, 'exitDurationUs'),
        'exitDurationUs',
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is TitlePhaseDurations &&
      other.enterDurationUs == enterDurationUs &&
      other.holdDurationUs == holdDurationUs &&
      other.exitDurationUs == exitDurationUs;

  @override
  int get hashCode =>
      Object.hash(enterDurationUs, holdDurationUs, exitDurationUs);

  @override
  String toString() =>
      'TitlePhaseDurations(enter: $enterDurationUs, '
      'hold: $holdDurationUs, exit: $exitDurationUs)';
}

/// Parses a [TitlePlaybackPhase] from its stable wire name.
TitlePlaybackPhase titlePlaybackPhaseFromId(String id) {
  for (final value in TitlePlaybackPhase.values) {
    if (value.name == id) {
      return value;
    }
  }
  throw KineticTitleException(
    KineticTitleErrorCode.invalidField,
    'Unknown title playback phase: $id',
  );
}

/// Parses a [TitleStaggerUnit] from its stable wire name (`glyph` / `word`).
TitleStaggerUnit titleStaggerUnitFromId(String id) {
  for (final value in TitleStaggerUnit.values) {
    if (value.name == id) {
      return value;
    }
  }
  throw KineticTitleException(
    KineticTitleErrorCode.invalidField,
    'Unknown stagger unit: $id',
  );
}
