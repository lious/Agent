/// Per-cut editorial join decision. Web-safe: no dart:io.
library;

import 'edit_join_smooth_fade_curve.dart';
import 'edit_join_smooth_units.dart';

/// The planned overlap at one already-aligned cut, including the
/// requested versus applied duration, whether the fade was shortened
/// to fit a media edge, the output-timeline seam time, and any
/// already-measured seam peak / click.
final class EditJoinSmoothJoinPlan {
  EditJoinSmoothJoinPlan({
    required this.id,
    required this.incomingId,
    required this.outgoingId,
    required double incomingDurationSec,
    required double outgoingDurationSec,
    required double requestedCrossfadeSec,
    required double appliedCrossfadeSec,
    required this.shortened,
    required this.fadeCurve,
    required double seamTimeSec,
    double? reportedSeamPeak,
    double? reportedSeamClick,
  }) : incomingDurationSec = canonicalizeEditJoinSmoothDouble(
         incomingDurationSec,
       ),
       outgoingDurationSec = canonicalizeEditJoinSmoothDouble(
         outgoingDurationSec,
       ),
       requestedCrossfadeSec = canonicalizeEditJoinSmoothDouble(
         requestedCrossfadeSec,
       ),
       appliedCrossfadeSec = canonicalizeEditJoinSmoothDouble(
         appliedCrossfadeSec,
       ),
       seamTimeSec = canonicalizeEditJoinSmoothDouble(seamTimeSec),
       reportedSeamPeak = reportedSeamPeak == null
           ? null
           : canonicalizeEditJoinSmoothDouble(reportedSeamPeak),
       reportedSeamClick = reportedSeamClick == null
           ? null
           : canonicalizeEditJoinSmoothDouble(reportedSeamClick) {
    _validate();
  }

  static const jsonKeys = <String>[
    'id',
    'incomingId',
    'outgoingId',
    'incomingDurationSec',
    'outgoingDurationSec',
    'requestedCrossfadeSec',
    'appliedCrossfadeSec',
    'shortened',
    'fadeApplied',
    'fadeCurve',
    'ffmpegCurve',
    'seamTimeSec',
    'reportedSeamPeak',
    'reportedSeamClick',
  ];

  final String id;
  final String incomingId;
  final String outgoingId;
  final double incomingDurationSec;
  final double outgoingDurationSec;
  final double requestedCrossfadeSec;
  final double appliedCrossfadeSec;
  final bool shortened;
  final EditJoinSmoothFadeCurve fadeCurve;

  /// Start of this overlap (or the hard-cut instant) on the output
  /// timeline, in seconds.
  final double seamTimeSec;

  final double? reportedSeamPeak;
  final double? reportedSeamClick;

  /// True when a non-zero fade will be applied at this cut.
  bool get fadeApplied => appliedCrossfadeSec > editJoinSmoothEpsilon;

  /// FFmpeg 7.1.5 curve name, or an empty string when no fade is
  /// applied (hard cut / shortened to zero).
  String get ffmpegCurve => fadeApplied ? fadeCurve.ffmpegName : '';

  void _validate() {
    requireNonEmpty(id, 'id');
    requireNonEmpty(incomingId, 'incomingId');
    requireNonEmpty(outgoingId, 'outgoingId');
    requireInRange(
      incomingDurationSec,
      'incomingDurationSec',
      editJoinSmoothEpsilon,
      editJoinSmoothTimeMax,
    );
    requireInRange(
      outgoingDurationSec,
      'outgoingDurationSec',
      editJoinSmoothEpsilon,
      editJoinSmoothTimeMax,
    );
    requireInRange(
      requestedCrossfadeSec,
      'requestedCrossfadeSec',
      editJoinSmoothCrossfadeAbsMin,
      editJoinSmoothCrossfadeAbsMax,
    );
    requireInRange(
      appliedCrossfadeSec,
      'appliedCrossfadeSec',
      editJoinSmoothCrossfadeAbsMin,
      editJoinSmoothCrossfadeAbsMax,
    );
    if (appliedCrossfadeSec < 0) {
      throw ArgumentError.value(
        appliedCrossfadeSec,
        'appliedCrossfadeSec',
        'must not be negative',
      );
    }
    final available = incomingDurationSec < outgoingDurationSec
        ? incomingDurationSec
        : outgoingDurationSec;
    if (appliedCrossfadeSec - available > editJoinSmoothEpsilon) {
      throw ArgumentError.value(
        appliedCrossfadeSec,
        'appliedCrossfadeSec',
        'must be <= min(incoming, outgoing) duration',
      );
    }
    requireInRange(
      seamTimeSec,
      'seamTimeSec',
      editJoinSmoothTimeMin,
      editJoinSmoothTimeMax,
    );
    final peak = reportedSeamPeak;
    if (peak != null) {
      requireInRange(
        peak,
        'reportedSeamPeak',
        editJoinSmoothPeakAbsMin,
        editJoinSmoothPeakAbsMax,
      );
    }
    final click = reportedSeamClick;
    if (click != null) {
      requireInRange(
        click,
        'reportedSeamClick',
        editJoinSmoothPeakAbsMin,
        editJoinSmoothPeakAbsMax,
      );
    }
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'incomingId': incomingId,
    'outgoingId': outgoingId,
    'incomingDurationSec': incomingDurationSec,
    'outgoingDurationSec': outgoingDurationSec,
    'requestedCrossfadeSec': requestedCrossfadeSec,
    'appliedCrossfadeSec': appliedCrossfadeSec,
    'shortened': shortened,
    'fadeApplied': fadeApplied,
    'fadeCurve': fadeCurve.id,
    'ffmpegCurve': ffmpegCurve,
    'seamTimeSec': seamTimeSec,
    'reportedSeamPeak': reportedSeamPeak,
    'reportedSeamClick': reportedSeamClick,
  };

  String toCanonicalJson() => encodeCanonicalFxJson(toJson());

  static EditJoinSmoothJoinPlan fromJson(Map<String, Object?> json) {
    final plan = EditJoinSmoothJoinPlan(
      id: requireJsonStringArg(json, 'id'),
      incomingId: requireJsonStringArg(json, 'incomingId'),
      outgoingId: requireJsonStringArg(json, 'outgoingId'),
      incomingDurationSec: requireJsonFiniteArg(json, 'incomingDurationSec'),
      outgoingDurationSec: requireJsonFiniteArg(json, 'outgoingDurationSec'),
      requestedCrossfadeSec: requireJsonFiniteArg(
        json,
        'requestedCrossfadeSec',
      ),
      appliedCrossfadeSec: requireJsonFiniteArg(json, 'appliedCrossfadeSec'),
      shortened: requireJsonBoolArg(json, 'shortened'),
      fadeCurve: EditJoinSmoothFadeCurve.fromId(
        requireJsonStringArg(json, 'fadeCurve'),
      ),
      seamTimeSec: requireJsonFiniteArg(json, 'seamTimeSec'),
      reportedSeamPeak: optionalJsonFiniteArg(json, 'reportedSeamPeak'),
      reportedSeamClick: optionalJsonFiniteArg(json, 'reportedSeamClick'),
    );
    final fadeApplied = requireJsonBoolArg(json, 'fadeApplied');
    if (fadeApplied != plan.fadeApplied) {
      throw ArgumentError.value(
        fadeApplied,
        'fadeApplied',
        'must match computed value ${plan.fadeApplied}',
      );
    }
    final ffmpegCurve = requireJsonStringArg(json, 'ffmpegCurve');
    if (ffmpegCurve != plan.ffmpegCurve) {
      throw ArgumentError.value(
        ffmpegCurve,
        'ffmpegCurve',
        'must match computed value ${plan.ffmpegCurve}',
      );
    }
    return plan;
  }

  @override
  bool operator ==(Object other) {
    return other is EditJoinSmoothJoinPlan &&
        other.id == id &&
        other.incomingId == incomingId &&
        other.outgoingId == outgoingId &&
        other.incomingDurationSec == incomingDurationSec &&
        other.outgoingDurationSec == outgoingDurationSec &&
        other.requestedCrossfadeSec == requestedCrossfadeSec &&
        other.appliedCrossfadeSec == appliedCrossfadeSec &&
        other.shortened == shortened &&
        other.fadeCurve == fadeCurve &&
        other.seamTimeSec == seamTimeSec &&
        other.reportedSeamPeak == reportedSeamPeak &&
        other.reportedSeamClick == reportedSeamClick;
  }

  @override
  int get hashCode => Object.hash(
    id,
    incomingId,
    outgoingId,
    incomingDurationSec,
    outgoingDurationSec,
    requestedCrossfadeSec,
    appliedCrossfadeSec,
    shortened,
    fadeCurve,
    seamTimeSec,
    reportedSeamPeak,
    reportedSeamClick,
  );
}
