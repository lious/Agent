/// Deterministic speaker-energy multicam auto-switch planner.
/// Web-safe: no dart:io.
///
/// This planner consumes already-synchronised (or offset-bearing)
/// angles plus short-time energy envelopes and compiles a
/// [SpeakerEnergyAutoSwitchPlan]. It does not run FFmpeg, does not
/// replace the Increment 19.01 [MulticamSyncPlanner], and does not
/// replace the ADR 0427 [MulticamAngleSwitcher] /
/// [MulticamSwitchSession] manual switch session.
library;

import 'auto_switch_config.dart';
import 'auto_switch_json.dart';
import 'auto_switch_models.dart';
import 'auto_switch_plan.dart';

/// Compiles a validated [SpeakerEnergyAutoSwitchConfig] plus
/// per-angle energy envelopes into a deterministic auto-switch plan.
final class SpeakerEnergyAutoSwitchPlanner {
  const SpeakerEnergyAutoSwitchPlanner();

  /// Plan energy-driven picture cuts (and the matching audio track)
  /// for [angles] over `[0, sourceDurationMs]`.
  ///
  /// Illegal inputs return a [SpeakerEnergyAutoSwitchOutcome] with a
  /// stable [MulticamAutoSwitchCodes] value; they are never swallowed.
  SpeakerEnergyAutoSwitchOutcome plan({
    required SpeakerEnergyAutoSwitchConfig config,
    required int sourceDurationMs,
    required List<SpeakerEnergyAngleInput> angles,
  }) {
    if (sourceDurationMs <= 0 || sourceDurationMs > maxSafeInt) {
      return SpeakerEnergyAutoSwitchOutcome.error(
        MulticamAutoSwitchCodes.invalidDuration,
        'sourceDurationMs must be a positive integer <= 2^53 - 1',
      );
    }

    final validated = _validateAngles(angles, config);
    if (validated.error != null) return validated.error!;
    final aligned = validated.angles;
    final openingId = validated.openingAngleId;
    final masterId = validated.masterAngleId;

    if (config.lockMasterAudio && masterId == null) {
      return SpeakerEnergyAutoSwitchOutcome.error(
        MulticamAutoSwitchCodes.invalidAngles,
        'lockMasterAudio requires exactly one angle with isMaster=true',
      );
    }

    final fps = config.fps;
    final cuts = <EnergyDrivenCutPoint>[];
    final suppressed = <SuppressedSwitchCandidate>[];

    var currentId = openingId;
    var lastSwitchMs = 0;
    var pending = _OpenSuppression.none;

    void flushPending() {
      final open = pending;
      if (open.isOpen) {
        suppressed.add(
          SuppressedSwitchCandidate(
            atMs: open.atMs,
            currentAngleId: open.currentAngleId,
            candidateAngleId: open.candidateAngleId,
            reason: open.reason,
            currentEnergy: open.currentEnergy,
            candidateEnergy: open.candidateEnergy,
          ),
        );
        pending = _OpenSuppression.none;
      }
    }

    final lastFrameExclusive = frameIndexAtMs(sourceDurationMs, fps);
    // Visit every frame origin strictly inside the source duration.
    for (var frame = 1; frame <= lastFrameExclusive; frame++) {
      final t = timestampMsAtFrame(frame, fps);
      if (t <= 0 || t >= sourceDurationMs) continue;

      final energies = <String, double>{
        for (final angle in aligned) angle.angleId: angle.energyAt(t),
      };
      final leadingId = _leadingAngle(
        energies: energies,
        currentId: currentId,
      );
      final currentEnergy = energies[currentId]!;
      final leadingEnergy = energies[leadingId]!;

      if (leadingId == currentId) {
        flushPending();
        continue;
      }

      String? reason;
      if (leadingEnergy < config.holdEnergyFloor) {
        reason = MulticamAutoSwitchReasons.lowConfidence;
      } else if (currentEnergy >= config.holdEnergyFloor &&
          leadingEnergy < currentEnergy + config.hysteresisRatio) {
        reason = MulticamAutoSwitchReasons.energyTooClose;
      } else if (t - lastSwitchMs < config.minShotDurationMs) {
        reason = MulticamAutoSwitchReasons.minShotHold;
      }

      if (reason != null) {
        if (!pending.matches(t, currentId, leadingId, reason)) {
          flushPending();
          pending = _OpenSuppression(
            atMs: t,
            currentAngleId: currentId,
            candidateAngleId: leadingId,
            reason: reason,
            currentEnergy: currentEnergy,
            candidateEnergy: leadingEnergy,
          );
        }
        continue;
      }

      flushPending();
      cuts.add(
        EnergyDrivenCutPoint(
          atMs: t,
          fromAngleId: currentId,
          toAngleId: leadingId,
          reason: MulticamAutoSwitchReasons.energyLead,
        ),
      );
      currentId = leadingId;
      lastSwitchMs = t;
    }
    flushPending();

    suppressed.sort((a, b) {
      final byTime = a.atMs.compareTo(b.atMs);
      if (byTime != 0) return byTime;
      final byReason = a.reason.compareTo(b.reason);
      if (byReason != 0) return byReason;
      return a.candidateAngleId.compareTo(b.candidateAngleId);
    });

    final offsetById = <String, int>{
      for (final item in aligned) item.angleId: item.syncOffsetMs,
    };

    final shots = _buildShots(
      cuts: cuts,
      openingAngleId: openingId,
      sourceDurationMs: sourceDurationMs,
      offsetById: offsetById,
    );
    final audioTrack = _buildAudioTrack(
      shots: shots,
      lockMasterAudio: config.lockMasterAudio,
      masterAngleId: masterId,
      sourceDurationMs: sourceDurationMs,
      offsetById: offsetById,
    );

    return SpeakerEnergyAutoSwitchOutcome.ok(
      SpeakerEnergyAutoSwitchPlan(
        config: config,
        sourceDurationMs: sourceDurationMs,
        fps: fps,
        cuts: cuts,
        shots: shots,
        audioTrack: audioTrack,
        suppressedCandidates: suppressed,
      ),
    );
  }
}

class _ValidatedAngles {
  _ValidatedAngles({
    required this.angles,
    required this.openingAngleId,
    required this.masterAngleId,
    this.error,
  });

  final List<_AlignedAngle> angles;
  final String openingAngleId;
  final String? masterAngleId;
  final SpeakerEnergyAutoSwitchOutcome? error;
}

_ValidatedAngles _validateAngles(
  List<SpeakerEnergyAngleInput> angles,
  SpeakerEnergyAutoSwitchConfig config,
) {
  if (angles.isEmpty) {
    return _ValidatedAngles(
      angles: const [],
      openingAngleId: '',
      masterAngleId: null,
      error: SpeakerEnergyAutoSwitchOutcome.error(
        MulticamAutoSwitchCodes.invalidAngles,
        'at least one angle is required',
      ),
    );
  }

  final seen = <String>{};
  String? masterId;
  final aligned = <_AlignedAngle>[];

  for (final angle in angles) {
    if (angle.angleId.isEmpty) {
      return _ValidatedAngles(
        angles: const [],
        openingAngleId: '',
        masterAngleId: null,
        error: SpeakerEnergyAutoSwitchOutcome.error(
          MulticamAutoSwitchCodes.invalidAngles,
          'angleId must not be empty',
        ),
      );
    }
    if (!seen.add(angle.angleId)) {
      return _ValidatedAngles(
        angles: const [],
        openingAngleId: '',
        masterAngleId: null,
        error: SpeakerEnergyAutoSwitchOutcome.error(
          MulticamAutoSwitchCodes.invalidAngles,
          'duplicate angleId: ${angle.angleId}',
        ),
      );
    }
    if (angle.isMaster) {
      if (masterId != null) {
        return _ValidatedAngles(
          angles: const [],
          openingAngleId: '',
          masterAngleId: null,
          error: SpeakerEnergyAutoSwitchOutcome.error(
            MulticamAutoSwitchCodes.invalidAngles,
            'only one angle may be flagged isMaster',
          ),
        );
      }
      masterId = angle.angleId;
    }
    if (angle.energySamples.isEmpty) {
      return _ValidatedAngles(
        angles: const [],
        openingAngleId: '',
        masterAngleId: null,
        error: SpeakerEnergyAutoSwitchOutcome.error(
          MulticamAutoSwitchCodes.invalidEnvelope,
          'angle ${angle.angleId} has no energy samples',
        ),
      );
    }

    final points = <({int publicMs, double energy})>[];
    var previousSource = 0;
    var hasPrevious = false;
    for (final sample in angle.energySamples) {
      if (hasPrevious && sample.timestampMs <= previousSource) {
        return _ValidatedAngles(
          angles: const [],
          openingAngleId: '',
          masterAngleId: null,
          error: SpeakerEnergyAutoSwitchOutcome.error(
            MulticamAutoSwitchCodes.invalidEnvelope,
            'angle ${angle.angleId} energy timestamps must be strictly '
            'increasing',
          ),
        );
      }
      hasPrevious = true;
      previousSource = sample.timestampMs;
      final publicMs = sample.timestampMs + angle.syncOffsetMs;
      if (publicMs < -maxSafeInt || publicMs > maxSafeInt) {
        return _ValidatedAngles(
          angles: const [],
          openingAngleId: '',
          masterAngleId: null,
          error: SpeakerEnergyAutoSwitchOutcome.error(
            MulticamAutoSwitchCodes.invalidEnvelope,
            'angle ${angle.angleId} public timestamp overflows the '
            'safe integer range',
          ),
        );
      }
      points.add((publicMs: publicMs, energy: sample.energy));
    }
    aligned.add(_AlignedAngle(angleId: angle.angleId, syncOffsetMs: angle.syncOffsetMs, samples: points));
  }

  final opening = config.openingAngleId;
  late final String openingId;
  if (opening != null) {
    if (!seen.contains(opening)) {
      return _ValidatedAngles(
        angles: const [],
        openingAngleId: '',
        masterAngleId: null,
        error: SpeakerEnergyAutoSwitchOutcome.error(
          MulticamAutoSwitchCodes.invalidAngles,
          'openingAngleId "$opening" is not in the angle list',
        ),
      );
    }
    openingId = opening;
  } else if (masterId != null) {
    openingId = masterId;
  } else {
    final ids = seen.toList()..sort();
    openingId = ids.first;
  }

  // Keep a stable evaluation order (lexicographic angleId) so ties
  // break deterministically even when the caller shuffles inputs.
  aligned.sort((a, b) => a.angleId.compareTo(b.angleId));

  return _ValidatedAngles(
    angles: aligned,
    openingAngleId: openingId,
    masterAngleId: masterId,
  );
}

/// Pick the leading angle at this window.
///
/// The current angle wins ties. Among other angles that share the
/// maximum energy, the lexicographically smallest `angleId` wins, so
/// the result is independent of input order.
String _leadingAngle({
  required Map<String, double> energies,
  required String currentId,
}) {
  var bestId = currentId;
  var bestEnergy = energies[currentId]!;
  final ids = energies.keys.toList()..sort();
  for (final id in ids) {
    final energy = energies[id]!;
    if (id == currentId) continue;
    if (energy > bestEnergy) {
      bestId = id;
      bestEnergy = energy;
    }
  }
  return bestId;
}

List<AutoSwitchShotSegment> _buildShots({
  required List<EnergyDrivenCutPoint> cuts,
  required String openingAngleId,
  required int sourceDurationMs,
  required Map<String, int> offsetById,
}) {
  final bounds = <int>[0];
  final ids = <String>[openingAngleId];
  for (final cut in cuts) {
    bounds.add(cut.atMs);
    ids.add(cut.toAngleId);
  }
  bounds.add(sourceDurationMs);

  final shots = <AutoSwitchShotSegment>[];
  for (var i = 0; i < ids.length; i++) {
    final start = bounds[i];
    final end = bounds[i + 1];
    final angleId = ids[i];
    final offset = offsetById[angleId] ?? 0;
    shots.add(
      AutoSwitchShotSegment(
        startMs: start,
        endMs: end,
        angleId: angleId,
        sourceInMs: start - offset,
        sourceOutMs: end - offset,
      ),
    );
  }
  return shots;
}

AutoSwitchAudioTrack _buildAudioTrack({
  required List<AutoSwitchShotSegment> shots,
  required bool lockMasterAudio,
  required String? masterAngleId,
  required int sourceDurationMs,
  required Map<String, int> offsetById,
}) {
  if (lockMasterAudio) {
    final master = masterAngleId!;
    final offset = offsetById[master] ?? 0;
    return AutoSwitchAudioTrack(
      lockedMaster: true,
      masterAngleId: master,
      segments: [
        AutoSwitchAudioSegment(
          startMs: 0,
          endMs: sourceDurationMs,
          angleId: master,
          sourceInMs: 0 - offset,
          sourceOutMs: sourceDurationMs - offset,
        ),
      ],
    );
  }

  return AutoSwitchAudioTrack(
    lockedMaster: false,
    masterAngleId: masterAngleId,
    segments: [
      for (final shot in shots)
        AutoSwitchAudioSegment(
          startMs: shot.startMs,
          endMs: shot.endMs,
          angleId: shot.angleId,
          sourceInMs: shot.sourceInMs,
          sourceOutMs: shot.sourceOutMs,
        ),
    ],
  );
}

class _AlignedAngle {
  _AlignedAngle({
    required this.angleId,
    required this.syncOffsetMs,
    required this.samples,
  });

  final String angleId;
  final int syncOffsetMs;
  final List<({int publicMs, double energy})> samples;

  /// Zero-order hold: the last sample whose public timestamp is `<= t`.
  /// Before the first sample the energy is `0.0`.
  double energyAt(int publicMs) {
    if (samples.isEmpty) return 0.0;
    if (publicMs < samples.first.publicMs) return 0.0;
    var lo = 0;
    var hi = samples.length - 1;
    var index = 0;
    while (lo <= hi) {
      final mid = lo + ((hi - lo) >> 1);
      if (samples[mid].publicMs <= publicMs) {
        index = mid;
        lo = mid + 1;
      } else {
        hi = mid - 1;
      }
    }
    return samples[index].energy;
  }
}

class _OpenSuppression {
  const _OpenSuppression({
    required this.atMs,
    required this.currentAngleId,
    required this.candidateAngleId,
    required this.reason,
    required this.currentEnergy,
    required this.candidateEnergy,
  });

  static const none = _OpenSuppression(
    atMs: -1,
    currentAngleId: '',
    candidateAngleId: '',
    reason: '',
    currentEnergy: 0.0,
    candidateEnergy: 0.0,
  );

  final int atMs;
  final String currentAngleId;
  final String candidateAngleId;
  final String reason;
  final double currentEnergy;
  final double candidateEnergy;

  bool get isOpen => atMs >= 0;

  bool matches(
    int t,
    String currentId,
    String candidateId,
    String nextReason,
  ) {
    return isOpen &&
        currentAngleId == currentId &&
        candidateAngleId == candidateId &&
        reason == nextReason;
  }
}
