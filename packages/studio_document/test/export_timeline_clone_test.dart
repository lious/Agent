import 'package:studio_document/audio_bus.dart';
import 'package:studio_document/export_timeline_clone.dart';
import 'package:studio_document/program_compositor_contract.dart';
import 'package:test/test.dart';

Map<String, dynamic> _timeline({
  List<Map<String, dynamic>>? clips,
  List<Map<String, dynamic>>? captions,
  String mediaRev = 'rev-a',
}) {
  return {
    'clips': clips ??
        [
          {
            'id': 'c1',
            'startUs': 0,
            'durationUs': 1_000_000,
            'paid': false,
          },
          {
            'id': 'c2',
            'startUs': 1_000_000,
            'durationUs': 1_000_000,
            'paid': true,
          },
          {
            'id': 'c3',
            'startUs': 2_000_000,
            'durationUs': 1_000_000,
            'paid': false,
          },
        ],
    'captions': captions ??
        [
          {
            'id': 'cap-anchor',
            'anchorClipId': 'c2',
            'paid': false,
            'timelineRange': {
              'start': {'n': 1, 'd': 1},
              'duration': {'n': 1, 'd': 2},
            },
          },
        ],
    'mediaVersionsByClipId': {
      'c1': mediaRev,
      'c2': mediaRev,
      'c3': mediaRev,
    },
    'captionFonts': ['NotoSans'],
    'clipGainsByClipId': {
      'a1': {'staticDb': -3.0},
    },
    'includeEmbeddedAudioInProgramAudio': false,
    'limiterChoice': {'enabled': false},
  };
}


Map<String, dynamic> _projectDocumentWithClips(List<String> clipIds) {
  return {
    'projectId': 'clone-project',
    'sequences': [
      {
        'id': 'sequence-main',
        'tracks': [
          {
            'id': 'track-v1',
            'kind': 'video',
            'items': [
              for (var i = 0; i < clipIds.length; i++)
                {
                  'id': clipIds[i],
                  'timelineRange': {
                    'start': {'n': '$i', 'd': 1},
                    'duration': {'n': '1', 'd': 1},
                  },
                },
            ],
          },
        ],
      },
    ],
    'captions': [
      {
        'id': 'cap-anchor',
        'anchorClipId': 'c2',
        'timelineRange': {
          'start': {'n': 1, 'd': 1},
          'duration': {'n': 1, 'd': 2},
        },
      },
    ],
  };
}


List<Map> _trackItems(Map projectDocument) {
  final sequences = projectDocument['sequences'] as List;
  final tracks = (sequences.first as Map)['tracks'] as List;
  return ((tracks.first as Map)['items'] as List).cast<Map>();
}

void main() {
  separateEditListTests();
  test('createExportTimelineClone deep-copies so later project edits do not change the clone',
      () {
    final project = _timeline();
    final clone = createExportTimelineClone(projectTimeline: project);

    project['mediaVersionsByClipId']['c1'] = 'rev-edited-project';
    (project['clips'] as List).add({'id': 'c4', 'startUs': 3, 'durationUs': 1});

    expect(clone.workingTimeline['mediaVersionsByClipId']['c1'], 'rev-a');
    expect((clone.workingTimeline['clips'] as List).length, 3);
    expect(clone.exportStartSnapshot['mediaVersionsByClipId']['c1'], 'rev-a');
  });

  test('applyExportCloneEdit changes only the clone, not the editing project', () {
    final project = _timeline();
    final clone = createExportTimelineClone(projectTimeline: project);

    applyExportCloneEdit(
      clone,
      (timeline) {
        timeline['mediaVersionsByClipId']['c1'] = 'rev-on-clone';
      },
      summary: 'change media version on clone',
    );

    expect(project['mediaVersionsByClipId']['c1'], 'rev-a');
    expect(clone.workingTimeline['mediaVersionsByClipId']['c1'], 'rev-on-clone');
    expect(clone.exportStartSnapshot['mediaVersionsByClipId']['c1'], 'rev-a');
  });

  test('fixExportCloneForTask freezes this export; later clone edits do not change fixed content',
      () {
    final clone = createExportTimelineClone(projectTimeline: _timeline());
    applyExportCloneEdit(
      clone,
      (timeline) {
        timeline['limiterChoice'] = {'enabled': true};
      },
      summary: 'enable limiter on clone before task',
    );

    final fixed = fixExportCloneForTask(clone);
    expect(fixed.timeline['limiterChoice']['enabled'], isTrue);

    applyExportCloneEdit(
      clone,
      (timeline) {
        timeline['limiterChoice'] = {'enabled': false};
        timeline['mediaVersionsByClipId']['c1'] = 'rev-after-task-start';
      },
      summary: 'edit during in-progress export',
    );

    expect(clone.workingTimeline['limiterChoice']['enabled'], isFalse);
    expect(fixed.timeline['limiterChoice']['enabled'], isTrue);
    expect(fixed.timeline['mediaVersionsByClipId']['c1'], 'rev-a');
    expect(
      clone.presentationHints.inProgressExportUsesTaskFixedContent,
      isTrue,
    );
    expect(clone.presentationHints.marksAsExportClone, isTrue);
  });

  test('listExportCloneEdits lists fixed-content diffs against export-start snapshot',
      () {
    final clone = createExportTimelineClone(projectTimeline: _timeline());
    applyExportCloneEdit(
      clone,
      (timeline) {
        timeline['captionFonts'] = ['NotoSans', 'Fallback'];
      },
      summary: 'add font fallback',
    );
    fixExportCloneForTask(clone);

    final edits = listExportCloneEdits(clone);
    expect(edits, isNotEmpty);
    // The list is the structural diff between the task-fixed content and the
    // export-start snapshot, not the caller-provided summary 'add font fallback'
    // (design 3.9 item 5; see design §8 modification record).
    expect(
      edits.any(
        (e) => e.summary.contains('字幕字体') && e.summary.contains('Fallback'),
      ),
      isTrue,
      reason: '${[for (final e in edits) e.summary]}',
    );
  });

  test('removeSpecifiedPaidClipsLeavingGaps keeps later clips in place and preserves caption timelineRange',
      () {
    final clone = createExportTimelineClone(projectTimeline: _timeline());
    final captionBefore = Map<String, dynamic>.from(
      (clone.workingTimeline['captions'] as List).single as Map,
    );
    final rangeBefore = Map<String, dynamic>.from(
      captionBefore['timelineRange'] as Map,
    );

    removeSpecifiedPaidClipsLeavingGaps(clone, paidClipIds: {'c2'});

    final clips = (clone.workingTimeline['clips'] as List).cast<Map>();
    expect(clips.any((c) => c['id'] == 'c2'), isFalse);
    final c3 = clips.singleWhere((c) => c['id'] == 'c3');
    expect(c3['startUs'], 2_000_000); // not pulled forward
    final caption = (clone.workingTimeline['captions'] as List).single as Map;
    expect(caption['id'], 'cap-anchor');
    expect(caption['timelineRange'], rangeBefore);
  });

  test('paid-clip delete after task fix does not change this export fixed content',
      () {
    final clone = createExportTimelineClone(projectTimeline: _timeline());
    final fixed = fixExportCloneForTask(clone);
    removeSpecifiedPaidClipsLeavingGaps(clone, paidClipIds: {'c2'});

    expect(
      (fixed.timeline['clips'] as List).any((c) => (c as Map)['id'] == 'c2'),
      isTrue,
    );
    expect(
      (clone.workingTimeline['clips'] as List)
          .any((c) => (c as Map)['id'] == 'c2'),
      isFalse,
    );
  });

  test('toNormalizedTimelineSnapshot exposes compositor snapshot fields', () {
    final clone = createExportTimelineClone(
      projectTimeline: _timeline()
        ..['includeEmbeddedAudioInProgramAudio'] = true
        ..['limiterChoice'] = {'enabled': true},
    );
    final snapshot = clone.toNormalizedTimelineSnapshot();
    expect(snapshot.mediaVersionsByClipId['c1'], 'rev-a');
    expect(snapshot.captionFonts, ['NotoSans']);
    expect(snapshot.includeEmbeddedAudioInProgramAudio, isTrue);
    expect(snapshot.captionEntries.single['id'], 'cap-anchor');
    final limiter = ProgramLimiterChoice(
      enabled: clone.workingTimeline['limiterChoice']['enabled'] as bool,
    );
    expect(limiter.enabled, isTrue);
  });

  test('toNormalizedTimelineSnapshot uses taskFixedContent after task fix, not later working edits',
      () {
    final clone = createExportTimelineClone(projectTimeline: _timeline());
    fixExportCloneForTask(clone);

    applyExportCloneEdit(
      clone,
      (timeline) {
        timeline['mediaVersionsByClipId']['c1'] = 'rev-after-task-start';
        timeline['clipGainsByClipId'] = {
          'a1': {'staticDb': -9.0},
        };
        timeline['includeEmbeddedAudioInProgramAudio'] = true;
      },
      summary: 'edit working clone during in-progress export',
    );

    final snapshot = clone.toNormalizedTimelineSnapshot();
    expect(snapshot.mediaVersionsByClipId['c1'], 'rev-a');
    expect(snapshot.clipGainsByClipId['a1']!.staticDb, -3.0);
    expect(snapshot.includeEmbeddedAudioInProgramAudio, isFalse);
    expect(clone.workingTimeline['mediaVersionsByClipId']['c1'], 'rev-after-task-start');
  });

  test('toNormalizedTimelineSnapshot preserves officialClipGain automation envelope',
      () {
    final project = _timeline()
      ..['clipGainsByClipId'] = {
        'a1': {
          'staticDb': 0.0,
          'automation': {
            'points': [
              {
                'time': {'n': '0', 'd': 1},
                'db': -3.0,
                'interpolation': 'hold',
              },
              {
                'time': {'n': '1', 'd': 1},
                'db': 0.0,
                'interpolation': 'linear',
              },
            ],
          },
        },
      };
    final clone = createExportTimelineClone(projectTimeline: project);
    final snapshot = clone.toNormalizedTimelineSnapshot();
    final gain = snapshot.clipGainsByClipId['a1']!;
    expect(gain.staticDb, 0.0);
    expect(gain.automation, isNotNull);
    expect(gain.automation!.points.length, 2);
    expect(gain.automation!.points.first.db, -3.0);
    expect(
      gain.automation!.points.first.interpolation,
      GainInterpolation.hold,
    );
    expect(gain.automation!.points.last.db, 0.0);
    expect(
      gain.automation!.points.last.interpolation,
      GainInterpolation.linear,
    );
  });


  test(
    'removeSpecifiedPaidClipsLeavingGaps also removes those clips from embedded projectDocument',
    () {
      final project = _timeline()
        ..['projectDocument'] = _projectDocumentWithClips(['c1', 'c2', 'c3']);
      final clone = createExportTimelineClone(projectTimeline: project);

      removeSpecifiedPaidClipsLeavingGaps(clone, paidClipIds: {'c2'});

      final clips = (clone.workingTimeline['clips'] as List).cast<Map>();
      expect(clips.any((c) => c['id'] == 'c2'), isFalse);

      final embedded =
          Map<String, dynamic>.from(
            clone.workingTimeline['projectDocument'] as Map,
          );
      final trackItems = _trackItems(embedded);
      expect(trackItems.any((c) => c['id'] == 'c2'), isFalse);
      expect(trackItems.map((c) => c['id']), ['c1', 'c3']);
      // Remaining items keep their timelineRange (leave gaps, do not pull forward).
      final c3 = trackItems.singleWhere((c) => c['id'] == 'c3');
      expect(c3['timelineRange']['start'], {'n': '2', 'd': 1});
      // Anchored caption in projectDocument keeps pre-delete timelineRange.
      final caption = (embedded['captions'] as List).single as Map;
      expect(caption['timelineRange'], {
        'start': {'n': 1, 'd': 1},
        'duration': {'n': 1, 'd': 2},
      });
      // Editing project must stay untouched.
      expect(
        _trackItems(Map<String, dynamic>.from(project['projectDocument'] as Map))
            .any((c) => c['id'] == 'c2'),
        isTrue,
      );
    },
  );

  test(
    'paid-clip delete before task fix updates projectDocument that fixExportCloneForTask freezes',
    () {
      final clone = createExportTimelineClone(
        projectTimeline: _timeline()
          ..['projectDocument'] = _projectDocumentWithClips(['c1', 'c2', 'c3']),
      );
      removeSpecifiedPaidClipsLeavingGaps(clone, paidClipIds: {'c2'});
      final fixed = fixExportCloneForTask(clone);

      final embedded =
          Map<String, dynamic>.from(fixed.timeline['projectDocument'] as Map);
      final trackItems = _trackItems(embedded);
      expect(
        trackItems.any((c) => c['id'] == 'c2'),
        isFalse,
        reason:
            'Task-fixed projectDocument must reflect working-copy clip deletes '
            'that happened before the fix',
      );
      expect(trackItems.map((c) => c['id']), ['c1', 'c3']);
    },
  );

  test(
    'paid-clip delete after task fix does not change fixed projectDocument',
    () {
      final clone = createExportTimelineClone(
        projectTimeline: _timeline()
          ..['projectDocument'] = _projectDocumentWithClips(['c1', 'c2', 'c3']),
      );
      final fixed = fixExportCloneForTask(clone);
      removeSpecifiedPaidClipsLeavingGaps(clone, paidClipIds: {'c2'});

      expect(
        _trackItems(
          Map<String, dynamic>.from(fixed.timeline['projectDocument'] as Map),
        ).any((c) => c['id'] == 'c2'),
        isTrue,
        reason: 'Already task-fixed content must not change after working edits',
      );

      expect(
        _trackItems(
          Map<String, dynamic>.from(
            clone.workingTimeline['projectDocument'] as Map,
          ),
        ).any((c) => c['id'] == 'c2'),
        isFalse,
      );
    },
  );
}

// --- 单独编辑清单：这一次任务固定版相对导出开始时快照的结构差异（design 3.9 第 5 条） ---

List<String> _summaries(ExportTimelineClone clone) => [
  for (final e in listExportCloneEdits(clone)) e.summary,
];

void _changeMediaVersion(
  ExportTimelineClone clone,
  String clipId,
  String rev, {
  String summary = 'change media version',
}) {
  applyExportCloneEdit(clone, (timeline) {
    (timeline['mediaVersionsByClipId'] as Map)[clipId] = rev;
  }, summary: summary);
}

void separateEditListTests() {
  test(
    'separate-edit list: edits made before the task fix appear in the list',
    () {
      final clone = createExportTimelineClone(projectTimeline: _timeline());
      removeSpecifiedPaidClipsLeavingGaps(clone, paidClipIds: {'c2'});
      fixExportCloneForTask(clone);

      final summaries = _summaries(clone);
      expect(summaries, isNotEmpty);
      expect(
        summaries.any((s) => s.contains('c2') && s.contains('删除片段')),
        isTrue,
        reason: 'paid-clip delete leaving gaps must be listed: $summaries',
      );
      expect(summaries.any((s) => s.contains('留空')), isTrue);
    },
  );

  test(
    'separate-edit list: edits after the task fix stay out of this list',
    () {
      final clone = createExportTimelineClone(projectTimeline: _timeline());
      _changeMediaVersion(clone, 'c1', 'rev-before-fix');
      final fixed = fixExportCloneForTask(clone);

      _changeMediaVersion(clone, 'c3', 'rev-after-fix');
      removeSpecifiedPaidClipsLeavingGaps(clone, paidClipIds: {'c2'});

      final summaries = _summaries(clone);
      expect(
        summaries.any((s) => s.contains('rev-before-fix')),
        isTrue,
        reason: '$summaries',
      );
      expect(
        summaries.any((s) => s.contains('rev-after-fix')),
        isFalse,
        reason: 'later working edit must not enter this task list: $summaries',
      );
      expect(
        summaries.any((s) => s.contains('删除片段')),
        isFalse,
        reason:
            'later paid-clip delete must not enter this task list: $summaries',
      );
      expect((fixed.timeline['mediaVersionsByClipId'] as Map)['c3'], 'rev-a');
      expect(
        (fixed.timeline['clips'] as List).any((c) => (c as Map)['id'] == 'c2'),
        isTrue,
      );
    },
  );

  test('separate-edit list: fixing again lists the new fixed version diffs', () {
    final clone = createExportTimelineClone(projectTimeline: _timeline());
    _changeMediaVersion(clone, 'c1', 'rev-before-fix');
    fixExportCloneForTask(clone);
    _changeMediaVersion(clone, 'c3', 'rev-after-fix');

    fixExportCloneForTask(clone);

    final summaries = _summaries(clone);
    expect(
      summaries.any((s) => s.contains('rev-before-fix')),
      isTrue,
      reason: '$summaries',
    );
    expect(
      summaries.any((s) => s.contains('rev-after-fix')),
      isTrue,
      reason:
          'new fixed version includes edits made after the first fix: $summaries',
    );
  });

  test('separate-edit list: direct workingTimeline mutation without summary is listed after fix', () {
    final clone = createExportTimelineClone(projectTimeline: _timeline());
    (clone.workingTimeline['clipGainsByClipId'] as Map)['a1'] = {
      'staticDb': -9.0,
    };
    (clone.workingTimeline['captions'] as List).add({
      'id': 'cap-new',
      'timelineRange': {
        'start': {'n': 0, 'd': 1},
        'duration': {'n': 1, 'd': 1},
      },
    });
    fixExportCloneForTask(clone);

    final summaries = _summaries(clone);
    expect(
      summaries.any((s) => s.contains('增益') && s.contains('a1')),
      isTrue,
      reason: '$summaries',
    );
    expect(
      summaries.any((s) => s.contains('字幕') && s.contains('cap-new')),
      isTrue,
      reason: '$summaries',
    );
  });

  test(
    'separate-edit list: an edit reverted back to the snapshot is not listed',
    () {
      final clone = createExportTimelineClone(projectTimeline: _timeline());
      _changeMediaVersion(clone, 'c1', 'rev-temp');
      _changeMediaVersion(clone, 'c1', 'rev-a');
      fixExportCloneForTask(clone);

      expect(listExportCloneEdits(clone), isEmpty);
    },
  );

  test('separate-edit list: clip removed only from embedded projectDocument is listed as deleted', () {
    final timeline = _timeline()
      ..['projectDocument'] = _projectDocumentWithClips(['c1', 'c2', 'c3']);
    final clone = createExportTimelineClone(projectTimeline: timeline);
    final project = clone.workingTimeline['projectDocument'] as Map;
    final items = _trackItems(project);
    items.removeWhere((item) => item['id'] == 'c2');
    fixExportCloneForTask(clone);

    final summaries = _summaries(clone);
    expect(
      summaries.any((s) => s.contains('删除片段 c2')),
      isTrue,
      reason: 'export reads embedded projectDocument; one-sided delete must be listed as deleted: $summaries',
    );
  });

  test('separate-edit list: clip removed only from flat clips is not a vague content change', () {
    final timeline = _timeline()
      ..['projectDocument'] = _projectDocumentWithClips(['c1', 'c2', 'c3']);
    final clone = createExportTimelineClone(projectTimeline: timeline);
    final clips = clone.workingTimeline['clips'] as List;
    clips.removeWhere((item) => item is Map && item['id'] == 'c2');
    fixExportCloneForTask(clone);

    final summaries = _summaries(clone);
    expect(
      summaries.any((s) => s == '片段 c2 内容变化'),
      isFalse,
      reason: 'flat-only delete must not be mislabeled as content change: $summaries',
    );
    expect(
      summaries.any(
        (s) => s.contains('平面 clips') && s.contains('删除') && s.contains('c2'),
      ),
      isTrue,
      reason: 'flat-only delete must still be listed under planar clips: $summaries',
    );
  });

  test('separate-edit list: projectDocument caption text change is not a vague remainder', () {
    final timeline = _timeline()
      ..['projectDocument'] = _projectDocumentWithClips(['c1', 'c2', 'c3']);
    final clone = createExportTimelineClone(projectTimeline: timeline);
    final project = clone.workingTimeline['projectDocument'] as Map;
    final captions = project['captions'] as List;
    (captions.first as Map)['text'] = 'changed';
    fixExportCloneForTask(clone);
    final summaries = _summaries(clone);
    expect(
      summaries.any((s) => s.contains('工程文档') && s.contains('字幕')),
      isTrue,
      reason: 'projectDocument caption change should be named: $summaries',
    );
    expect(
      summaries.any((s) => s.contains('轨道片段以外的内容变化')),
      isFalse,
      reason: 'should not stay a vague remainder: $summaries',
    );
  });

  test('separate-edit list: identified clips that only change order are listed', () {
    final clone = createExportTimelineClone(projectTimeline: _timeline());
    final clips = clone.workingTimeline['clips'] as List;
    final first = clips.removeAt(0);
    clips.add(first);
    fixExportCloneForTask(clone);

    final summaries = _summaries(clone);
    expect(
      summaries.any((s) => s.contains('片段') && s.contains('顺序')),
      isTrue,
      reason: 'order-only flat clip change must be listed: $summaries',
    );
  });

  test('separate-edit list: projectDocument track item order-only change is listed', () {
    final timeline = _timeline()
      ..['projectDocument'] = _projectDocumentWithClips(['c1', 'c2', 'c3']);
    final clone = createExportTimelineClone(projectTimeline: timeline);
    final items = _trackItems(clone.workingTimeline['projectDocument'] as Map);
    final first = items.removeAt(0);
    items.add(first);
    fixExportCloneForTask(clone);

    final summaries = _summaries(clone);
    expect(
      summaries.any((s) => s.contains('片段') && s.contains('顺序')),
      isTrue,
      reason: 'order-only projectDocument track items must be listed: $summaries',
    );
  });

  test('separate-edit list: identified captions that only change order are listed', () {
    final timeline = _timeline(
      captions: [
        {'id': 'cap-a', 'text': 'A'},
        {'id': 'cap-b', 'text': 'B'},
      ],
    );
    final clone = createExportTimelineClone(projectTimeline: timeline);
    final captions = clone.workingTimeline['captions'] as List;
    final first = captions.removeAt(0);
    captions.add(first);
    fixExportCloneForTask(clone);

    final summaries = _summaries(clone);
    expect(
      summaries.any((s) => s.contains('字幕') && s.contains('顺序')),
      isTrue,
      reason: 'order-only caption change must be listed: $summaries',
    );
  });

  test('separate-edit list: no task fix yet lists working copy diffs against export start', () {
    final clone = createExportTimelineClone(projectTimeline: _timeline());
    expect(listExportCloneEdits(clone), isEmpty);
    _changeMediaVersion(clone, 'c1', 'rev-working');
    expect(_summaries(clone).any((s) => s.contains('rev-working')), isTrue);
  });
}
