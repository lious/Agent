/// Operation types for the additive NLE algebra.
library;

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';

import 'codes.dart';

enum NleLengthPolicy { ripple, fit }

enum ThreePointMode { insert, replace }

typedef NleIdAllocator = String Function();

sealed class NleOp {
  const NleOp();
}

/// Ripple-insert a source interval at [at] on [targetTrackId].
final class InsertClip extends NleOp {
  InsertClip({
    required this.assetId,
    required this.streamId,
    required this.sourceStart,
    required this.sourceDuration,
    required this.at,
    required this.targetTrackId,
    required this.newClipId,
    this.rippleTrackIds,
    this.name = 'insert',
  }) {
    if (sourceDuration <= Q.of(0) || at < Q.of(0)) {
      throw const StudioException(negativeDuration, 'insert');
    }
  }

  final String assetId, streamId, targetTrackId, newClipId, name;
  final Q sourceStart, sourceDuration, at;
  final List<String>? rippleTrackIds;
}

/// Overwrite [sourceDuration] of media onto [at, at+L) without shifting later clips.
final class OverwriteClip extends NleOp {
  OverwriteClip({
    required this.assetId,
    required this.streamId,
    required this.sourceStart,
    required this.sourceDuration,
    required this.at,
    required this.targetTrackId,
    required this.newClipId,
    this.name = 'overwrite',
  }) {
    if (sourceDuration <= Q.of(0) || at < Q.of(0)) {
      throw const StudioException(negativeDuration, 'overwrite');
    }
  }

  final String assetId, streamId, targetTrackId, newClipId, name;
  final Q sourceStart, sourceDuration, at;
}

/// Resolve three of {sourceIn, sourceOut, timelineIn, timelineOut} into
/// an insert or replace (overwrite) of duration L.
final class ThreePointEdit extends NleOp {
  ThreePointEdit({
    required this.assetId,
    required this.streamId,
    required this.targetTrackId,
    required this.newClipId,
    required this.mode,
    this.sourceIn,
    this.sourceOut,
    this.timelineIn,
    this.timelineOut,
    this.rippleTrackIds,
    this.name = 'three-point',
  });

  final String assetId, streamId, targetTrackId, newClipId, name;
  final ThreePointMode mode;
  final Q? sourceIn, sourceOut, timelineIn, timelineOut;
  final List<String>? rippleTrackIds;
}

/// Lift material in [range] (leave a hole). Later clips do not move.
final class LiftRange extends NleOp {
  LiftRange({required this.range, this.trackIds}) {
    if (range.duration <= Q.of(0) || range.start < Q.of(0)) {
      throw const StudioException(negativeDuration, 'lift');
    }
  }

  final TimeRange range;
  final List<String>? trackIds;
}

/// Extract (ripple-delete) material in [range]. Later clips shift left.
final class ExtractRange extends NleOp {
  ExtractRange({required this.range, this.trackIds}) {
    if (range.duration <= Q.of(0) || range.start < Q.of(0)) {
      throw const StudioException(negativeDuration, 'extract');
    }
  }

  final TimeRange range;
  final List<String>? trackIds;
}

/// Constant-rate stretch. [preservePitch] is refused; varispeed (pitch
/// changes with rate) is the only opened audio policy. This is not an
/// I-007 remapping runtime or V-003 qualification.
final class RateStretch extends NleOp {
  RateStretch({
    required this.clipId,
    required this.rate,
    this.policy = NleLengthPolicy.ripple,
    this.includeLinks = true,
    this.preservePitch = false,
    this.rippleTrackIds,
  }) {
    if (rate <= Q.of(0)) {
      throw const StudioException(rateNotPositive, 'rate');
    }
  }

  final String clipId;
  final Q rate;
  final NleLengthPolicy policy;
  final bool includeLinks;
  final bool preservePitch;
  final List<String>? rippleTrackIds;
}

/// Atomic multi-op transaction. Mid-batch failure rolls back completely.
final class NleBatch extends NleOp {
  NleBatch(List<NleOp> operations)
    : operations = List<NleOp>.unmodifiable(operations) {
    if (operations.any((op) => op is NleBatch)) {
      throw const StudioException(nleBatchAborted, 'nested');
    }
  }

  final List<NleOp> operations;
}

/// Exact compensating inverse: restores the affected document slices.
final class RestoreSlice extends NleOp {
  RestoreSlice({
    required this.sequences,
    required this.transitions,
    required this.linkGroups,
    required this.effects,
    required this.captions,
    required this.markers,
  });

  final Object sequences, transitions, linkGroups, effects, captions, markers;
}

/// Ripple-trim [clipId] on an in or out edge, then shift later clips on
/// the home track and any explicit / sync-locked ripple tracks.
///
/// [delta] follows the admitted document convention: on `out`, a positive
/// value lengthens the tail; on `in`, the timeline start is pinned, so a
/// positive value shortens the head (source in moves later).
final class RippleTrimOp extends NleOp {
  RippleTrimOp({
    required this.clipId,
    required this.edge,
    required this.delta,
    this.rippleTrackIds,
    this.includeLinks = true,
  }) {
    if (edge != 'in' && edge != 'out') {
      throw const StudioException(invalidEdge, 'ripple-trim');
    }
  }

  final String clipId, edge;
  final Q delta;
  final List<String>? rippleTrackIds;
  final bool includeLinks;
}

/// Roll the shared cut of two adjacent clips: the left out-point and the
/// right in-point move together by [delta] (positive = cut moves later).
final class RollEditOp extends NleOp {
  const RollEditOp({
    required this.leftId,
    required this.rightId,
    required this.delta,
    this.includeLinks = true,
  });

  final String leftId, rightId;
  final Q delta;

  /// When true (default), linked audio/video partners roll together.
  final bool includeLinks;
}

/// Keep [clipId]'s timeline position and duration, slide its source window
/// by [sourceDelta] (positive = later source).
final class SlipClipOp extends NleOp {
  const SlipClipOp({
    required this.clipId,
    required this.sourceDelta,
    this.includeLinks = true,
  });

  final String clipId;
  final Q sourceDelta;

  /// When true (default), linked audio/video partners slip together.
  final bool includeLinks;
}

/// Slide [clipId] between adjacent [leftId] and [rightId]. Positive [delta]
/// moves the clip later, extending the left out-point and shortening the
/// right in-point.
final class SlideClipOp extends NleOp {
  const SlideClipOp({
    required this.leftId,
    required this.clipId,
    required this.rightId,
    required this.delta,
    this.includeLinks = true,
  });

  final String leftId, clipId, rightId;
  final Q delta;

  /// When true (default), linked audio/video partners slide together.
  final bool includeLinks;
}

/// Unlink a linked audio/video group. Clips remain on their tracks.
final class DetachAudioOp extends NleOp {
  DetachAudioOp({this.groupId, this.clipId}) {
    if ((groupId == null || groupId!.isEmpty) &&
        (clipId == null || clipId!.isEmpty)) {
      throw const StudioException(linkGroupNotFound, 'detach');
    }
  }

  final String? groupId, clipId;
}

/// Re-associate a video clip and an audio clip into a link group.
final class RelinkAudioOp extends NleOp {
  const RelinkAudioOp({
    required this.videoClipId,
    required this.audioClipId,
    this.newGroupId,
  });

  final String videoClipId, audioClipId;
  final String? newGroupId;
}

/// Offset one edge of a linked audio/video pair independently, forming a
/// J-cut (audio in earlier) or L-cut (audio out later). [target] is
/// `audio` or `video` and names which clip's [edge] (`in` or `out`) moves.
final class SplitEditJLCutOp extends NleOp {
  SplitEditJLCutOp({
    required this.videoClipId,
    required this.audioClipId,
    required this.edge,
    required this.delta,
    this.target = 'audio',
  }) {
    if (edge != 'in' && edge != 'out') {
      throw const StudioException(invalidEdge, 'jl-cut');
    }
    if (target != 'audio' && target != 'video') {
      throw const StudioException(jlCutTargetInvalid, 'jl-cut');
    }
  }

  final String videoClipId, audioClipId, edge, target;
  final Q delta;
}

/// Pack [clipIds] into a nested compound sequence and replace them with
/// nest clip(s) on the parent track(s).
final class CreateCompoundClipOp extends NleOp {
  CreateCompoundClipOp({
    required List<String> clipIds,
    required this.newSequenceId,
    this.name = 'compound',
  }) : clipIds = List<String>.unmodifiable(clipIds) {
    if (this.clipIds.isEmpty) {
      throw const StudioException(compoundEmpty, 'create');
    }
  }

  final List<String> clipIds;
  final String newSequenceId, name;
}

/// Expand a compound/nest clip (and sibling nest clips of the same child
/// sequence on the same parent) back into the original media clips.
final class DecomposeCompoundClipOp extends NleOp {
  const DecomposeCompoundClipOp({
    required this.clipId,
    this.onlySelected = false,
  });

  final String clipId;
  final bool onlySelected;
}
