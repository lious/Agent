import 'dart:convert';

import 'clip_gain.dart';
import 'program_compositor_contract.dart';

Map<String, dynamic> _deepCopyMap(Map<String, dynamic> source) =>
    Map<String, dynamic>.from(jsonDecode(jsonEncode(source)) as Map);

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

  NormalizedTimelineSnapshot toNormalizedTimelineSnapshot() {
    final gainsRaw =
        (workingTimeline['clipGainsByClipId'] as Map?) ?? const {};
    final gains = <String, OfficialClipGain>{
      for (final e in gainsRaw.entries)
        e.key as String: OfficialClipGain(
          staticDb: ((e.value as Map)['staticDb'] as num?)?.toDouble() ?? 0,
        ),
    };
    return NormalizedTimelineSnapshot(
      mediaVersionsByClipId: Map<String, String>.from(
        (workingTimeline['mediaVersionsByClipId'] as Map).map(
          (k, v) => MapEntry(k as String, v as String),
        ),
      ),
      captionEntries: [
        for (final c in (workingTimeline['captions'] as List))
          Map<String, dynamic>.from(c as Map),
      ],
      captionFonts: [
        for (final f in (workingTimeline['captionFonts'] as List)) f as String,
      ],
      clipGainsByClipId: gains,
      includeEmbeddedAudioInProgramAudio:
          workingTimeline['includeEmbeddedAudioInProgramAudio'] == true,
    );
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
    },
    summary: 'remove specified paid clips leaving gaps',
  );
}
