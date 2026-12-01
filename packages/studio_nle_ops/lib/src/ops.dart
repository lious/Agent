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
