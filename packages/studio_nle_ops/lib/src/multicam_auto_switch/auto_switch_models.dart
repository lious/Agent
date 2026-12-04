/// Input DTOs, cut / shot / audio models, error codes, and the
/// deterministic FFmpeg compose command for the Phase 23.02
/// speaker-energy multicam auto-switch planner. Web-safe: no dart:io.
///
/// Public type names are chosen so they do not collide with the
/// Increment 19.01 / ADR 0427 types `MulticamSwitchPoint`,
/// `MulticamAngleSwitcher`, and `MulticamSwitchSession`.
library;

import 'auto_switch_json.dart';

/// Deterministic error codes returned by
/// [SpeakerEnergyAutoSwitchPlanner.plan]. Callers must branch on these
/// codes, not message text.
abstract final class MulticamAutoSwitchCodes {
  /// Angle list is empty, an `angleId` is empty or duplicated, more
  /// than one master is flagged, a required master is missing, or the
  /// requested opening angle is not in the list.
  static const invalidAngles = 'MULTICAM_AUTO_SWITCH_INVALID_ANGLES';

  /// An energy envelope is empty, non-monotonic, out of range, or
  /// contains a non-finite sample.
  static const invalidEnvelope = 'MULTICAM_AUTO_SWITCH_INVALID_ENVELOPE';

  /// [sourceDurationMs] is not a positive safe integer.
  static const invalidDuration = 'MULTICAM_AUTO_SWITCH_INVALID_DURATION';
}

/// Reasons recorded on committed cuts or suppressed candidates.
abstract final class MulticamAutoSwitchReasons {
  /// The leading angle cleared hysteresis and the minimum-shot hold.
  static const energyLead = 'energy_lead';

  /// Leading energy is at or below the hold floor.
  static const lowConfidence = 'low_confidence';

  /// A competing angle is ahead, but not by enough to clear hysteresis.
  static const energyTooClose = 'energy_too_close';

  /// A competing angle would win, but the current shot is still
  /// shorter than [SpeakerEnergyAutoSwitchConfig.minShotDurationMs].
  static const minShotHold = 'min_shot_hold';
}

/// One short-time energy / RMS sample on an angle's envelope.
///
/// [timestampMs] is in the angle's source time. The planner adds that
/// angle's `syncOffsetMs` to place the sample on the public timeline
/// (`publicMs = timestampMs + syncOffsetMs`).
final class EnergyEnvelopeSample {
  EnergyEnvelopeSample({
    required int timestampMs,
    required double energy,
  }) : timestampMs = _safeInt(timestampMs, 'timestampMs'),
       energy = _unitEnergy(energy, 'energy');

  static const jsonKeys = <String>['energy', 'timestampMs'];

  /// Source-time timestamp in milliseconds. May be negative when an
  /// angle starts before the public timeline origin (a negative
  /// `syncOffsetMs` is the usual pairing).
  final int timestampMs;

  /// Normalised short-time energy / RMS in `0.0 .. 1.0`. Finite;
  /// `-0.0` is folded to `0.0`.
  final double energy;

  Map<String, Object?> toJson() => {
    'energy': energy,
    'timestampMs': timestampMs,
  };

  String toCanonicalJson() => encodeCanonicalJson(toJson());

  /// Accepts `energy` or, if absent, the alias `rms`.
  factory EnergyEnvelopeSample.fromJson(Map<String, Object?> json) {
    final hasEnergy = json.containsKey('energy') && json['energy'] != null;
    final hasRms = json.containsKey('rms') && json['rms'] != null;
    final energy = hasEnergy
        ? requireJsonFinite(json, 'energy')
        : hasRms
        ? requireJsonFinite(json, 'rms')
        : throw ArgumentError.value(
            json['energy'],
            'energy',
            'must be a finite number (or provide rms)',
          );
    return EnergyEnvelopeSample(
      timestampMs: requireJsonInt(json, 'timestampMs'),
      energy: energy,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is EnergyEnvelopeSample &&
      other.timestampMs == timestampMs &&
      other.energy == energy;

  @override
  int get hashCode => Object.hash(timestampMs, energy);

  @override
  String toString() => 'EnergyEnvelopeSample($timestampMs, $energy)';

  static int _safeInt(int value, String name) {
    // Timestamps may be slightly negative (pre-roll) but must stay
    // inside the dart2js-safe integer range.
    if (value < -maxSafeInt || value > maxSafeInt) {
      throw ArgumentError.value(value, name, 'must be inside ±(2^53 - 1)');
    }
    return value;
  }

  static double _unitEnergy(double value, String name) {
    requireInRange(value, name, 0.0, 1.0);
    return canonicalDouble(value, name);
  }
}

/// One already-captured (or offset-bearing) angle plus its energy
/// envelope. This is a local DTO and does not modify
/// `lib/src/multicam/**`.
final class SpeakerEnergyAngleInput {
  SpeakerEnergyAngleInput({
    required String angleId,
    required List<EnergyEnvelopeSample> energySamples,
    this.isMaster = false,
    int syncOffsetMs = 0,
    String? mediaRef,
  }) : angleId = requireNonEmptyString(angleId, 'angleId'),
       energySamples = unmodifiableList(energySamples),
       syncOffsetMs = _safeOffset(syncOffsetMs, 'syncOffsetMs'),
       mediaRef = mediaRef == null || mediaRef.isEmpty
           ? null
           : mediaRef;

  static const jsonKeys = <String>[
    'angleId',
    'energySamples',
    'isMaster',
    'mediaRef',
    'syncOffsetMs',
  ];

  final String angleId;
  final List<EnergyEnvelopeSample> energySamples;
  final bool isMaster;

  /// Added to each sample's [EnergyEnvelopeSample.timestampMs] to
  /// obtain the public-timeline timestamp. Also subtracted from a
  /// public cut time to recover the source time used in FFmpeg
  /// `trim` / `atrim`.
  final int syncOffsetMs;

  /// Optional media path recorded on the plan. The FFmpeg argument
  /// list always uses the deterministic placeholder `ANGLE_<angleId>`.
  final String? mediaRef;

  /// Placeholder used in [AutoSwitchFfmpegCompose.args] for this angle.
  String get inputPlaceholder => AutoSwitchFfmpegCompose.anglePlaceholder(angleId);

  Map<String, Object?> toJson() => {
    'angleId': angleId,
    'energySamples': [for (final sample in energySamples) sample.toJson()],
    'isMaster': isMaster,
    'mediaRef': mediaRef,
    'syncOffsetMs': syncOffsetMs,
  };

  String toCanonicalJson() => encodeCanonicalJson(toJson());

  factory SpeakerEnergyAngleInput.fromJson(Map<String, Object?> json) =>
      SpeakerEnergyAngleInput(
        angleId: requireJsonString(json, 'angleId'),
        energySamples: [
          for (final item in requireJsonList(json, 'energySamples'))
            EnergyEnvelopeSample.fromJson(asJsonMap(item, 'energySamples[]')),
        ],
        isMaster: requireJsonBool(json, 'isMaster'),
        syncOffsetMs: requireJsonInt(json, 'syncOffsetMs'),
        mediaRef: optionalJsonString(json, 'mediaRef'),
      );

  @override
  bool operator ==(Object other) =>
      other is SpeakerEnergyAngleInput &&
      other.angleId == angleId &&
      listEquals(other.energySamples, energySamples) &&
      other.isMaster == isMaster &&
      other.syncOffsetMs == syncOffsetMs &&
      other.mediaRef == mediaRef;

  @override
  int get hashCode => Object.hash(
    angleId,
    Object.hashAll(energySamples),
    isMaster,
    syncOffsetMs,
    mediaRef,
  );

  @override
  String toString() =>
      'SpeakerEnergyAngleInput($angleId samples=${energySamples.length} '
      'master=$isMaster offset=$syncOffsetMs)';

  static int _safeOffset(int value, String name) {
    if (value < -maxSafeInt || value > maxSafeInt) {
      throw ArgumentError.value(value, name, 'must be inside ±(2^53 - 1)');
    }
    return value;
  }
}

/// One energy-driven picture cut. Named to avoid colliding with
/// `MulticamSwitchPoint`.
final class EnergyDrivenCutPoint {
  EnergyDrivenCutPoint({
    required int atMs,
    required String fromAngleId,
    required String toAngleId,
    required String reason,
  }) : atMs = _nonNegative(atMs, 'atMs'),
       fromAngleId = requireNonEmptyString(fromAngleId, 'fromAngleId'),
       toAngleId = requireNonEmptyString(toAngleId, 'toAngleId'),
       reason = requireNonEmptyString(reason, 'reason') {
    if (this.toAngleId == this.fromAngleId) {
      throw ArgumentError.value(
        this.toAngleId,
        'toAngleId',
        'must differ from fromAngleId',
      );
    }
  }

  static const jsonKeys = <String>[
    'atMs',
    'fromAngleId',
    'reason',
    'toAngleId',
  ];

  final int atMs;
  final String fromAngleId;
  final String toAngleId;
  final String reason;

  Map<String, Object?> toJson() => {
    'atMs': atMs,
    'fromAngleId': fromAngleId,
    'reason': reason,
    'toAngleId': toAngleId,
  };

  String toCanonicalJson() => encodeCanonicalJson(toJson());

  factory EnergyDrivenCutPoint.fromJson(Map<String, Object?> json) =>
      EnergyDrivenCutPoint(
        atMs: requireJsonInt(json, 'atMs'),
        fromAngleId: requireJsonString(json, 'fromAngleId'),
        toAngleId: requireJsonString(json, 'toAngleId'),
        reason: requireJsonString(json, 'reason'),
      );

  @override
  bool operator ==(Object other) =>
      other is EnergyDrivenCutPoint &&
      other.atMs == atMs &&
      other.fromAngleId == fromAngleId &&
      other.toAngleId == toAngleId &&
      other.reason == reason;

  @override
  int get hashCode => Object.hash(atMs, fromAngleId, toAngleId, reason);

  @override
  String toString() =>
      'EnergyDrivenCutPoint($atMs $fromAngleId->$toAngleId $reason)';

  static int _nonNegative(int value, String name) {
    requireNonNegativeInt(value, name);
    requireSafeInt(value, name);
    return value;
  }
}

/// One contiguous, half-open picture segment on the public timeline.
final class AutoSwitchShotSegment {
  AutoSwitchShotSegment({
    required int startMs,
    required int endMs,
    required String angleId,
    required this.sourceInMs,
    required this.sourceOutMs,
  }) : startMs = _nonNegative(startMs, 'startMs'),
       endMs = _nonNegative(endMs, 'endMs'),
       angleId = requireNonEmptyString(angleId, 'angleId') {
    if (endMs <= startMs) {
      throw ArgumentError.value(
        endMs,
        'endMs',
        'must be > startMs ($startMs)',
      );
    }
    if (sourceOutMs <= sourceInMs) {
      throw ArgumentError.value(
        sourceOutMs,
        'sourceOutMs',
        'must be > sourceInMs ($sourceInMs)',
      );
    }
    if (sourceOutMs - sourceInMs != durationMs) {
      throw ArgumentError.value(
        sourceOutMs - sourceInMs,
        'source duration',
        'must equal timeline duration $durationMs',
      );
    }
  }

  static const jsonKeys = <String>[
    'angleId',
    'durationMs',
    'endMs',
    'sourceInMs',
    'sourceOutMs',
    'startMs',
  ];

  final int startMs;
  final int endMs;
  final String angleId;
  final int sourceInMs;
  final int sourceOutMs;

  int get durationMs => endMs - startMs;

  Map<String, Object?> toJson() => {
    'angleId': angleId,
    'durationMs': durationMs,
    'endMs': endMs,
    'sourceInMs': sourceInMs,
    'sourceOutMs': sourceOutMs,
    'startMs': startMs,
  };

  String toCanonicalJson() => encodeCanonicalJson(toJson());

  factory AutoSwitchShotSegment.fromJson(Map<String, Object?> json) =>
      AutoSwitchShotSegment(
        startMs: requireJsonInt(json, 'startMs'),
        endMs: requireJsonInt(json, 'endMs'),
        angleId: requireJsonString(json, 'angleId'),
        sourceInMs: requireJsonInt(json, 'sourceInMs'),
        sourceOutMs: requireJsonInt(json, 'sourceOutMs'),
      );

  @override
  bool operator ==(Object other) =>
      other is AutoSwitchShotSegment &&
      other.startMs == startMs &&
      other.endMs == endMs &&
      other.angleId == angleId &&
      other.sourceInMs == sourceInMs &&
      other.sourceOutMs == sourceOutMs;

  @override
  int get hashCode =>
      Object.hash(startMs, endMs, angleId, sourceInMs, sourceOutMs);

  @override
  String toString() =>
      'AutoSwitchShotSegment($startMs-$endMs $angleId src=$sourceInMs-$sourceOutMs)';
}

/// One contiguous audio instruction on the public timeline.
final class AutoSwitchAudioSegment {
  AutoSwitchAudioSegment({
    required int startMs,
    required int endMs,
    required String angleId,
    required this.sourceInMs,
    required this.sourceOutMs,
  }) : startMs = _nonNegative(startMs, 'startMs'),
       endMs = _nonNegative(endMs, 'endMs'),
       angleId = requireNonEmptyString(angleId, 'angleId') {
    if (endMs <= startMs) {
      throw ArgumentError.value(
        endMs,
        'endMs',
        'must be > startMs ($startMs)',
      );
    }
    if (sourceOutMs <= sourceInMs) {
      throw ArgumentError.value(
        sourceOutMs,
        'sourceOutMs',
        'must be > sourceInMs ($sourceInMs)',
      );
    }
    if (sourceOutMs - sourceInMs != durationMs) {
      throw ArgumentError.value(
        sourceOutMs - sourceInMs,
        'source duration',
        'must equal timeline duration $durationMs',
      );
    }
  }

  static const jsonKeys = <String>[
    'angleId',
    'durationMs',
    'endMs',
    'sourceInMs',
    'sourceOutMs',
    'startMs',
  ];

  final int startMs;
  final int endMs;
  final String angleId;
  final int sourceInMs;
  final int sourceOutMs;

  int get durationMs => endMs - startMs;

  Map<String, Object?> toJson() => {
    'angleId': angleId,
    'durationMs': durationMs,
    'endMs': endMs,
    'sourceInMs': sourceInMs,
    'sourceOutMs': sourceOutMs,
    'startMs': startMs,
  };

  String toCanonicalJson() => encodeCanonicalJson(toJson());

  factory AutoSwitchAudioSegment.fromJson(Map<String, Object?> json) =>
      AutoSwitchAudioSegment(
        startMs: requireJsonInt(json, 'startMs'),
        endMs: requireJsonInt(json, 'endMs'),
        angleId: requireJsonString(json, 'angleId'),
        sourceInMs: requireJsonInt(json, 'sourceInMs'),
        sourceOutMs: requireJsonInt(json, 'sourceOutMs'),
      );

  @override
  bool operator ==(Object other) =>
      other is AutoSwitchAudioSegment &&
      other.startMs == startMs &&
      other.endMs == endMs &&
      other.angleId == angleId &&
      other.sourceInMs == sourceInMs &&
      other.sourceOutMs == sourceOutMs;

  @override
  int get hashCode =>
      Object.hash(startMs, endMs, angleId, sourceInMs, sourceOutMs);

  @override
  String toString() =>
      'AutoSwitchAudioSegment($startMs-$endMs $angleId)';
}

/// Flattened audio plan: either follows the picture or stays locked
/// on the master angle.
final class AutoSwitchAudioTrack {
  AutoSwitchAudioTrack({
    required this.lockedMaster,
    required this.masterAngleId,
    required List<AutoSwitchAudioSegment> segments,
  }) : segments = unmodifiableList(segments) {
    if (lockedMaster) {
      if (masterAngleId == null || masterAngleId!.isEmpty) {
        throw ArgumentError.value(
          masterAngleId,
          'masterAngleId',
          'required when lockedMaster is true',
        );
      }
    }
    if (this.segments.isEmpty) {
      throw ArgumentError.value(
        this.segments,
        'segments',
        'must not be empty',
      );
    }
    if (lockedMaster) {
      for (final segment in this.segments) {
        if (segment.angleId != masterAngleId) {
          throw ArgumentError.value(
            segment.angleId,
            'segments',
            'must all use the locked master angle $masterAngleId',
          );
        }
      }
    }
  }

  static const jsonKeys = <String>[
    'lockedMaster',
    'masterAngleId',
    'segments',
  ];

  final bool lockedMaster;
  final String? masterAngleId;
  final List<AutoSwitchAudioSegment> segments;

  Map<String, Object?> toJson() => {
    'lockedMaster': lockedMaster,
    'masterAngleId': masterAngleId,
    'segments': [for (final segment in segments) segment.toJson()],
  };

  String toCanonicalJson() => encodeCanonicalJson(toJson());

  factory AutoSwitchAudioTrack.fromJson(Map<String, Object?> json) =>
      AutoSwitchAudioTrack(
        lockedMaster: requireJsonBool(json, 'lockedMaster'),
        masterAngleId: optionalJsonString(json, 'masterAngleId'),
        segments: [
          for (final item in requireJsonList(json, 'segments'))
            AutoSwitchAudioSegment.fromJson(asJsonMap(item, 'segments[]')),
        ],
      );

  @override
  bool operator ==(Object other) =>
      other is AutoSwitchAudioTrack &&
      other.lockedMaster == lockedMaster &&
      other.masterAngleId == masterAngleId &&
      listEquals(other.segments, segments);

  @override
  int get hashCode =>
      Object.hash(lockedMaster, masterAngleId, Object.hashAll(segments));

  @override
  String toString() =>
      'AutoSwitchAudioTrack(locked=$lockedMaster master=$masterAngleId '
      'segments=${segments.length})';
}

/// A competing angle that would have caused a cut, but was held.
final class SuppressedSwitchCandidate {
  SuppressedSwitchCandidate({
    required int atMs,
    required String currentAngleId,
    required String candidateAngleId,
    required String reason,
    required double currentEnergy,
    required double candidateEnergy,
  }) : atMs = _nonNegative(atMs, 'atMs'),
       currentAngleId = requireNonEmptyString(
         currentAngleId,
         'currentAngleId',
       ),
       candidateAngleId = requireNonEmptyString(
         candidateAngleId,
         'candidateAngleId',
       ),
       reason = requireNonEmptyString(reason, 'reason'),
       currentEnergy = _unit(currentEnergy, 'currentEnergy'),
       candidateEnergy = _unit(candidateEnergy, 'candidateEnergy');

  static const jsonKeys = <String>[
    'atMs',
    'candidateAngleId',
    'candidateEnergy',
    'currentAngleId',
    'currentEnergy',
    'reason',
  ];

  final int atMs;
  final String currentAngleId;
  final String candidateAngleId;
  final String reason;
  final double currentEnergy;
  final double candidateEnergy;

  Map<String, Object?> toJson() => {
    'atMs': atMs,
    'candidateAngleId': candidateAngleId,
    'candidateEnergy': candidateEnergy,
    'currentAngleId': currentAngleId,
    'currentEnergy': currentEnergy,
    'reason': reason,
  };

  String toCanonicalJson() => encodeCanonicalJson(toJson());

  factory SuppressedSwitchCandidate.fromJson(Map<String, Object?> json) =>
      SuppressedSwitchCandidate(
        atMs: requireJsonInt(json, 'atMs'),
        currentAngleId: requireJsonString(json, 'currentAngleId'),
        candidateAngleId: requireJsonString(json, 'candidateAngleId'),
        reason: requireJsonString(json, 'reason'),
        currentEnergy: requireJsonFinite(json, 'currentEnergy'),
        candidateEnergy: requireJsonFinite(json, 'candidateEnergy'),
      );

  @override
  bool operator ==(Object other) =>
      other is SuppressedSwitchCandidate &&
      other.atMs == atMs &&
      other.currentAngleId == currentAngleId &&
      other.candidateAngleId == candidateAngleId &&
      other.reason == reason &&
      other.currentEnergy == currentEnergy &&
      other.candidateEnergy == candidateEnergy;

  @override
  int get hashCode => Object.hash(
    atMs,
    currentAngleId,
    candidateAngleId,
    reason,
    currentEnergy,
    candidateEnergy,
  );

  @override
  String toString() =>
      'SuppressedSwitchCandidate($atMs $currentAngleId>$candidateAngleId $reason)';

  static int _nonNegative(int value, String name) {
    requireNonNegativeInt(value, name);
    requireSafeInt(value, name);
    return value;
  }

  static double _unit(double value, String name) {
    requireInRange(value, name, 0.0, 1.0);
    return canonicalDouble(value, name);
  }
}

/// One FFmpeg input used by [AutoSwitchFfmpegCompose].
final class AutoSwitchFfmpegInput {
  AutoSwitchFfmpegInput({
    required String angleId,
    required int inputIndex,
    required String pathPlaceholder,
  }) : angleId = requireNonEmptyString(angleId, 'angleId'),
       inputIndex = _nonNegative(inputIndex, 'inputIndex'),
       pathPlaceholder = requireNonEmptyString(
         pathPlaceholder,
         'pathPlaceholder',
       );

  static const jsonKeys = <String>[
    'angleId',
    'inputIndex',
    'pathPlaceholder',
  ];

  final String angleId;
  final int inputIndex;
  final String pathPlaceholder;

  Map<String, Object?> toJson() => {
    'angleId': angleId,
    'inputIndex': inputIndex,
    'pathPlaceholder': pathPlaceholder,
  };

  String toCanonicalJson() => encodeCanonicalJson(toJson());

  factory AutoSwitchFfmpegInput.fromJson(Map<String, Object?> json) =>
      AutoSwitchFfmpegInput(
        angleId: requireJsonString(json, 'angleId'),
        inputIndex: requireJsonInt(json, 'inputIndex'),
        pathPlaceholder: requireJsonString(json, 'pathPlaceholder'),
      );

  @override
  bool operator ==(Object other) =>
      other is AutoSwitchFfmpegInput &&
      other.angleId == angleId &&
      other.inputIndex == inputIndex &&
      other.pathPlaceholder == pathPlaceholder;

  @override
  int get hashCode => Object.hash(angleId, inputIndex, pathPlaceholder);

  @override
  String toString() =>
      'AutoSwitchFfmpegInput($inputIndex $angleId $pathPlaceholder)';

  static int _nonNegative(int value, String name) {
    requireNonNegativeInt(value, name);
    requireSafeInt(value, name);
    return value;
  }
}

/// Deterministic FFmpeg argument list that trims each planned shot
/// from its angle and concatenates picture (and, unless audio is
/// locked to the master, audio) in lockstep.
final class AutoSwitchFfmpegCompose {
  AutoSwitchFfmpegCompose({
    required List<String> args,
    required this.filterComplex,
    required List<AutoSwitchFfmpegInput> inputs,
    required String outputFilename,
  }) : args = unmodifiableList(args),
       inputs = unmodifiableList(inputs),
       outputFilename = requireNonEmptyString(
         outputFilename,
         'outputFilename',
       ) {
    if (this.args.isEmpty) {
      throw ArgumentError.value(this.args, 'args', 'must not be empty');
    }
    if (this.inputs.isEmpty) {
      throw ArgumentError.value(this.inputs, 'inputs', 'must not be empty');
    }
    if (this.args.last != this.outputFilename &&
        this.args.last != outputPlaceholder) {
      throw ArgumentError.value(
        this.args.last,
        'args',
        'must end with outputFilename or $outputPlaceholder',
      );
    }
  }

  /// Placeholder substituted by the caller for the composed output path.
  static const outputPlaceholder = 'OUTPUT';

  static const defaultOutputFilename = 'multicam_auto_switch_output.mp4';

  /// Deterministic input placeholder for [angleId].
  static String anglePlaceholder(String angleId) => 'ANGLE_$angleId';

  static const jsonKeys = <String>[
    'args',
    'filterComplex',
    'inputs',
    'outputFilename',
  ];

  /// Full FFmpeg argument list (not including the `ffmpeg` binary).
  final List<String> args;

  /// `-filter_complex` graph using `trim` / `atrim` / `concat`.
  final String filterComplex;

  final List<AutoSwitchFfmpegInput> inputs;
  final String outputFilename;

  Map<String, Object?> toJson() => {
    'args': List<String>.from(args),
    'filterComplex': filterComplex,
    'inputs': [for (final input in inputs) input.toJson()],
    'outputFilename': outputFilename,
  };

  String toCanonicalJson() => encodeCanonicalJson(toJson());

  factory AutoSwitchFfmpegCompose.fromJson(Map<String, Object?> json) =>
      AutoSwitchFfmpegCompose(
        args: requireJsonStringList(json, 'args'),
        filterComplex: requireJsonString(json, 'filterComplex'),
        inputs: [
          for (final item in requireJsonList(json, 'inputs'))
            AutoSwitchFfmpegInput.fromJson(asJsonMap(item, 'inputs[]')),
        ],
        outputFilename: requireJsonString(json, 'outputFilename'),
      );

  @override
  bool operator ==(Object other) =>
      other is AutoSwitchFfmpegCompose &&
      listEquals(other.args, args) &&
      other.filterComplex == filterComplex &&
      listEquals(other.inputs, inputs) &&
      other.outputFilename == outputFilename;

  @override
  int get hashCode => Object.hash(
    Object.hashAll(args),
    filterComplex,
    Object.hashAll(inputs),
    outputFilename,
  );

  @override
  String toString() =>
      'AutoSwitchFfmpegCompose(${args.length} args, ${inputs.length} inputs)';
}

int _nonNegative(int value, String name) {
  requireNonNegativeInt(value, name);
  requireSafeInt(value, name);
  return value;
}
