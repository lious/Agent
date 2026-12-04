/// Deterministic dub / VO timing-conform planner.
/// Web-safe: no dart:io.
library;

import 'dub_conform_atempo.dart';
import 'dub_conform_filter.dart';
import 'dub_conform_input.dart';
import 'dub_conform_plan.dart';
import 'dub_conform_preset.dart';
import 'dub_conform_preset_id.dart';
import 'dub_conform_segment_plan.dart';
import 'dub_conform_units.dart';
import 'dub_conform_warning.dart';

/// Computes the tempo needed to fit an already-measured dub or
/// voice-over into a picture or subtitle window, splits out-of-range
/// factors into a portable FFmpeg 7.1.5 `atempo` chain, and prefers
/// end-of-sentence / cue landings when segmented windows are
/// supplied.
///
/// The planner never mutates its inputs, never reads the clock, never
/// uses a RNG, never imports dart:io, and never invents ASR or
/// word-level timings. When the required rate exceeds the legal
/// window it clamps, records the unapplied remainder, and does not
/// crop dialogue.
final class DubConformPlanner {
  const DubConformPlanner();

  /// Plan a conform from [input] and an optional preset.
  ///
  /// When [preset] is omitted, [presetId] is resolved from the catalog
  /// (default: [DubConformPresetId.interviewVo]).
  DubConformPlan plan({
    required DubConformInput input,
    DubConformPreset? preset,
    DubConformPresetId? presetId,
  }) {
    final target =
        preset ??
        DubConformPreset.byId(presetId ?? DubConformPresetId.interviewVo);
    final minRate = input.minRate ?? target.minRate;
    final maxRate = input.maxRate ?? target.maxRate;
    if (minRate - maxRate > dubConformEpsilon) {
      throw ArgumentError.value(minRate, 'minRate', 'must be <= maxRate');
    }
    requireInRange(
      minRate,
      'minRate',
      dubConformRateAbsMin,
      dubConformRateAbsMax,
    );
    requireInRange(
      maxRate,
      'maxRate',
      dubConformRateAbsMin,
      dubConformRateAbsMax,
    );
    final preferLanding =
        input.preferLandingPoints ?? target.preferLandingPoints;

    final warningCodes = <String>{};
    final resolved = _resolveWindows(input: input, warningCodes: warningCodes);
    if (resolved == null) {
      return _refused(preset: target, input: input, warningCodes: warningCodes);
    }

    final segments = preferLanding || resolved.length == 1
        ? _planPerCue(
            windows: resolved,
            minRate: minRate,
            maxRate: maxRate,
            maxChainLength: target.maxChainLength,
            toleranceSec: target.durationToleranceSec,
            warningCodes: warningCodes,
          )
        : _planGlobalRate(
            windows: resolved,
            minRate: minRate,
            maxRate: maxRate,
            maxChainLength: target.maxChainLength,
            toleranceSec: target.durationToleranceSec,
            warningCodes: warningCodes,
          );

    if (warningCodes.contains(DubConformWarning.atempoChainTooLongCode)) {
      return _refused(
        preset: target,
        input: input,
        warningCodes: warningCodes,
        measuredDurationSec: _sum(resolved.map((w) => w.sourceDurationSec)),
        targetDurationSec: _sum(resolved.map((w) => w.targetDurationSec)),
      );
    }

    final measured = _sum(segments.map((s) => s.sourceDurationSec));
    final targetDur = _sum(segments.map((s) => s.targetDurationSec));
    final voiceOut = _sum(segments.map((s) => s.expectedOutputDurationSec));
    final padTotal = _sum(segments.map((s) => s.padSec));
    // File duration includes leading pads used to hold landings.
    // Remainder is the unapplied dialogue fit (voice minus target)
    // so a pad cannot hide a shortfall or an overrun.
    final expected = canonicalizeDubConformDouble(voiceOut + padTotal);
    final required = requiredRateFor(
      sourceDurationSec: measured,
      targetDurationSec: targetDur,
    );
    final appliedVoice = canonicalizeDubConformDouble(measured / voiceOut);
    final remainder = canonicalizeDubConformDouble(voiceOut - targetDur);
    final rateClamped = segments.any((s) => s.rateClamped);

    if ((measured - targetDur).abs() <= target.durationToleranceSec) {
      warningCodes.add(DubConformWarning.alreadyInWindowCode);
    }

    final warnings = [
      for (final code in DubConformWarning.canonicalCodeOrder)
        if (warningCodes.contains(code)) _warningFor(code),
    ];
    final filter = DubConformFilterSpec.compile(segments);
    return DubConformPlan(
      preset: target,
      input: input,
      canConform: true,
      rateClamped: rateClamped,
      requiredRate: required,
      appliedRate: appliedVoice,
      measuredDurationSec: measured,
      targetDurationSec: targetDur,
      expectedOutputDurationSec: expected,
      remainderSec: remainder,
      segments: segments,
      warnings: warnings,
      filter: filter,
    );
  }

  /// Convenience: plan one of the four catalogued presets by id.
  DubConformPlan planPreset(
    DubConformPresetId presetId, {
    required DubConformInput input,
  }) {
    return plan(input: input, presetId: presetId);
  }

  List<_ResolvedWindow>? _resolveWindows({
    required DubConformInput input,
    required Set<String> warningCodes,
  }) {
    if (input.cues.isNotEmpty) {
      final windows = <_ResolvedWindow>[];
      var cursorSource = 0.0;
      var cursorTarget = 0.0;
      var incomplete = false;
      for (final cue in input.cues) {
        if (!cue.isComplete) {
          incomplete = true;
          continue;
        }
        final sourceDur = cue.resolvedSourceDurationSec!;
        final targetDur = cue.resolvedTargetDurationSec!;
        final sourceStart = cue.resolvedSourceStartSec ?? cursorSource;
        final sourceEnd =
            cue.resolvedSourceEndSec ??
            canonicalizeDubConformDouble(sourceStart + sourceDur);
        final targetStart = cue.resolvedTargetStartSec ?? cursorTarget;
        final targetEnd =
            cue.resolvedTargetEndSec ??
            canonicalizeDubConformDouble(targetStart + targetDur);
        windows.add(
          _ResolvedWindow(
            id: cue.id,
            sourceDurationSec: sourceDur,
            targetDurationSec: targetDur,
            sourceStartSec: sourceStart,
            sourceEndSec: sourceEnd,
            targetStartSec: targetStart,
            targetEndSec: targetEnd,
          ),
        );
        cursorSource = sourceEnd;
        cursorTarget = targetEnd;
      }
      if (incomplete) {
        warningCodes.add(DubConformWarning.cueIncompleteCode);
        return null;
      }
      if (windows.isEmpty) {
        warningCodes.add(DubConformWarning.cueIncompleteCode);
        return null;
      }
      return windows;
    }

    if (input.measuredDurationSec == null) {
      warningCodes.add(DubConformWarning.missingMeasuredDurationCode);
    }
    if (input.targetDurationSec == null) {
      warningCodes.add(DubConformWarning.missingTargetDurationCode);
    }
    if (input.measuredDurationSec == null || input.targetDurationSec == null) {
      return null;
    }
    final measured = input.measuredDurationSec!;
    final target = input.targetDurationSec!;
    return [
      _ResolvedWindow(
        id: 'whole',
        sourceDurationSec: measured,
        targetDurationSec: target,
        sourceStartSec: null,
        sourceEndSec: null,
        targetStartSec: 0.0,
        targetEndSec: target,
      ),
    ];
  }

  List<DubConformSegmentPlan> _planPerCue({
    required List<_ResolvedWindow> windows,
    required double minRate,
    required double maxRate,
    required int maxChainLength,
    required double toleranceSec,
    required Set<String> warningCodes,
  }) {
    final drafted = <_DraftSegment>[];
    for (final window in windows) {
      drafted.add(
        _draft(
          window: window,
          requiredRate: requiredRateFor(
            sourceDurationSec: window.sourceDurationSec,
            targetDurationSec: window.targetDurationSec,
          ),
          minRate: minRate,
          maxRate: maxRate,
          maxChainLength: maxChainLength,
          warningCodes: warningCodes,
        ),
      );
    }
    if (warningCodes.contains(DubConformWarning.atempoChainTooLongCode)) {
      return const <DubConformSegmentPlan>[];
    }

    // Place cues along the target timeline, end-anchoring a short
    // cue so its sentence end stays on the target end when there is
    // room. A long (clamped) cue is left uncropped and later
    // landings may slip.
    var cursor = windows.first.targetStartSec;
    final segments = <DubConformSegmentPlan>[];
    for (var i = 0; i < drafted.length; i++) {
      final draft = drafted[i];
      final window = windows[i];
      final desiredEnd = window.targetEndSec;
      final desiredStartIfAnchored = canonicalizeDubConformDouble(
        desiredEnd - draft.outputSec,
      );
      var padSec = 0.0;
      var plannedStart = cursor;
      if (desiredStartIfAnchored + dubConformEpsilon >= cursor) {
        padSec = canonicalizeDubConformDouble(desiredStartIfAnchored - cursor);
        if (padSec < 0) padSec = 0.0;
        plannedStart = canonicalizeDubConformDouble(cursor + padSec);
      }
      final plannedEnd = canonicalizeDubConformDouble(
        plannedStart + draft.outputSec,
      );
      if ((plannedEnd - desiredEnd).abs() > toleranceSec) {
        warningCodes.add(DubConformWarning.landingMissedCode);
      }
      segments.add(
        draft.toPlan(
          padSec: padSec,
          plannedStart: plannedStart,
          plannedEnd: plannedEnd,
        ),
      );
      cursor = plannedEnd;
    }
    return segments;
  }

  List<DubConformSegmentPlan> _planGlobalRate({
    required List<_ResolvedWindow> windows,
    required double minRate,
    required double maxRate,
    required int maxChainLength,
    required double toleranceSec,
    required Set<String> warningCodes,
  }) {
    final measured = _sum(windows.map((w) => w.sourceDurationSec));
    final targetDur = _sum(windows.map((w) => w.targetDurationSec));
    final required = requiredRateFor(
      sourceDurationSec: measured,
      targetDurationSec: targetDur,
    );
    // Apply one shared rate to every cue so landings may drift —
    // this is the explicit opt-out of landing-point priority.
    final drafts = <_DraftSegment>[];
    for (final window in windows) {
      drafts.add(
        _draft(
          window: window,
          requiredRate: required,
          minRate: minRate,
          maxRate: maxRate,
          maxChainLength: maxChainLength,
          warningCodes: warningCodes,
        ),
      );
    }
    if (warningCodes.contains(DubConformWarning.atempoChainTooLongCode)) {
      return const <DubConformSegmentPlan>[];
    }
    var cursor = windows.first.targetStartSec;
    final segments = <DubConformSegmentPlan>[];
    for (var i = 0; i < drafts.length; i++) {
      final draft = drafts[i];
      final window = windows[i];
      final plannedStart = cursor;
      final plannedEnd = canonicalizeDubConformDouble(
        plannedStart + draft.outputSec,
      );
      if ((plannedEnd - window.targetEndSec).abs() > toleranceSec) {
        warningCodes.add(DubConformWarning.landingMissedCode);
      }
      segments.add(
        draft.toPlan(
          padSec: 0.0,
          plannedStart: plannedStart,
          plannedEnd: plannedEnd,
        ),
      );
      cursor = plannedEnd;
    }
    return segments;
  }

  _DraftSegment _draft({
    required _ResolvedWindow window,
    required double requiredRate,
    required double minRate,
    required double maxRate,
    required int maxChainLength,
    required Set<String> warningCodes,
  }) {
    var applied = requiredRate;
    var clamped = false;
    if (applied < minRate - dubConformEpsilon) {
      applied = minRate;
      clamped = true;
    } else if (applied > maxRate + dubConformEpsilon) {
      applied = maxRate;
      clamped = true;
    }
    applied = canonicalizeDubConformDouble(applied);
    if (clamped) {
      warningCodes.add(DubConformWarning.rateExceedsLimitsCode);
    }
    List<double> factors;
    try {
      factors = DubConformAtempo.split(applied, maxChainLength: maxChainLength);
    } on ArgumentError {
      warningCodes.add(DubConformWarning.atempoChainTooLongCode);
      factors = const <double>[];
    }
    final output = outputDurationFor(
      sourceDurationSec: window.sourceDurationSec,
      appliedRate: applied,
    );
    final remainder = canonicalizeDubConformDouble(
      output - window.targetDurationSec,
    );
    return _DraftSegment(
      window: window,
      requiredRate: requiredRate,
      appliedRate: applied,
      rateClamped: clamped,
      outputSec: output,
      remainderSec: remainder,
      atempoFactors: factors,
    );
  }

  DubConformPlan _refused({
    required DubConformPreset preset,
    required DubConformInput input,
    required Set<String> warningCodes,
    double measuredDurationSec = 0,
    double targetDurationSec = 0,
  }) {
    final warnings = [
      for (final code in DubConformWarning.canonicalCodeOrder)
        if (warningCodes.contains(code)) _warningFor(code),
    ];
    return DubConformPlan(
      preset: preset,
      input: input,
      canConform: false,
      rateClamped: false,
      requiredRate: 0,
      appliedRate: 0,
      measuredDurationSec: measuredDurationSec,
      targetDurationSec: targetDurationSec,
      expectedOutputDurationSec: 0,
      remainderSec: 0,
      segments: const <DubConformSegmentPlan>[],
      warnings: warnings,
      filter: DubConformFilterSpec.empty,
    );
  }

  static DubConformWarning _warningFor(String code) {
    switch (code) {
      case DubConformWarning.missingMeasuredDurationCode:
        return DubConformWarning.missingMeasuredDuration();
      case DubConformWarning.missingTargetDurationCode:
        return DubConformWarning.missingTargetDuration();
      case DubConformWarning.cueIncompleteCode:
        return DubConformWarning.cueIncomplete();
      case DubConformWarning.rateExceedsLimitsCode:
        return DubConformWarning.rateExceedsLimits();
      case DubConformWarning.landingMissedCode:
        return DubConformWarning.landingMissed();
      case DubConformWarning.alreadyInWindowCode:
        return DubConformWarning.alreadyInWindow();
      case DubConformWarning.atempoChainTooLongCode:
        return DubConformWarning.atempoChainTooLong();
      default:
        throw ArgumentError.value(code, 'code', 'unknown warning');
    }
  }

  static double _sum(Iterable<double> values) {
    var total = 0.0;
    for (final value in values) {
      total += value;
    }
    return canonicalizeDubConformDouble(total);
  }
}

final class _ResolvedWindow {
  const _ResolvedWindow({
    required this.id,
    required this.sourceDurationSec,
    required this.targetDurationSec,
    required this.sourceStartSec,
    required this.sourceEndSec,
    required this.targetStartSec,
    required this.targetEndSec,
  });

  final String id;
  final double sourceDurationSec;
  final double targetDurationSec;
  final double? sourceStartSec;
  final double? sourceEndSec;
  final double targetStartSec;
  final double targetEndSec;
}

final class _DraftSegment {
  const _DraftSegment({
    required this.window,
    required this.requiredRate,
    required this.appliedRate,
    required this.rateClamped,
    required this.outputSec,
    required this.remainderSec,
    required this.atempoFactors,
  });

  final _ResolvedWindow window;
  final double requiredRate;
  final double appliedRate;
  final bool rateClamped;
  final double outputSec;
  final double remainderSec;
  final List<double> atempoFactors;

  DubConformSegmentPlan toPlan({
    required double padSec,
    required double plannedStart,
    required double plannedEnd,
  }) {
    return DubConformSegmentPlan(
      id: window.id,
      sourceDurationSec: window.sourceDurationSec,
      targetDurationSec: window.targetDurationSec,
      requiredRate: requiredRate,
      appliedRate: appliedRate,
      rateClamped: rateClamped,
      expectedOutputDurationSec: outputSec,
      remainderSec: remainderSec,
      padSec: padSec,
      atempoFactors: atempoFactors,
      sourceStartSec: window.sourceStartSec,
      sourceEndSec: window.sourceEndSec,
      targetStartSec: window.targetStartSec,
      targetEndSec: window.targetEndSec,
      plannedStartSec: plannedStart,
      plannedEndSec: plannedEnd,
    );
  }
}
