import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';

import 'collab_target.dart';

enum CollabActorKind { editor, worker }

/// What a proposal intends to do. Materialization against the current
/// document happens at apply/rebase time so upserts compose without becoming
/// a CRDT or a last-writer-wins overwrite.
sealed class CollabIntent {
  const CollabIntent();

  List<CollabTarget> get writeSet;
  List<CollabTarget> get readSet;
  bool get isAutomaticWriteback => false;
  Map<String, Object?> toJson();
  EditOperation materialize(ProjectDocument current);
}

final class ApplyOperationIntent extends CollabIntent {
  ApplyOperationIntent(
    this.operation, {
    List<CollabTarget>? writeSet,
    List<CollabTarget>? readSet,
  }) : writeSet = List.unmodifiable(writeSet ?? writeSetOf(operation)),
       readSet = List.unmodifiable(readSet ?? writeSetOf(operation));

  final EditOperation operation;

  @override
  final List<CollabTarget> writeSet;

  @override
  final List<CollabTarget> readSet;

  @override
  EditOperation materialize(ProjectDocument current) => operation;

  @override
  Map<String, Object?> toJson() => {
    'kind': 'applyOperation',
    'operation': operation.toJson(),
    'writeSet': [for (final t in writeSet) t.toJson()],
    'readSet': [for (final t in readSet) t.toJson()],
  };
}

final class UpsertCaptionsIntent extends CollabIntent {
  UpsertCaptionsIntent(List<CaptionCue> cues, {this.automatic = false})
    : cues = List.unmodifiable(List<CaptionCue>.from(cues)) {
    if (this.cues.isEmpty) {
      throw const StudioException('EMPTY_SELECTION');
    }
  }

  final List<CaptionCue> cues;
  final bool automatic;

  @override
  bool get isAutomaticWriteback => automatic;

  @override
  List<CollabTarget> get writeSet => [
    for (final cue in cues)
      automatic
          ? CollabTarget.aiWriteback(id: cue.id, range: cue.range)
          : CollabTarget.caption(cue.id, range: cue.range),
  ];

  @override
  List<CollabTarget> get readSet => writeSet;

  @override
  EditOperation materialize(ProjectDocument current) {
    final byId = {for (final cue in captionsOf(current)) cue.id: cue};
    for (final cue in cues) {
      byId[cue.id] = cue;
    }
    return SetCaptions(
      CaptionStore(byId.values.toList()),
      automatic: automatic,
    );
  }

  @override
  Map<String, Object?> toJson() => {
    'kind': 'upsertCaptions',
    'automatic': automatic,
    'cues': [for (final cue in cues) cue.toProjectJson('pending')],
  };
}

final class UpsertMarkersIntent extends CollabIntent {
  UpsertMarkersIntent(List<TimelineMarker> markers)
    : markers = List.unmodifiable(List<TimelineMarker>.from(markers)) {
    if (this.markers.isEmpty) {
      throw const StudioException('EMPTY_SELECTION');
    }
  }

  final List<TimelineMarker> markers;

  @override
  List<CollabTarget> get writeSet => [
    for (final marker in markers)
      CollabTarget.marker(
        marker.id,
        range: marker.duration > Q.of(0)
            ? TimeRange(marker.time, marker.duration)
            : null,
      ),
  ];

  @override
  List<CollabTarget> get readSet => writeSet;

  @override
  EditOperation materialize(ProjectDocument current) {
    final byId = {for (final marker in markersOf(current)) marker.id: marker};
    for (final marker in markers) {
      byId[marker.id] = marker;
    }
    return SetMarkers(MarkerStore(byId.values.toList()));
  }

  @override
  Map<String, Object?> toJson() => {
    'kind': 'upsertMarkers',
    'markers': [for (final marker in markers) marker.toJson()],
  };
}

final class RenameTitleIntent extends CollabIntent {
  const RenameTitleIntent(this.title);
  final String title;

  @override
  List<CollabTarget> get writeSet => [CollabTarget.projectTitle()];

  @override
  List<CollabTarget> get readSet => [CollabTarget.projectTitle()];

  @override
  EditOperation materialize(ProjectDocument current) => RenameProject(title);

  @override
  Map<String, Object?> toJson() => {'kind': 'renameTitle', 'title': title};
}

List<CaptionCue> captionsOf(ProjectDocument project) {
  final raw = project.toJson()['captions'];
  if (raw is! List) return const [];
  return [
    for (final item in raw)
      CaptionCue.fromProjectJson(Map<String, dynamic>.from(item as Map)),
  ];
}

List<TimelineMarker> markersOf(ProjectDocument project) {
  final raw = project.toJson()['markers'];
  if (raw is! List) return const [];
  return [
    for (final item in raw)
      TimelineMarker.fromJson(Map<String, dynamic>.from(item as Map)),
  ];
}

/// Conservative write-set extraction for official [EditOperation] values.
/// Unknown operations occupy the document-wide target so they cannot silently
/// interleave with other proposals.
List<CollabTarget> writeSetOf(EditOperation operation) {
  switch (operation) {
    case RenameProject():
      return [CollabTarget.projectTitle()];
    case SetCaptions(:final cues, :final automatic):
      return [
        CollabTarget.captionsCollection(),
        for (final cue in cues)
          automatic
              ? CollabTarget.aiWriteback(id: cue.id, range: cue.range)
              : CollabTarget.caption(cue.id, range: cue.range),
      ];
    case SetMarkers(:final markers):
      return [
        CollabTarget.markersCollection(),
        for (final marker in markers)
          CollabTarget.marker(
            marker.id,
            range: marker.duration > Q.of(0)
                ? TimeRange(marker.time, marker.duration)
                : null,
          ),
      ];
    case MoveClip(:final clipId):
    case SplitClip(:final clipId):
    case DeleteClip(:final clipId):
    case TrimClip(:final clipId):
    case SlipClip(:final clipId):
      return [CollabTarget.clip(clipId)];
    case SetClipOpacity(:final clipId):
      return [CollabTarget.parameter(clipId, 'opacity')];
    case SetClipTransform(:final clipId):
      return [CollabTarget.parameter(clipId, 'transform')];
    case SetClipCrop(:final clipId):
      return [CollabTarget.parameter(clipId, 'crop')];
    case SetClipColorBasic(:final clipId):
      return [CollabTarget.parameter(clipId, 'colorBasic')];
    case SetMasterAudio():
      return [CollabTarget.audioBus('bus-master')];
    case SetDissolve(:final leftClipId, :final rightClipId):
    case SetLumaWipe(:final leftClipId, :final rightClipId):
      return [CollabTarget.clip(leftClipId), CollabTarget.clip(rightClipId)];
    case RollCut(:final leftId, :final rightId):
      return [CollabTarget.clip(leftId), CollabTarget.clip(rightId)];
    case SlideClip(:final leftId, :final clipId, :final rightId):
      return [
        CollabTarget.clip(leftId),
        CollabTarget.clip(clipId),
        CollabTarget.clip(rightId),
      ];
    default:
      return [CollabTarget.documentWide()];
  }
}

/// Reconstruct an intent from a proposal body. Sync bridge currently pushes
/// title renames from the collab panel; other kinds stay host-ledger-local.
CollabIntent collabIntentFromJson(Map<String, dynamic> json) {
  final kind = json['kind'] as String?;
  if (kind == 'renameTitle') {
    return RenameTitleIntent(json['title'] as String? ?? '');
  }
  throw const StudioException('COLLAB_INTENT_UNSUPPORTED');
}

