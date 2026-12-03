/// Freeze-frame and reverse-segment contracts for retiming.
/// Web-safe: no dart:io.
library;

import 'retime_json.dart';

/// Hold the source frame at [sourceTimeUs] for [holdDurationUs] of
/// output time.
final class FreezeFrameSegment {
  FreezeFrameSegment({
    required int sourceTimeUs,
    required int holdDurationUs,
    this.muteAudio = true,
  }) : sourceTimeUs = _validateTime(sourceTimeUs, 'sourceTimeUs'),
       holdDurationUs = _validateHold(holdDurationUs);

  factory FreezeFrameSegment.seconds({
    required double sourceTimeSec,
    required double holdDurationSec,
    bool muteAudio = true,
  }) {
    requireFinite(sourceTimeSec, 'sourceTimeSec');
    requireFinite(holdDurationSec, 'holdDurationSec');
    if (sourceTimeSec < 0) {
      throw ArgumentError.value(sourceTimeSec, 'sourceTimeSec', 'must be >= 0');
    }
    if (holdDurationSec <= 0) {
      throw ArgumentError.value(
        holdDurationSec,
        'holdDurationSec',
        'must be > 0',
      );
    }
    return FreezeFrameSegment(
      sourceTimeUs: secToUs(sourceTimeSec),
      holdDurationUs: secToUs(holdDurationSec),
      muteAudio: muteAudio,
    );
  }

  static const jsonKeys = <String>[
    'sourceTimeUs',
    'holdDurationUs',
    'muteAudio',
  ];

  /// Source frame to freeze, in microseconds from the clip origin.
  final int sourceTimeUs;

  /// How long the frame is held on the output timeline, in microseconds.
  final int holdDurationUs;

  /// When true (the default), audio is replaced with silence for the hold.
  final bool muteAudio;

  double get sourceTimeSec => usToSec(sourceTimeUs);
  double get holdDurationSec => usToSec(holdDurationUs);

  static int _validateTime(int value, String name) {
    requireNonNegativeInt(value, name);
    return value;
  }

  static int _validateHold(int value) {
    requirePositiveInt(value, 'holdDurationUs');
    return value;
  }

  Map<String, Object?> toJson() => {
    'sourceTimeUs': sourceTimeUs,
    'holdDurationUs': holdDurationUs,
    'muteAudio': muteAudio,
  };

  String toCanonicalJson() => encodeCanonicalJson(toJson());

  factory FreezeFrameSegment.fromJson(Map<String, Object?> json) =>
      FreezeFrameSegment(
        sourceTimeUs: requireJsonInt(json, 'sourceTimeUs'),
        holdDurationUs: requireJsonInt(json, 'holdDurationUs'),
        muteAudio: requireJsonBool(json, 'muteAudio'),
      );

  @override
  bool operator ==(Object other) =>
      other is FreezeFrameSegment &&
      other.sourceTimeUs == sourceTimeUs &&
      other.holdDurationUs == holdDurationUs &&
      other.muteAudio == muteAudio;

  @override
  int get hashCode => Object.hash(sourceTimeUs, holdDurationUs, muteAudio);
}

/// Play the source range `[sourceStartUs, sourceEndUs)` in reverse.
final class ReverseSegment {
  ReverseSegment({
    required int sourceStartUs,
    required int sourceEndUs,
    this.reverseAudio = true,
  }) : sourceStartUs = _validateTime(sourceStartUs, 'sourceStartUs'),
       sourceEndUs = _validateTime(sourceEndUs, 'sourceEndUs') {
    if (this.sourceEndUs <= this.sourceStartUs) {
      throw ArgumentError.value(
        sourceEndUs,
        'sourceEndUs',
        'must be > sourceStartUs ($sourceStartUs)',
      );
    }
  }

  factory ReverseSegment.seconds({
    required double sourceStartSec,
    required double sourceEndSec,
    bool reverseAudio = true,
  }) {
    requireFinite(sourceStartSec, 'sourceStartSec');
    requireFinite(sourceEndSec, 'sourceEndSec');
    if (sourceStartSec < 0) {
      throw ArgumentError.value(
        sourceStartSec,
        'sourceStartSec',
        'must be >= 0',
      );
    }
    if (sourceEndSec <= sourceStartSec) {
      throw ArgumentError.value(
        sourceEndSec,
        'sourceEndSec',
        'must be > sourceStartSec',
      );
    }
    return ReverseSegment(
      sourceStartUs: secToUs(sourceStartSec),
      sourceEndUs: secToUs(sourceEndSec),
      reverseAudio: reverseAudio,
    );
  }

  static const jsonKeys = <String>[
    'sourceStartUs',
    'sourceEndUs',
    'reverseAudio',
  ];

  /// Inclusive start of the reversed source range, in microseconds.
  final int sourceStartUs;

  /// Exclusive end of the reversed source range, in microseconds.
  final int sourceEndUs;

  /// When true (the default), the matching audio range is also reversed.
  final bool reverseAudio;

  double get sourceStartSec => usToSec(sourceStartUs);
  double get sourceEndSec => usToSec(sourceEndUs);
  int get sourceDurationUs => sourceEndUs - sourceStartUs;

  static int _validateTime(int value, String name) {
    requireNonNegativeInt(value, name);
    return value;
  }

  Map<String, Object?> toJson() => {
    'sourceStartUs': sourceStartUs,
    'sourceEndUs': sourceEndUs,
    'reverseAudio': reverseAudio,
  };

  String toCanonicalJson() => encodeCanonicalJson(toJson());

  factory ReverseSegment.fromJson(Map<String, Object?> json) => ReverseSegment(
    sourceStartUs: requireJsonInt(json, 'sourceStartUs'),
    sourceEndUs: requireJsonInt(json, 'sourceEndUs'),
    reverseAudio: requireJsonBool(json, 'reverseAudio'),
  );

  @override
  bool operator ==(Object other) =>
      other is ReverseSegment &&
      other.sourceStartUs == sourceStartUs &&
      other.sourceEndUs == sourceEndUs &&
      other.reverseAudio == reverseAudio;

  @override
  int get hashCode => Object.hash(sourceStartUs, sourceEndUs, reverseAudio);
}

/// Playback direction of one compiled output segment.
enum RetimePlayDirection {
  forward,
  reverse,
  freeze;

  String get wireName => name;

  static RetimePlayDirection fromWire(String raw) {
    for (final value in RetimePlayDirection.values) {
      if (value.wireName == raw) return value;
    }
    throw ArgumentError.value(raw, 'direction', 'unknown RetimePlayDirection');
  }
}

/// One contiguous piece of the compiled output timeline.
final class RetimePlanSegment {
  RetimePlanSegment({
    required this.direction,
    required int sourceStartUs,
    required int sourceEndUs,
    required int outputStartUs,
    required int outputEndUs,
    required double speed,
    this.muteAudio = false,
    this.reverseAudio = false,
  }) : sourceStartUs = sourceStartUs,
       sourceEndUs = sourceEndUs,
       outputStartUs = outputStartUs,
       outputEndUs = outputEndUs,
       speed = canonicalDouble(speed, 'speed') {
    requireNonNegativeInt(sourceStartUs, 'sourceStartUs');
    requireNonNegativeInt(sourceEndUs, 'sourceEndUs');
    requireNonNegativeInt(outputStartUs, 'outputStartUs');
    requireNonNegativeInt(outputEndUs, 'outputEndUs');
    if (direction == RetimePlayDirection.freeze) {
      if (sourceEndUs != sourceStartUs) {
        throw ArgumentError.value(
          sourceEndUs,
          'sourceEndUs',
          'must equal sourceStartUs for a freeze segment',
        );
      }
    } else if (sourceEndUs <= sourceStartUs) {
      throw ArgumentError.value(
        sourceEndUs,
        'sourceEndUs',
        'must be > sourceStartUs',
      );
    }
    if (outputEndUs <= outputStartUs) {
      throw ArgumentError.value(
        outputEndUs,
        'outputEndUs',
        'must be > outputStartUs',
      );
    }
  }

  static const jsonKeys = <String>[
    'direction',
    'sourceStartUs',
    'sourceEndUs',
    'outputStartUs',
    'outputEndUs',
    'speed',
    'muteAudio',
    'reverseAudio',
  ];

  final RetimePlayDirection direction;
  final int sourceStartUs;
  final int sourceEndUs;
  final int outputStartUs;
  final int outputEndUs;

  /// Average playback rate over this segment. `0` for a freeze.
  final double speed;
  final bool muteAudio;
  final bool reverseAudio;

  int get outputDurationUs => outputEndUs - outputStartUs;
  int get sourceDurationUs => sourceEndUs - sourceStartUs;

  Map<String, Object?> toJson() => {
    'direction': direction.wireName,
    'sourceStartUs': sourceStartUs,
    'sourceEndUs': sourceEndUs,
    'outputStartUs': outputStartUs,
    'outputEndUs': outputEndUs,
    'speed': speed,
    'muteAudio': muteAudio,
    'reverseAudio': reverseAudio,
  };

  factory RetimePlanSegment.fromJson(Map<String, Object?> json) =>
      RetimePlanSegment(
        direction: RetimePlayDirection.fromWire(
          requireJsonString(json, 'direction'),
        ),
        sourceStartUs: requireJsonInt(json, 'sourceStartUs'),
        sourceEndUs: requireJsonInt(json, 'sourceEndUs'),
        outputStartUs: requireJsonInt(json, 'outputStartUs'),
        outputEndUs: requireJsonInt(json, 'outputEndUs'),
        speed: requireJsonFinite(json, 'speed'),
        muteAudio: requireJsonBool(json, 'muteAudio'),
        reverseAudio: requireJsonBool(json, 'reverseAudio'),
      );

  @override
  bool operator ==(Object other) =>
      other is RetimePlanSegment &&
      other.direction == direction &&
      other.sourceStartUs == sourceStartUs &&
      other.sourceEndUs == sourceEndUs &&
      other.outputStartUs == outputStartUs &&
      other.outputEndUs == outputEndUs &&
      other.speed == speed &&
      other.muteAudio == muteAudio &&
      other.reverseAudio == reverseAudio;

  @override
  int get hashCode => Object.hash(
    direction,
    sourceStartUs,
    sourceEndUs,
    outputStartUs,
    outputEndUs,
    speed,
    muteAudio,
    reverseAudio,
  );
}

/// One monotonic (source time, output time, instantaneous speed) sample.
final class RetimeSample {
  RetimeSample({
    required int sourceTimeUs,
    required int outputTimeUs,
    required double speed,
  }) : sourceTimeUs = sourceTimeUs,
       outputTimeUs = outputTimeUs,
       speed = canonicalDouble(speed, 'speed') {
    requireNonNegativeInt(sourceTimeUs, 'sourceTimeUs');
    requireNonNegativeInt(outputTimeUs, 'outputTimeUs');
  }

  static const jsonKeys = <String>['sourceTimeUs', 'outputTimeUs', 'speed'];

  final int sourceTimeUs;
  final int outputTimeUs;
  final double speed;

  Map<String, Object?> toJson() => {
    'sourceTimeUs': sourceTimeUs,
    'outputTimeUs': outputTimeUs,
    'speed': speed,
  };

  factory RetimeSample.fromJson(Map<String, Object?> json) => RetimeSample(
    sourceTimeUs: requireJsonInt(json, 'sourceTimeUs'),
    outputTimeUs: requireJsonInt(json, 'outputTimeUs'),
    speed: requireJsonFinite(json, 'speed'),
  );

  @override
  bool operator ==(Object other) =>
      other is RetimeSample &&
      other.sourceTimeUs == sourceTimeUs &&
      other.outputTimeUs == outputTimeUs &&
      other.speed == speed;

  @override
  int get hashCode => Object.hash(sourceTimeUs, outputTimeUs, speed);
}
