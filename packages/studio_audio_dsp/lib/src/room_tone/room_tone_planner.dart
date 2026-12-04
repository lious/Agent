/// Deterministic room-tone / ambience heal planner.
/// Web-safe: no dart:io.
library;

import 'room_tone_filter.dart';
import 'room_tone_gap.dart';
import 'room_tone_gap_plan.dart';
import 'room_tone_input.dart';
import 'room_tone_plan.dart';
import 'room_tone_preset.dart';
import 'room_tone_preset_id.dart';
import 'room_tone_sample_window.dart';
import 'room_tone_units.dart';
import 'room_tone_warning.dart';

/// Selects a nearby low-energy, non-dialogue, non-music-bed sample
/// window for each gap, decides whether the sample must be looped
/// with an `acrossfade` splice, and compiles a deterministic FFmpeg
/// 7.1.5 filter graph.
///
/// The planner never mutates its inputs, never reads the clock, never
/// uses a RNG, and never imports dart:io.
final class RoomTonePlanner {
  const RoomTonePlanner();

  /// Plan fills from [input] and an optional preset.
  ///
  /// When [preset] is omitted, [presetId] is resolved from the catalog
  /// (default: [RoomTonePresetId.dialogueEdit]).
  RoomTonePlan plan({
    required RoomToneInput input,
    RoomTonePreset? preset,
    RoomTonePresetId? presetId,
  }) {
    final target =
        preset ??
        RoomTonePreset.byId(presetId ?? RoomTonePresetId.dialogueEdit);
    final warningCodes = <String>{};
    final fills = <RoomToneGapPlan>[
      for (final gap in input.gaps)
        _planGap(
          gap: gap,
          input: input,
          preset: target,
          warningCodes: warningCodes,
        ),
    ];
    final warnings = [
      for (final code in RoomToneWarning.canonicalCodeOrder)
        if (warningCodes.contains(code)) _warningFor(code),
    ];
    final filter = RoomToneFilterSpec.compile(input: input, fills: fills);
    return RoomTonePlan(
      preset: target,
      input: input,
      fills: fills,
      warnings: warnings,
      filter: filter,
    );
  }

  /// Convenience: plan one of the four catalogued presets by id.
  RoomTonePlan planPreset(
    RoomTonePresetId presetId, {
    required RoomToneInput input,
  }) {
    return plan(input: input, presetId: presetId);
  }

  RoomToneGapPlan _planGap({
    required RoomToneGap gap,
    required RoomToneInput input,
    required RoomTonePreset preset,
    required Set<String> warningCodes,
  }) {
    if (gap.durationSec > preset.maxGapSec + roomToneEpsilon) {
      warningCodes.add(RoomToneWarning.gapExceedsCapCode);
      return _unfilled(gap);
    }
    var sawShort = false;
    var sawWind = false;
    final eligible = <RoomToneSampleWindow>[];
    for (final window in input.windows) {
      if (window.overlaps(gap.startSec, gap.endSec)) {
        continue;
      }
      if (window.speechLikelihood >
          preset.maxSpeechLikelihood + roomToneEpsilon) {
        continue;
      }
      if (window.musicLikelihood >
          preset.maxMusicLikelihood + roomToneEpsilon) {
        continue;
      }
      if (preset.isWindLike(
        rmsDb: window.rmsDb,
        windRumbleDb: window.windRumbleDb,
      )) {
        sawWind = true;
        continue;
      }
      if (window.rmsDb < preset.minSelectableRmsDb - roomToneEpsilon ||
          window.rmsDb > preset.maxSelectableRmsDb + roomToneEpsilon) {
        continue;
      }
      if (window.durationSec < preset.minSampleSec - roomToneEpsilon) {
        sawShort = true;
        continue;
      }
      eligible.add(window);
    }
    if (sawShort) {
      warningCodes.add(RoomToneWarning.sampleTooShortCode);
    }
    if (sawWind) {
      warningCodes.add(RoomToneWarning.windLikeEnergyRejectedCode);
    }
    if (eligible.isEmpty) {
      warningCodes.add(RoomToneWarning.noSuitableWindowCode);
      return _unfilled(gap);
    }
    final chosen = _pickBest(windows: eligible, gap: gap, preset: preset);
    final requested = input.crossfadeSec ?? preset.defaultCrossfadeSec;
    var edge = _clamp(
      requested,
      preset.minCrossfadeSec,
      preset.maxCrossfadeSec,
    );
    var loopXf = _clamp(
      input.crossfadeSec ?? preset.loopCrossfadeSec,
      preset.minCrossfadeSec,
      preset.maxCrossfadeSec,
    );
    final halfGap = gap.durationSec / 2;
    final halfSample = chosen.durationSec / 2;
    final edgeCap = halfGap < halfSample ? halfGap : halfSample;
    if (edge - edgeCap > roomToneEpsilon) {
      edge = edgeCap < preset.minCrossfadeSec
          ? preset.minCrossfadeSec
          : edgeCap;
      warningCodes.add(RoomToneWarning.crossfadeClampedCode);
    }
    if (edge - requested > roomToneEpsilon ||
        requested - edge > roomToneEpsilon) {
      if (input.crossfadeSec != null ||
          (requested - edge).abs() > roomToneEpsilon) {
        warningCodes.add(RoomToneWarning.crossfadeClampedCode);
      }
    }
    final needsLoop = chosen.durationSec + roomToneEpsilon < gap.durationSec;
    if (needsLoop) {
      final loopCap = chosen.durationSec / 2;
      if (loopXf - loopCap > roomToneEpsilon) {
        loopXf = loopCap < preset.minCrossfadeSec
            ? preset.minCrossfadeSec
            : loopCap;
        warningCodes.add(RoomToneWarning.crossfadeClampedCode);
      }
      final cycleSec = canonicalizeRoomToneDouble(chosen.durationSec - loopXf);
      if (cycleSec <= roomToneEpsilon) {
        warningCodes.add(RoomToneWarning.sampleTooShortCode);
        warningCodes.add(RoomToneWarning.noSuitableWindowCode);
        return _unfilled(gap);
      }
      final cycleSamples = durationToSamples(cycleSec, input.sampleRateHz);
      final actualCycle = samplesToDuration(cycleSamples, input.sampleRateHz);
      var loopCount = 0;
      var covered = actualCycle;
      while (covered + roomToneEpsilon < gap.durationSec) {
        if (loopCount >= roomToneMaxLoopCount) {
          warningCodes.add(RoomToneWarning.gapExceedsCapCode);
          return _unfilled(gap);
        }
        loopCount += 1;
        covered = canonicalizeRoomToneDouble(actualCycle * (loopCount + 1));
      }
      return RoomToneGapPlan(
        gap: gap,
        filled: true,
        looped: true,
        loopCount: loopCount,
        cycleSamples: cycleSamples,
        cycleDurationSec: actualCycle,
        edgeCrossfadeSec: edge,
        loopCrossfadeSec: loopXf,
        estimatedFillRmsDb: chosen.rmsDb,
        sample: chosen,
      );
    }
    return RoomToneGapPlan(
      gap: gap,
      filled: true,
      looped: false,
      loopCount: 0,
      cycleSamples: 0,
      cycleDurationSec: 0.0,
      edgeCrossfadeSec: edge,
      loopCrossfadeSec: 0.0,
      estimatedFillRmsDb: chosen.rmsDb,
      sample: chosen,
    );
  }

  RoomToneSampleWindow _pickBest({
    required List<RoomToneSampleWindow> windows,
    required RoomToneGap gap,
    required RoomTonePreset preset,
  }) {
    RoomToneSampleWindow? best;
    var bestCost = double.infinity;
    for (final window in windows) {
      final cost = _cost(window: window, gap: gap, preset: preset);
      if (best == null || _isBetter(window, cost, best, bestCost)) {
        best = window;
        bestCost = cost;
      }
    }
    return best!;
  }

  double _cost({
    required RoomToneSampleWindow window,
    required RoomToneGap gap,
    required RoomTonePreset preset,
  }) {
    final distance = window.distanceTo(gap.startSec, gap.endSec);
    final energy = window.rmsDb - preset.minSelectableRmsDb;
    return canonicalizeRoomToneDouble(
      distance * preset.proximityWeight +
          energy * preset.energyWeight -
          window.durationSec * preset.durationWeight,
    );
  }

  bool _isBetter(
    RoomToneSampleWindow candidate,
    double candidateCost,
    RoomToneSampleWindow incumbent,
    double incumbentCost,
  ) {
    if (candidateCost < incumbentCost - roomToneEpsilon) return true;
    if (incumbentCost < candidateCost - roomToneEpsilon) return false;
    if (candidate.startSec < incumbent.startSec - roomToneEpsilon) return true;
    if (incumbent.startSec < candidate.startSec - roomToneEpsilon) {
      return false;
    }
    if (candidate.durationSec > incumbent.durationSec + roomToneEpsilon) {
      return true;
    }
    if (incumbent.durationSec > candidate.durationSec + roomToneEpsilon) {
      return false;
    }
    return candidate.rmsDb < incumbent.rmsDb - roomToneEpsilon;
  }

  RoomToneGapPlan _unfilled(RoomToneGap gap) {
    return RoomToneGapPlan(
      gap: gap,
      filled: false,
      looped: false,
      loopCount: 0,
      cycleSamples: 0,
      cycleDurationSec: 0.0,
      edgeCrossfadeSec: 0.0,
      loopCrossfadeSec: 0.0,
      estimatedFillRmsDb: roomToneDbMin,
    );
  }

  double _clamp(double value, double min, double max) {
    if (value < min) return min;
    if (value > max) return max;
    return value;
  }

  RoomToneWarning _warningFor(String code) {
    switch (code) {
      case RoomToneWarning.noSuitableWindowCode:
        return RoomToneWarning.noSuitableWindow();
      case RoomToneWarning.sampleTooShortCode:
        return RoomToneWarning.sampleTooShort();
      case RoomToneWarning.windLikeEnergyRejectedCode:
        return RoomToneWarning.windLikeEnergyRejected();
      case RoomToneWarning.gapExceedsCapCode:
        return RoomToneWarning.gapExceedsCap();
      case RoomToneWarning.crossfadeClampedCode:
        return RoomToneWarning.crossfadeClamped();
      default:
        throw ArgumentError.value(code, 'code', 'unknown warning code');
    }
  }
}
