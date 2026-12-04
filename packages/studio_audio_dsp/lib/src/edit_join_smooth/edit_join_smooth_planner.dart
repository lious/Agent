/// Deterministic editorial edit-join crossfade planner.
/// Web-safe: no dart:io.
library;

import 'edit_join_smooth_filter.dart';
import 'edit_join_smooth_input.dart';
import 'edit_join_smooth_join_plan.dart';
import 'edit_join_smooth_plan.dart';
import 'edit_join_smooth_preset.dart';
import 'edit_join_smooth_preset_id.dart';
import 'edit_join_smooth_units.dart';
import 'edit_join_smooth_warning.dart';

/// Plans a short `acrossfade` (or a hard `concat`) at each
/// already-aligned editorial cut so a hard join does not click,
/// while keeping content on both sides recognizable.
///
/// The planner never mutates its inputs, never reads the clock,
/// never uses a RNG, never imports dart:io, never fills a gap with
/// room tone, and never emits a negative duration. When the
/// requested fade is longer than the available handle to a media
/// edge it shortens the fade and records
/// [EditJoinSmoothWarning.crossfadeShortenedForMediaEdgeCode].
final class EditJoinSmoothPlanner {
  const EditJoinSmoothPlanner();

  /// Plan a join from [input] and an optional preset.
  ///
  /// When [preset] is omitted, [presetId] is resolved from the
  /// catalog (default: [EditJoinSmoothPresetId.jumpCutSoft]).
  EditJoinSmoothPlan plan({
    required EditJoinSmoothInput input,
    EditJoinSmoothPreset? preset,
    EditJoinSmoothPresetId? presetId,
  }) {
    final target =
        preset ??
        EditJoinSmoothPreset.byId(
          presetId ?? EditJoinSmoothPresetId.jumpCutSoft,
        );
    final warningCodes = <String>{};
    var requested = input.requestedCrossfadeSec ?? target.defaultCrossfadeSec;
    final curve = input.fadeCurve ?? target.fadeCurve;

    if (target.reportsHardCutOnly) {
      warningCodes.add(EditJoinSmoothWarning.hardCutNoFadeCode);
      if (input.requestedCrossfadeSec != null &&
          input.requestedCrossfadeSec! > editJoinSmoothEpsilon) {
        warningCodes.add(EditJoinSmoothWarning.requestedCrossfadeIgnoredCode);
      }
      requested = 0.0;
    }

    final requestedSamples = durationToSamples(requested, input.sampleRateHz);
    final joins = <EditJoinSmoothJoinPlan>[];
    var cursor = 0.0;
    var totalFade = 0.0;
    var missingPeak = false;

    for (var i = 0; i < input.joinCount; i++) {
      final incoming = input.segments[i];
      final outgoing = input.segments[i + 1];
      final availableSamples = _minInt(
        durationToSamples(incoming.durationSec, input.sampleRateHz),
        durationToSamples(outgoing.durationSec, input.sampleRateHz),
      );
      var appliedSamples = requestedSamples;
      if (appliedSamples > availableSamples) {
        appliedSamples = availableSamples;
        warningCodes.add(
          EditJoinSmoothWarning.crossfadeShortenedForMediaEdgeCode,
        );
      }
      if (appliedSamples < 0) {
        appliedSamples = 0;
      }
      final applied = samplesToDuration(appliedSamples, input.sampleRateHz);
      final shortened = appliedSamples < requestedSamples;
      final peak = input.measuredSeamPeakAt(i);
      final click = input.measuredSeamClickAt(i);
      if (target.reportsHardCutOnly && peak == null) {
        missingPeak = true;
      }
      final seamTime = canonicalizeEditJoinSmoothDouble(
        cursor + incoming.durationSec - applied,
      );
      joins.add(
        EditJoinSmoothJoinPlan(
          id: 'join$i',
          incomingId: incoming.id,
          outgoingId: outgoing.id,
          incomingDurationSec: incoming.durationSec,
          outgoingDurationSec: outgoing.durationSec,
          requestedCrossfadeSec: requested,
          appliedCrossfadeSec: applied,
          shortened: shortened,
          fadeCurve: curve,
          seamTimeSec: seamTime,
          reportedSeamPeak: peak,
          reportedSeamClick: click,
        ),
      );
      // Outgoing of this join is the incoming of the next; it starts
      // at the seam (beginning of the overlap) on the output timeline.
      cursor = seamTime;
      totalFade += applied;
    }

    if (missingPeak) {
      warningCodes.add(EditJoinSmoothWarning.seamPeakUnmeasuredCode);
    }

    var expected = 0.0;
    for (final segment in input.segments) {
      expected += segment.durationSec;
    }
    expected = canonicalizeEditJoinSmoothDouble(expected - totalFade);
    if (expected < 0) {
      // Defensive: shortening already prevents this.
      expected = 0.0;
    }

    final filter = EditJoinSmoothFilterSpec.compile(input: input, joins: joins);
    return EditJoinSmoothPlan(
      preset: target,
      input: input,
      joins: joins,
      warnings: _warningsInCanonicalOrder(warningCodes),
      filter: filter,
      expectedOutputDurationSec: expected,
    );
  }

  static int _minInt(int a, int b) => a < b ? a : b;

  static List<EditJoinSmoothWarning> _warningsInCanonicalOrder(
    Set<String> codes,
  ) {
    final warnings = <EditJoinSmoothWarning>[];
    for (final code in EditJoinSmoothWarning.canonicalCodeOrder) {
      if (!codes.contains(code)) continue;
      warnings.add(_warningFor(code));
    }
    return warnings;
  }

  static EditJoinSmoothWarning _warningFor(String code) {
    switch (code) {
      case EditJoinSmoothWarning.requestedCrossfadeIgnoredCode:
        return EditJoinSmoothWarning.requestedCrossfadeIgnored();
      case EditJoinSmoothWarning.crossfadeShortenedForMediaEdgeCode:
        return EditJoinSmoothWarning.crossfadeShortenedForMediaEdge();
      case EditJoinSmoothWarning.hardCutNoFadeCode:
        return EditJoinSmoothWarning.hardCutNoFade();
      case EditJoinSmoothWarning.seamPeakUnmeasuredCode:
        return EditJoinSmoothWarning.seamPeakUnmeasured();
      default:
        throw ArgumentError.value(code, 'code', 'unknown warning code');
    }
  }
}
