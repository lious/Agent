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
  final gradesRaw = timeline['clipColorGradesByClipId'];
  Map<String, Map<String, dynamic>>? clipColorGrades;
  if (gradesRaw is Map && gradesRaw.isNotEmpty) {
    final copy = <String, Map<String, dynamic>>{};
    for (final e in gradesRaw.entries) {
      if (e.key is String && e.value is Map) {
        copy[e.key as String] = _deepCopyMap(
          Map<String, dynamic>.from(e.value as Map),
        );
      }
    }
    if (copy.isNotEmpty) {
      clipColorGrades = copy;
    }
  }
  final motionMasksRaw = timeline['clipMotionMasksByClipId'];
  Map<String, Map<String, dynamic>>? clipMotionMasks;
  if (motionMasksRaw is Map && motionMasksRaw.isNotEmpty) {
    final copy = <String, Map<String, dynamic>>{};
    for (final e in motionMasksRaw.entries) {
      if (e.key is String && e.value is Map) {
        copy[e.key as String] = _deepCopyMap(
          Map<String, dynamic>.from(e.value as Map),
        );
      }
    }
    if (copy.isNotEmpty) {
      clipMotionMasks = copy;
    }
  }
  final adjustmentLayersRaw = timeline['clipAdjustmentLayersByClipId'];
  Map<String, Map<String, dynamic>>? clipAdjustmentLayers;
  if (adjustmentLayersRaw is Map && adjustmentLayersRaw.isNotEmpty) {
    final copy = <String, Map<String, dynamic>>{};
    for (final e in adjustmentLayersRaw.entries) {
      if (e.key is String && e.value is Map) {
        copy[e.key as String] = _deepCopyMap(
          Map<String, dynamic>.from(e.value as Map),
        );
      }
    }
    if (copy.isNotEmpty) {
      clipAdjustmentLayers = copy;
    }
  }
  final clipRetimeRaw = timeline['clipRetimeByClipId'];
  Map<String, Map<String, dynamic>>? clipRetime;
  if (clipRetimeRaw is Map && clipRetimeRaw.isNotEmpty) {
    final copy = <String, Map<String, dynamic>>{};
    for (final e in clipRetimeRaw.entries) {
      if (e.key is String && e.value is Map) {
        copy[e.key as String] = _deepCopyMap(
          Map<String, dynamic>.from(e.value as Map),
        );
      }
    }
    if (copy.isNotEmpty) {
      clipRetime = copy;
    }
  }
  final mixerConfigRaw = timeline['programAudioMixerConfig'];
  final Map<String, dynamic>? programAudioMixerConfig =
      mixerConfigRaw is Map && mixerConfigRaw.isNotEmpty
          ? _deepCopyMap(Map<String, dynamic>.from(mixerConfigRaw))
          : null;
  final audioGainCurvesRaw = timeline['clipAudioGainCurvesByClipId'];
  Map<String, Map<String, dynamic>>? clipAudioGainCurves;
  if (audioGainCurvesRaw is Map && audioGainCurvesRaw.isNotEmpty) {
    final copy = <String, Map<String, dynamic>>{};
    for (final e in audioGainCurvesRaw.entries) {
      if (e.key is String && e.value is Map) {
        copy[e.key as String] = _deepCopyMap(
          Map<String, dynamic>.from(e.value as Map),
        );
      }
    }
    if (copy.isNotEmpty) {
      clipAudioGainCurves = copy;
    }
  }
  final burnCaptions = timeline['captionBurnEnabled'] is bool
      ? timeline['captionBurnEnabled'] as bool
      : true;
  final captionMotionRaw = timeline['captionMotionByCaptionId'];
  Map<String, Map<String, dynamic>>? captionMotionByCaptionId;
  if (captionMotionRaw is Map && captionMotionRaw.isNotEmpty) {
    final copy = <String, Map<String, dynamic>>{};
    for (final e in captionMotionRaw.entries) {
      if (e.key is String && e.value is Map) {
        copy[e.key as String] = _deepCopyMap(
          Map<String, dynamic>.from(e.value as Map),
        );
      }
    }
    if (copy.isNotEmpty) captionMotionByCaptionId = copy;
  }
  final captionStylesRaw = timeline['captionStylesByCaptionId'];
  Map<String, Map<String, dynamic>>? captionStylesByCaptionId;
  if (captionStylesRaw is Map && captionStylesRaw.isNotEmpty) {
    final copy = <String, Map<String, dynamic>>{};
    for (final e in captionStylesRaw.entries) {
      if (e.key is String && e.value is Map) {
        copy[e.key as String] = _deepCopyMap(
          Map<String, dynamic>.from(e.value as Map),
        );
      }
    }
    if (copy.isNotEmpty) captionStylesByCaptionId = copy;
  }
  final captionWordsRaw = timeline['captionWordsByCaptionId'];
  Map<String, List<Map<String, dynamic>>>? captionWordsByCaptionId;
  if (captionWordsRaw is Map && captionWordsRaw.isNotEmpty) {
    final copy = <String, List<Map<String, dynamic>>>{};
    for (final e in captionWordsRaw.entries) {
      if (e.key is String && e.value is List) {
        copy[e.key as String] = [
          for (final item in e.value as List)
            if (item is Map) _deepCopyMap(Map<String, dynamic>.from(item)),
        ];
      }
    }
    if (copy.isNotEmpty) captionWordsByCaptionId = copy;
  }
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
    clipColorGradesByClipId: clipColorGrades,
    clipMotionMasksByClipId: clipMotionMasks,
    clipAdjustmentLayersByClipId: clipAdjustmentLayers,
    clipRetimeByClipId: clipRetime,
    programAudioMixerConfig: programAudioMixerConfig,
    clipAudioGainCurvesByClipId: clipAudioGainCurves,
    burnCaptions: burnCaptions,
    captionMotionByCaptionId: captionMotionByCaptionId,
    captionStylesByCaptionId: captionStylesByCaptionId,
    captionWordsByCaptionId: captionWordsByCaptionId,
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

/// Separate-edit list for this export: structural diff between the version
/// fixed for this task ([ExportTimelineClone.taskFixedContent]) and the
/// export-start snapshot ([ExportTimelineClone.exportStartSnapshot]).
///
/// Computed from content, not from caller-provided summaries in
/// `applyExportCloneEdit`: direct mutations of `workingTimeline` are listed
/// once fixed, and edits reverted back to the snapshot are not listed.
/// Working-copy edits made after the task fix are not in this list until
/// [fixExportCloneForTask] fixes a new version. Before any task fix, the
/// working copy is compared.
List<ExportCloneEditRecord> listExportCloneEdits(ExportTimelineClone clone) {
  final compared = clone._taskFixed?.timeline ?? clone.workingTimeline;
  return List.unmodifiable(
    _diffExportCloneContent(clone.exportStartSnapshot, compared),
  );
}

bool _jsonDeepEquals(Object? a, Object? b) {
  if (a is Map && b is Map) {
    if (a.length != b.length) return false;
    for (final key in a.keys) {
      if (!b.containsKey(key) || !_jsonDeepEquals(a[key], b[key])) {
        return false;
      }
    }
    return true;
  }
  if (a is List && b is List) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!_jsonDeepEquals(a[i], b[i])) return false;
    }
    return true;
  }
  return a == b;
}

Map<String, Map> _byId(Object? list) {
  final out = <String, Map>{};
  if (list is! List) return out;
  for (final item in list) {
    if (item is Map && item['id'] is String) {
      out[item['id'] as String] = item;
    }
  }
  return out;
}

List<String> _orderedIds(Object? list) => [
  if (list is List)
    for (final item in list)
      if (item is Map && item['id'] is String) item['id'] as String,
];

/// Track items of an embedded ProjectDocument, keyed by item id.
Map<String, Map> _projectDocumentItems(Object? project) {
  final out = <String, Map>{};
  if (project is! Map) return out;
  final sequences = project['sequences'];
  if (sequences is! List) return out;
  for (final seq in sequences) {
    if (seq is! Map) continue;
    final tracks = seq['tracks'];
    if (tracks is! List) continue;
    for (final track in tracks) {
      if (track is! Map) continue;
      final items = track['items'];
      if (items is! List) continue;
      for (final item in items) {
        if (item is Map && item['id'] is String) {
          out[item['id'] as String] = item;
        }
      }
    }
  }
  return out;
}

/// Track-item ids in document traversal order (sequences → tracks → items).
List<String> _projectDocumentOrderedIds(Object? project) {
  final out = <String>[];
  if (project is! Map) return out;
  final sequences = project['sequences'];
  if (sequences is! List) return out;
  for (final seq in sequences) {
    if (seq is! Map) continue;
    final tracks = seq['tracks'];
    if (tracks is! List) continue;
    for (final track in tracks) {
      if (track is! Map) continue;
      final items = track['items'];
      if (items is! List) continue;
      for (final item in items) {
        if (item is Map && item['id'] is String) {
          out.add(item['id'] as String);
        }
      }
    }
  }
  return out;
}

void _diffSharedIdOrder(
  List<String> startOrder,
  List<String> comparedOrder, {
  required String noun,
  required void Function(String) add,
}) {
  final shared = startOrder.toSet().intersection(comparedOrder.toSet());
  final startShared = [
    for (final id in startOrder)
      if (shared.contains(id)) id,
  ];
  final comparedShared = [
    for (final id in comparedOrder)
      if (shared.contains(id)) id,
  ];
  if (startShared.join('\u0000') != comparedShared.join('\u0000')) {
    add(
      '$noun顺序变化：${startShared.join('、')} → ${comparedShared.join('、')}',
    );
  }
}

/// Copy of [project] with every track's items emptied, to compare the rest.
Object? _projectDocumentWithoutItems(Object? project) {
  if (project is! Map) return project;
  final copy = _deepCopyMap(Map<String, dynamic>.from(project));
  final sequences = copy['sequences'];
  if (sequences is List) {
    for (final seq in sequences) {
      if (seq is! Map) continue;
      final tracks = seq['tracks'];
      if (tracks is! List) continue;
      for (final track in tracks) {
        if (track is Map && track['items'] is List) track['items'] = [];
      }
    }
  }
  return copy;
}

Object? _positionOf(
  Map? flatClip,
  Map? projectItem, {
  required bool preferProjectDocument,
}) {
  if (preferProjectDocument &&
      projectItem != null &&
      projectItem.containsKey('timelineRange')) {
    return projectItem['timelineRange'];
  }
  if (flatClip != null && flatClip.containsKey('startUs')) {
    return {
      'startUs': flatClip['startUs'],
      'durationUs': flatClip['durationUs'],
    };
  }
  if (projectItem != null && projectItem.containsKey('timelineRange')) {
    return projectItem['timelineRange'];
  }
  return null;
}

List<ExportCloneEditRecord> _diffExportCloneContent(
  Map<String, dynamic> start,
  Map<String, dynamic> compared,
) {
  final out = <ExportCloneEditRecord>[];
  void add(String summary) => out.add(ExportCloneEditRecord(summary: summary));

  // Clips: flat `clips` plus embedded projectDocument track items.
  final startFlat = _byId(start['clips']);
  final comparedFlat = _byId(compared['clips']);
  final startDoc = _projectDocumentItems(start['projectDocument']);
  final comparedDoc = _projectDocumentItems(compared['projectDocument']);
  final clipIds = <String>{
    ..._orderedIds(start['clips']),
    ...startDoc.keys,
    ..._orderedIds(compared['clips']),
    ...comparedDoc.keys,
  };
  final removed = <String>[];
  final changed = <String>[];
  final added = <String>[];
  final startHasDoc = start['projectDocument'] is Map;
  final comparedHasDoc = compared['projectDocument'] is Map;
  final useProjectDocument = startHasDoc || comparedHasDoc;
  for (final id in clipIds) {
    final inStart = useProjectDocument
        ? startDoc.containsKey(id)
        : startFlat.containsKey(id);
    final inCompared = useProjectDocument
        ? comparedDoc.containsKey(id)
        : comparedFlat.containsKey(id);
    if (inStart && !inCompared) {
      removed.add(id);
    } else if (!inStart && inCompared) {
      added.add(id);
    } else if (inStart && inCompared) {
      final startItem = useProjectDocument ? startDoc[id] : startFlat[id];
      final comparedItem =
          useProjectDocument ? comparedDoc[id] : comparedFlat[id];
      if (!_jsonDeepEquals(startItem, comparedItem)) {
        changed.add(id);
      }
    }
  }
  if (removed.isNotEmpty) {
    final remainingMoved = clipIds.any((id) {
      if (removed.contains(id)) return false;
      final inStart = startFlat.containsKey(id) || startDoc.containsKey(id);
      final inCompared =
          comparedFlat.containsKey(id) || comparedDoc.containsKey(id);
      if (!inStart || !inCompared) return false;
      return !_jsonDeepEquals(
        _positionOf(
          startFlat[id],
          startDoc[id],
          preferProjectDocument: useProjectDocument,
        ),
        _positionOf(
          comparedFlat[id],
          comparedDoc[id],
          preferProjectDocument: useProjectDocument,
        ),
      );
    });
    for (final id in removed) {
      add(remainingMoved ? '删除片段 $id；其余片段的时间位置有变化' : '删除片段 $id（留空、不前移）');
    }
  }
  for (final id in added) {
    add('新增片段 $id');
  }
  for (final id in changed) {
    add('片段 $id 内容变化');
  }

  // When projectDocument is authoritative for export compose, flat `clips`
  // divergences that do not change the embedded track item must still be
  // listed — but not as a vague「片段 … 内容变化」.
  if (useProjectDocument) {
    final flatIds = <String>{...startFlat.keys, ...comparedFlat.keys};
    for (final id in flatIds) {
      final docInStart = startDoc.containsKey(id);
      final docInCompared = comparedDoc.containsKey(id);
      if (docInStart != docInCompared) continue;
      if (docInStart &&
          docInCompared &&
          !_jsonDeepEquals(startDoc[id], comparedDoc[id])) {
        continue;
      }
      final flatInStart = startFlat.containsKey(id);
      final flatInCompared = comparedFlat.containsKey(id);
      if (flatInStart && !flatInCompared) {
        add('平面 clips 删除片段 $id');
      } else if (!flatInStart && flatInCompared) {
        add('平面 clips 新增片段 $id');
      } else if (flatInStart &&
          flatInCompared &&
          !_jsonDeepEquals(startFlat[id], comparedFlat[id])) {
        add('平面 clips 片段 $id 内容变化');
      }
    }
    _diffSharedIdOrder(
      _orderedIds(start['clips']),
      _orderedIds(compared['clips']),
      noun: '平面 clips 片段',
      add: add,
    );
  } else {
    _diffSharedIdOrder(
      _orderedIds(start['clips']),
      _orderedIds(compared['clips']),
      noun: '片段',
      add: add,
    );
  }

  if (useProjectDocument) {
    _diffSharedIdOrder(
      _projectDocumentOrderedIds(start['projectDocument']),
      _projectDocumentOrderedIds(compared['projectDocument']),
      noun: '片段',
      add: add,
    );
  }

  // Captions: flat `captions`.
  _diffIdentifiedList(
    start['captions'],
    compared['captions'],
    noun: '字幕',
    add: add,
  );

  // Media versions.
  _diffKeyedMap(
    start['mediaVersionsByClipId'],
    compared['mediaVersionsByClipId'],
    noun: '媒体版本',
    add: add,
    showValues: true,
  );

  // Gains.
  _diffKeyedMap(
    start['clipGainsByClipId'],
    compared['clipGainsByClipId'],
    noun: '增益',
    add: add,
    showValues: false,
  );

  if (!_jsonDeepEquals(start['captionFonts'], compared['captionFonts'])) {
    add(
      '字幕字体变化：${jsonEncode(start['captionFonts'])} → '
      '${jsonEncode(compared['captionFonts'])}',
    );
  }

  // Embedded projectDocument content other than track items.
  if (start.containsKey('projectDocument') ||
      compared.containsKey('projectDocument')) {
    _diffProjectDocumentRemainder(
      start['projectDocument'],
      compared['projectDocument'],
      add: add,
    );
  }

  const handled = {
    'clips',
    'captions',
    'mediaVersionsByClipId',
    'clipGainsByClipId',
    'captionFonts',
    'projectDocument',
  };
  final otherKeys = <String>{
    ...start.keys,
    ...compared.keys,
  }.where((k) => !handled.contains(k)).toList()..sort();
  for (final key in otherKeys) {
    if (start.containsKey(key) != compared.containsKey(key) ||
        !_jsonDeepEquals(start[key], compared[key])) {
      add('顶层内容「$key」变化');
    }
  }
  return out;
}


void _diffProjectDocumentRemainder(
  Object? startProject,
  Object? comparedProject, {
  required void Function(String) add,
}) {
  final startCopy = _projectDocumentWithoutItems(startProject);
  final comparedCopy = _projectDocumentWithoutItems(comparedProject);
  if (_jsonDeepEquals(startCopy, comparedCopy)) return;
  if (startCopy is! Map || comparedCopy is! Map) {
    add('工程文档（projectDocument）中轨道片段以外的内容变化');
    return;
  }
  final startMap = Map<String, dynamic>.from(startCopy);
  final comparedMap = Map<String, dynamic>.from(comparedCopy);
  _diffIdentifiedList(
    startMap['captions'],
    comparedMap['captions'],
    noun: '工程文档字幕',
    add: add,
  );
  final keys = <String>{
    ...startMap.keys,
    ...comparedMap.keys,
  }.where((k) => k != 'captions').toList()..sort();
  var named = false;
  // Caption diff may have named the change. Detect by comparing captions only.
  if (!_jsonDeepEquals(startMap['captions'], comparedMap['captions'])) {
    named = true;
  }
  for (final key in keys) {
    if (startMap.containsKey(key) != comparedMap.containsKey(key) ||
        !_jsonDeepEquals(startMap[key], comparedMap[key])) {
      add('工程文档（projectDocument）中「$key」变化（不含轨道片段）');
      named = true;
    }
  }
  if (!named) {
    add('工程文档（projectDocument）中轨道片段以外的内容变化');
  }
}

void _diffIdentifiedList(
  Object? startList,
  Object? comparedList, {
  required String noun,
  required void Function(String) add,
}) {
  final startById = _byId(startList);
  final comparedById = _byId(comparedList);
  final ids = <String>{..._orderedIds(startList), ..._orderedIds(comparedList)};
  for (final id in ids) {
    final inStart = startById.containsKey(id);
    final inCompared = comparedById.containsKey(id);
    if (inStart && !inCompared) {
      add('删除$noun $id');
    } else if (!inStart && inCompared) {
      add('新增$noun $id');
    } else if (!_jsonDeepEquals(startById[id], comparedById[id])) {
      add('$noun $id 内容变化');
    }
  }
  final startIdOrder = _orderedIds(startList);
  final comparedIdOrder = _orderedIds(comparedList);
  final shared = startIdOrder.toSet().intersection(comparedIdOrder.toSet());
  final startSharedOrder = [
    for (final id in startIdOrder)
      if (shared.contains(id)) id,
  ];
  final comparedSharedOrder = [
    for (final id in comparedIdOrder)
      if (shared.contains(id)) id,
  ];
  if (startSharedOrder.join('\u0000') != comparedSharedOrder.join('\u0000')) {
    add(
      '$noun顺序变化：${startSharedOrder.join('、')} → ${comparedSharedOrder.join('、')}',
    );
  }
  // Entries without ids.
  final startNoId = startList is List
      ? startList.where((e) => !(e is Map && e['id'] is String)).toList()
      : startList;
  final comparedNoId = comparedList is List
      ? comparedList.where((e) => !(e is Map && e['id'] is String)).toList()
      : comparedList;
  if (!_jsonDeepEquals(startNoId, comparedNoId)) {
    add('$noun列表变化');
  }
}

void _diffKeyedMap(
  Object? startMap,
  Object? comparedMap, {
  required String noun,
  required void Function(String) add,
  required bool showValues,
}) {
  final a = startMap is Map ? startMap : const {};
  final b = comparedMap is Map ? comparedMap : const {};
  final keys = <String>{
    for (final k in a.keys) k.toString(),
    for (final k in b.keys) k.toString(),
  }.toList()..sort();
  for (final key in keys) {
    final inA = a.containsKey(key);
    final inB = b.containsKey(key);
    if (inA && !inB) {
      add(
        '片段 $key 的$noun已移除'
        '${showValues ? '（导出开始时为 ${jsonEncode(a[key])}）' : ''}',
      );
    } else if (!inA && inB) {
      add(
        '片段 $key 新增$noun'
        '${showValues ? '：${jsonEncode(b[key])}' : ''}',
      );
    } else if (!_jsonDeepEquals(a[key], b[key])) {
      add(
        '片段 $key 的$noun变化'
        '${showValues ? '：${jsonEncode(a[key])} → ${jsonEncode(b[key])}' : ''}',
      );
    }
  }
}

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
