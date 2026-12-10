import 'dart:convert';

import 'audio_bus.dart';
import 'clip_gain.dart';
import 'program_compositor_contract.dart';
import 'time.dart';

Map<String, dynamic> _deepCopyMap(Map<String, dynamic> source) =>
    Map<String, dynamic>.from(jsonDecode(jsonEncode(source)) as Map);

OfficialClipGain _parseOfficialClipGain(Map raw) {
  final staticDb = (raw['staticDb'] as num?)?.toDouble() ?? 0;
  final automationRaw = raw['automation'];
  if (automationRaw is! Map) {
    return OfficialClipGain(staticDb: staticDb);
  }
  final pointsRaw = automationRaw['points'];
  if (pointsRaw is! List || pointsRaw.isEmpty) {
    return OfficialClipGain(staticDb: staticDb);
  }
  return OfficialClipGain(
    staticDb: staticDb,
    automation: GainEnvelope([
      for (final p in pointsRaw)
        GainPoint(
          Q.fromJson(Map<String, dynamic>.from((p as Map)['time'] as Map)),
          (p['db'] as num).toDouble(),
          interpolation: p['interpolation'] == 'hold'
              ? GainInterpolation.hold
              : GainInterpolation.linear,
        ),
    ]),
  );
}

NormalizedTimelineSnapshot _snapshotFromTimeline(Map<String, dynamic> timeline) {
  final gainsRaw = (timeline['clipGainsByClipId'] as Map?) ?? const {};
  final gains = <String, OfficialClipGain>{
    for (final e in gainsRaw.entries)
      e.key as String: _parseOfficialClipGain(e.value as Map),
  };
  return NormalizedTimelineSnapshot(
    mediaVersionsByClipId: Map<String, String>.from(
      (timeline['mediaVersionsByClipId'] as Map).map(
        (k, v) => MapEntry(k as String, v as String),
      ),
    ),
    captionEntries: [
      for (final c in (timeline['captions'] as List))
        Map<String, dynamic>.from(c as Map),
    ],
    captionFonts: [
      for (final f in (timeline['captionFonts'] as List)) f as String,
    ],
    clipGainsByClipId: gains,
    includeEmbeddedAudioInProgramAudio:
        timeline['includeEmbeddedAudioInProgramAudio'] == true,
  );
}

/// Independent export-clone timeline data. Not a view onto the editing project.
final class ExportTimelineClone {
  ExportTimelineClone._({
    required Map<String, dynamic> exportStartSnapshot,
    required Map<String, dynamic> workingTimeline,
  })  : exportStartSnapshot = Map.unmodifiable(exportStartSnapshot),
        workingTimeline = workingTimeline,
        _editRecords = <ExportCloneEditRecord>[];

  /// Frozen copy of timeline content at export start.
  final Map<String, dynamic> exportStartSnapshot;

  /// Mutable independent working copy. Edits here never touch the project map
  /// that was passed to [createExportTimelineClone].
  final Map<String, dynamic> workingTimeline;

  final List<ExportCloneEditRecord> _editRecords;

  ExportTaskFixedContent? _taskFixed;

  ExportTaskFixedContent? get taskFixedContent => _taskFixed;

  ExportClonePresentationHints get presentationHints =>
      ExportClonePresentationHints(
        marksAsExportClone: true,
        inProgressExportUsesTaskFixedContent: _taskFixed != null,
      );

  /// Snapshot for this export's compositor input.
  ///
  /// When a task has fixed content, the snapshot comes from [taskFixedContent],
  /// not from later edits to [workingTimeline].
  NormalizedTimelineSnapshot toNormalizedTimelineSnapshot() {
    final source = _taskFixed?.timeline ?? workingTimeline;
    return _snapshotFromTimeline(Map<String, dynamic>.from(source));
  }
}

/// Content fixed when an export task starts using the clone.
final class ExportTaskFixedContent {
  ExportTaskFixedContent(Map<String, dynamic> timeline)
      : timeline = Map.unmodifiable(_deepCopyMap(timeline));

  final Map<String, dynamic> timeline;
}

/// One recorded separate edit on the export clone.
final class ExportCloneEditRecord {
  const ExportCloneEditRecord({required this.summary});
  final String summary;
}

/// Presentation data for clone-editing UI. Not a control or button name.
final class ExportClonePresentationHints {
  const ExportClonePresentationHints({
    required this.marksAsExportClone,
    required this.inProgressExportUsesTaskFixedContent,
  });

  /// The surface should mark that the user is editing the export clone.
  final bool marksAsExportClone;

  /// When true, an in-progress export uses the task-fixed content, not the
  /// working clone the user may still be editing.
  final bool inProgressExportUsesTaskFixedContent;
}

/// Deep-copy project timeline data into an independent export clone.
ExportTimelineClone createExportTimelineClone({
  required Map<String, dynamic> projectTimeline,
}) {
  final start = _deepCopyMap(projectTimeline);
  return ExportTimelineClone._(
    exportStartSnapshot: start,
    workingTimeline: _deepCopyMap(projectTimeline),
  );
}

/// Apply an edit that mutates only the clone working timeline.
void applyExportCloneEdit(
  ExportTimelineClone clone,
  void Function(Map<String, dynamic> timeline) edit, {
  required String summary,
}) {
  edit(clone.workingTimeline);
  clone._editRecords.add(ExportCloneEditRecord(summary: summary));
}

/// Freeze the clone content used by the current export task.
ExportTaskFixedContent fixExportCloneForTask(ExportTimelineClone clone) {
  final fixed = ExportTaskFixedContent(clone.workingTimeline);
  clone._taskFixed = fixed;
  return fixed;
}

/// Separate-edit list recorded on the clone (fixed version vs export start).
List<ExportCloneEditRecord> listExportCloneEdits(ExportTimelineClone clone) =>
    List.unmodifiable(clone._editRecords);


/// When the clone timeline embeds a ProjectDocument JSON, remove the same
/// clip ids from track items and leave gaps (do not shift remaining ranges).
/// No-op when [timeline] has no projectDocument map.
void _removeClipIdsFromEmbeddedProjectDocument(
  Map<String, dynamic> timeline, {
  required Set<String> clipIds,
}) {
  final raw = timeline['projectDocument'];
  if (raw is! Map) return;
  final project = _deepCopyMap(Map<String, dynamic>.from(raw));
  final sequences = project['sequences'];
  if (sequences is List) {
    for (final seq in sequences) {
      if (seq is! Map) continue;
      final tracks = seq['tracks'];
      if (tracks is! List) continue;
      for (final track in tracks) {
        if (track is! Map) continue;
        final items = track['items'];
        if (items is! List) continue;
        track['items'] = [
          for (final item in items)
            if (item is Map && !clipIds.contains(item['id']))
              Map<String, dynamic>.from(item),
        ];
      }
    }
  }
  // Captions stay; callers that need pre-delete timelineRange already copied
  // the flat timeline captions. Keep projectDocument captions as they were
  // immediately before this delete (deep copy above preserves them).
  timeline['projectDocument'] = project;
}

/// Remove specified paid clips, leave gaps (do not pull later clips forward).
/// Anchored non-paid captions keep the timelineRange they had on this clone
/// immediately before the delete.
void removeSpecifiedPaidClipsLeavingGaps(
  ExportTimelineClone clone, {
  required Set<String> paidClipIds,
}) {
  applyExportCloneEdit(
    clone,
    (timeline) {
      final captionsBefore = [
        for (final c in (timeline['captions'] as List))
          _deepCopyMap(Map<String, dynamic>.from(c as Map)),
      ];
      final clips = (timeline['clips'] as List).cast<Map>().toList();
      timeline['clips'] = [
        for (final c in clips)
          if (!paidClipIds.contains(c['id']))
            Map<String, dynamic>.from(c),
      ];
      // Keep caption timelineRange from before delete; do not shift.
      timeline['captions'] = captionsBefore;
      // Drop media versions for removed clips only.
      final versions = Map<String, dynamic>.from(
        timeline['mediaVersionsByClipId'] as Map,
      );
      for (final id in paidClipIds) {
        versions.remove(id);
      }
      timeline['mediaVersionsByClipId'] = versions;
      // Keep embedded ProjectDocument in sync with the working-copy clip list.
      // Export compose reads projectDocument from the task-fixed clone.
      _removeClipIdsFromEmbeddedProjectDocument(
        timeline,
        clipIds: paidClipIds,
      );
    },
    summary: 'remove specified paid clips leaving gaps',
  );
}
