import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_interchange/studio_interchange.dart' show ExportPreset;
import 'package:studio_media_cache/studio_media_cache.dart';

const _hashA =
    'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
const _hashB =
    'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb';

MediaBinEntry _media(
  String id, {
  String hash = _hashA,
  String? uri,
  bool offline = false,
  List<ProxyArtifact> proxies = const [],
  ProxyMode? proxyOverride,
  int durationUs = 4000000,
}) => MediaBinEntry(
  name: '$id.mp4',
  type: MediaBinType.video,
  offline: offline,
  proxies: proxies,
  proxyOverride: proxyOverride,
  source: MediaCacheSource(
    assetId: id,
    uri: uri ?? '/media/$id.mp4',
    sourceHash: hash,
    durationUs: durationUs,
    sampleRate: 48000,
    channels: 2,
  ),
);

/// Records every project change emitted by [session].
List<ProjectChangeInput> _record(DesktopWorkbenchSession session) {
  final changes = <ProjectChangeInput>[];
  session.addProjectChangeListener(changes.add);
  return changes;
}

List<ProjectChangeInput> _sourceMedia(List<ProjectChangeInput> changes) => [
  for (final c in changes)
    if (c.domain == ChangeDomain.sourceMedia) c,
];

BackgroundMediaJobRequest _request(
  String fingerprint,
  BackgroundTaskKind kind, {
  String? targetClipId,
  String? sourceId,
}) => BackgroundMediaJobRequest(
  fingerprint: fingerprint,
  priority: kind.defaultPriority,
  kind: kind,
  estimatedBytes: 1024,
  createdAt: DateTime.utc(2026, 12, 30),
  targetClipId: targetClipId,
  sourceId: sourceId,
);

/// Runs a closure-owned job to completion and returns its job id.
Future<String> _completedJob(
  DesktopWorkbenchSession session,
  String fingerprint,
  BackgroundTaskKind kind, {
  String? targetClipId,
  String? sourceId,
}) async {
  session.ensureBackgroundSchedulerReady();
  String? id;
  await session.professional.backgroundCoordinator.runScheduled<int>(
    _request(fingerprint, kind, targetClipId: targetClipId, sourceId: sourceId),
    (context) async => 1,
    onJobEnqueued: (jobId) => id = jobId,
  );
  final job = session.backgroundScheduler.job(id!)!;
  expect(job.status, BackgroundMediaJobStatus.completed);
  expect(job.stale, isFalse);
  return id!;
}

final class _InFlight {
  _InFlight(this.jobId, this.gate, this.future);
  final String jobId;
  final Completer<int> gate;
  final Future<int> future;
}

/// Starts a closure-owned job that stays running until [finish] is called.
Future<_InFlight> _startInFlight(
  DesktopWorkbenchSession session,
  String fingerprint,
  BackgroundTaskKind kind,
) async {
  session.ensureBackgroundSchedulerReady();
  final gate = Completer<int>();
  String? id;
  final future = session.professional.backgroundCoordinator.runScheduled<int>(
    _request(fingerprint, kind),
    (context) => gate.future,
    onJobEnqueued: (jobId) => id = jobId,
  );
  await Future<void>.delayed(Duration.zero);
  expect(session.backgroundScheduler.job(id!)!.status,
      BackgroundMediaJobStatus.running);
  return _InFlight(id!, gate, future);
}

Future<void> _finish(_InFlight job) async {
  if (!job.gate.isCompleted) job.gate.complete(1);
  try {
    await job.future;
  } on ScheduledTaskCanceledException {
    // Canceled jobs surface as cancellation; callers assert the status.
  }
}

BackgroundMediaJob _job(DesktopWorkbenchSession s, String id) =>
    s.backgroundScheduler.job(id)!;

Map<String, dynamic> _storedNle(DesktopWorkbenchSession s) =>
    Map<String, dynamic>.from(s.professionalPanelPreview['nleDocument'] as Map);

List<Map<String, dynamic>> _itemsOf(Map<String, dynamic> doc, String seqId) => [
  for (final seq in doc['sequences'] as List)
    if ((seq as Map)['id'] == seqId)
      for (final t in seq['tracks'] as List)
        for (final it in (t as Map)['items'] as List)
          if ((it as Map)['source'] != null) Map<String, dynamic>.from(it),
];

void main() {
  group('T1: importing brand-new unreferenced media', () {
    test('does not emit sourceMedia, cancel in-flight sourceProbe, or stale completed jobs', () async {
      final session = DesktopWorkbenchSession()..bindDraft(draftId: 'd-t1');
      addTearDown(session.dispose);
      session.putMedia(_media('mA'));
      session.insertClip(label: 'A', assetId: 'mA', durationUs: 1000000);
      final clipA = session.clips.firstWhere((c) => c.assetId == 'mA').id;

      final done = await _completedJob(
        session,
        'asr:clipA',
        BackgroundTaskKind.localAsr,
        targetClipId: clipA,
      );
      final probe = await _startInFlight(
        session,
        'probe:other',
        BackgroundTaskKind.sourceProbe,
      );

      final changes = _record(session);
      final undoBefore = session.undoDepth;
      session.putMedia(_media('mNew', hash: _hashB));

      expect(_sourceMedia(changes), isEmpty);
      expect(_job(session, probe.jobId).status, BackgroundMediaJobStatus.running);
      expect(_job(session, done).stale, isFalse);
      expect(session.media.any((e) => e.id == 'mNew'), isTrue);
      // Undo behavior unchanged: putMedia is still one undo step.
      expect(session.undoDepth, undoBefore + 1);
      await _finish(probe);
      expect(_job(session, probe.jobId).status, BackgroundMediaJobStatus.completed);
    });
  });

  group('T2: proxies / proxyOverride only on referenced existing media', () {
    test('binding proxies or switching proxyOverride does not emit sourceMedia', () async {
      final session = DesktopWorkbenchSession()..bindDraft(draftId: 'd-t2');
      addTearDown(session.dispose);
      session.putMedia(_media('mA'));
      session.insertClip(label: 'A', assetId: 'mA', durationUs: 1000000);
      final clipA = session.clips.firstWhere((c) => c.assetId == 'mA').id;
      final done = await _completedJob(
        session,
        'enhance:clipA',
        BackgroundTaskKind.localAsr,
        targetClipId: clipA,
      );
      final probe = await _startInFlight(
        session,
        'probe:t2',
        BackgroundTaskKind.sourceProbe,
      );
      final changes = _record(session);

      final current = session.media.firstWhere((e) => e.id == 'mA');
      session.putMedia(
        current.copyWith(
          proxies: const [
            ProxyArtifact(
              uri: 'proxy/mA_half.mp4',
              sourceHash: _hashA,
              hash: _hashB,
              mode: ProxyMode.half,
              width: 640,
              height: 360,
            ),
          ],
        ),
      );
      expect(session.media.firstWhere((e) => e.id == 'mA').proxies, hasLength(1));
      session.putMedia(
        session.media
            .firstWhere((e) => e.id == 'mA')
            .copyWith(proxyOverride: ProxyMode.half),
      );
      expect(
        session.media.firstWhere((e) => e.id == 'mA').proxyOverride,
        ProxyMode.half,
      );

      expect(_sourceMedia(changes), isEmpty);
      expect(_job(session, done).stale, isFalse);
      expect(_job(session, probe.jobId).status, BackgroundMediaJobStatus.running);
      await _finish(probe);
      expect(_job(session, probe.jobId).status, BackgroundMediaJobStatus.completed);
    });
  });

  group('T3: replace / relink referenced media and unreferenced existing media', () {
    test('replaceMedia on referenced A scopes affectedClipIds to clipA', () async {
      final session = DesktopWorkbenchSession()..bindDraft(draftId: 'd-t3a');
      addTearDown(session.dispose);
      session.putMedia(_media('mA'));
      session.putMedia(_media('mB', hash: _hashB));
      session.insertClip(label: 'A', assetId: 'mA', durationUs: 1000000);
      session.insertClip(label: 'B', assetId: 'mB', durationUs: 1000000);
      final clipA = session.clips.firstWhere((c) => c.assetId == 'mA').id;
      final clipB = session.clips.firstWhere((c) => c.assetId == 'mB').id;
      final jobA = await _completedJob(
        session,
        'asr:A',
        BackgroundTaskKind.localAsr,
        targetClipId: clipA,
      );
      final jobB = await _completedJob(
        session,
        'asr:B',
        BackgroundTaskKind.localAsr,
        targetClipId: clipB,
      );
      final changes = _record(session);

      session.replaceMedia('mA', _media('cand', hash: _hashB, uri: '/new/a.mp4'));

      final events = _sourceMedia(changes);
      expect(events, hasLength(1));
      expect(events.single.affectedClipIds, {clipA});
      expect(events.single.reason, 'media_updated:mA');
      expect(_job(session, jobA).stale, isTrue);
      expect(_job(session, jobB).stale, isFalse);
    });

    test('relinkMedia on referenced A scopes affectedClipIds to clipA', () async {
      final session = DesktopWorkbenchSession()..bindDraft(draftId: 'd-t3b');
      addTearDown(session.dispose);
      session.putMedia(_media('mA', offline: true));
      session.putMedia(_media('mB', hash: _hashB));
      session.insertClip(label: 'A', assetId: 'mA', durationUs: 1000000);
      session.insertClip(label: 'B', assetId: 'mB', durationUs: 1000000);
      final clipA = session.clips.firstWhere((c) => c.assetId == 'mA').id;
      final clipB = session.clips.firstWhere((c) => c.assetId == 'mB').id;
      final jobA = await _completedJob(
        session,
        'asr:A',
        BackgroundTaskKind.localAsr,
        targetClipId: clipA,
      );
      final jobB = await _completedJob(
        session,
        'asr:B',
        BackgroundTaskKind.localAsr,
        targetClipId: clipB,
      );
      final changes = _record(session);

      session.relinkMedia('mA', _media('cand', uri: '/relinked/a.mp4'));

      final events = _sourceMedia(changes);
      expect(events, hasLength(1));
      expect(events.single.affectedClipIds, {clipA});
      expect(session.media.firstWhere((e) => e.id == 'mA').offline, isFalse);
      expect(_job(session, jobA).stale, isTrue);
      expect(_job(session, jobB).stale, isFalse);
    });

    test('replacing an unreferenced existing bin asset still emits sourceMedia and stales its sourceId job', () async {
      final session = DesktopWorkbenchSession()..bindDraft(draftId: 'd-t3c');
      addTearDown(session.dispose);
      session.putMedia(_media('mU'));
      final proxyJob = await _completedJob(
        session,
        'bin-proxy:mU',
        BackgroundTaskKind.highResProxy,
        sourceId: 'mU',
      );
      final waveJob = await _completedJob(
        session,
        'waveform:mU',
        BackgroundTaskKind.waveform,
        sourceId: 'mU',
      );
      final changes = _record(session);

      session.replaceMedia('mU', _media('cand', hash: _hashB, uri: '/new/u.mp4'));

      final events = _sourceMedia(changes);
      expect(events, hasLength(1));
      expect(events.single.affectedClipIds, isEmpty);
      expect(_job(session, proxyJob).stale, isTrue);
      expect(_job(session, waveJob).stale, isTrue);
    });
  });

  group('T4: real nleDocument prefixes and nested compound clips', () {
    test('asset- prefix via ProfessionalNleAdapter.compound(): root + inner + outer compound all affected', () async {
      final session = DesktopWorkbenchSession()..bindDraft(draftId: 'd-t4a');
      addTearDown(session.dispose);
      session.putMedia(_media('m1'));
      session.insertClip(label: 'root', assetId: 'm1', durationUs: 1000000);
      session.insertClip(label: 'inner', assetId: 'm1', durationUs: 1000000);
      final inserted =
          session.clips.where((c) => c.assetId == 'm1').map((c) => c.id).toList();
      expect(inserted, hasLength(2));
      session.selectClip(inserted.first);
      session.professional.compound();
      expect(session.editMessage, contains('已执行'));

      final doc = _storedNle(session);
      final rootItems = _itemsOf(doc, doc['rootSequenceId'] as String);
      final compoundItem = rootItems.firstWhere(
        (it) => (it['source'] as Map)['kind'] == 'sequence',
      );
      final childSeqId = (compoundItem['source'] as Map)['id'] as String;
      final outerCompoundId = compoundItem['id'] as String;
      final innerItems = _itemsOf(doc, childSeqId);
      final inner = innerItems.firstWhere(
        (it) => (it['source'] as Map)['kind'] == 'asset',
      );
      expect((inner['source'] as Map)['id'], 'asset-m1');
      final innerId = inner['id'] as String;
      final rootDirect = rootItems.firstWhere(
        (it) =>
            (it['source'] as Map)['kind'] == 'asset' &&
            (it['source'] as Map)['id'] == 'asset-m1',
      );
      final rootDirectId = rootDirect['id'] as String;
      expect(session.clips.any((c) => c.id == innerId), isFalse,
          reason: 'inner clip lives only inside the compound sequence');

      final innerJob = await _completedJob(
        session,
        'asr:inner',
        BackgroundTaskKind.localAsr,
        targetClipId: innerId,
      );
      final outerJob = await _completedJob(
        session,
        'prerender:outer',
        BackgroundTaskKind.smartPreRender,
        targetClipId: outerCompoundId,
      );
      final rootJob = await _completedJob(
        session,
        'asr:root',
        BackgroundTaskKind.localAsr,
        targetClipId: rootDirectId,
      );
      final exportId = session.professional.enqueue(ExportPreset.h264);
      final changes = _record(session);

      session.replaceMedia('m1', _media('cand', hash: _hashB, uri: '/new/m1.mp4'));

      final events = _sourceMedia(changes);
      expect(events, hasLength(1));
      expect(
        events.single.affectedClipIds,
        containsAll(<String>[rootDirectId, innerId, outerCompoundId]),
      );
      expect(_job(session, innerJob).stale, isTrue);
      expect(_job(session, outerJob).stale, isTrue);
      expect(_job(session, rootJob).stale, isTrue);
      expect(session.staleExportJobIds, contains(exportId));
    });

    test('multi-level nested compound clips (2 levels) propagate to the outermost compound', () async {
      final session = DesktopWorkbenchSession()..bindDraft(draftId: 'd-t4b');
      addTearDown(session.dispose);
      session.putMedia(_media('m1'));
      for (final label in ['a', 'b', 'c']) {
        session.insertClip(label: label, assetId: 'm1', durationUs: 1000000);
      }
      final ids =
          session.clips.where((c) => c.assetId == 'm1').map((c) => c.id).toList();
      session.selectClip(ids[0]);
      session.professional.compound();
      final comp1 = session.clips
          .firstWhere((c) => c.id.startsWith('pro-') && c.assetId == null)
          .id;
      session.selectClip(comp1);
      session.selectClip(ids[1], additive: true);
      session.professional.compound();
      expect(session.editMessage, contains('已执行'));

      final doc = _storedNle(session);
      expect((doc['sequences'] as List).length, 3);
      final rootItems = _itemsOf(doc, doc['rootSequenceId'] as String);
      final outer = rootItems.firstWhere(
        (it) => (it['source'] as Map)['kind'] == 'sequence',
      );
      final outerId = outer['id'] as String;
      final midSeq = (outer['source'] as Map)['id'] as String;
      final midItems = _itemsOf(doc, midSeq);
      final midCompound = midItems.firstWhere(
        (it) => (it['source'] as Map)['kind'] == 'sequence',
      );
      final midCompoundId = midCompound['id'] as String;
      final innerSeq = (midCompound['source'] as Map)['id'] as String;
      final innerId = _itemsOf(doc, innerSeq)
          .firstWhere((it) => (it['source'] as Map)['id'] == 'asset-m1')['id']
          as String;
      final rootDirectId = ids[2];

      final changes = _record(session);
      session.relinkMedia('m1', _media('cand', uri: '/moved/m1.mp4', hash: _hashA));
      // Same hash + uri change is still a source identity change only if uri differs.
      final events = _sourceMedia(changes);
      expect(events, hasLength(1));
      expect(
        events.single.affectedClipIds,
        containsAll(<String>[innerId, midCompoundId, outerId, rootDirectId]),
      );
    });

    test('asset-placeholder-m1 inside a compound clip matches when m1 is first imported', () async {
      final session = DesktopWorkbenchSession()..bindDraft(draftId: 'd-t4c');
      addTearDown(session.dispose);
      session.insertClip(label: 'pending', assetId: 'm1', durationUs: 1000000);
      final pending =
          session.clips.firstWhere((c) => c.assetId == 'm1').id;
      session.selectClip(pending);
      session.professional.compound();
      expect(session.editMessage, contains('已执行'));
      final doc = _storedNle(session);
      final rootItems = _itemsOf(doc, doc['rootSequenceId'] as String);
      final compoundItem = rootItems.firstWhere(
        (it) => (it['source'] as Map)['kind'] == 'sequence',
      );
      final outerId = compoundItem['id'] as String;
      final inner = _itemsOf(doc, (compoundItem['source'] as Map)['id'] as String)
          .firstWhere((it) => it['id'] == pending);
      expect((inner['source'] as Map)['id'], 'asset-placeholder-m1');
      expect(session.media.any((e) => e.id == 'm1'), isFalse);
      expect(session.clips.any((c) => c.id == pending), isFalse);

      final changes = _record(session);
      session.putMedia(_media('m1'));
      final events = _sourceMedia(changes);
      expect(events, hasLength(1));
      expect(events.single.affectedClipIds, containsAll(<String>[pending, outerId]));

      // A different brand-new asset that nothing references still does not broadcast.
      session.putMedia(_media('mOther', hash: _hashB));
      expect(_sourceMedia(changes), hasLength(1));
    });

    test('cyclic sequence references terminate safely', () async {
      final session = DesktopWorkbenchSession()..bindDraft(draftId: 'd-t4d');
      addTearDown(session.dispose);
      session.putMedia(_media('m1'));
      Map<String, dynamic> item(String id, String kind, String src) => {
        'id': id,
        'source': {'kind': kind, 'id': src},
      };
      session.commitProfessional({
        ...session.professionalPanelPreview,
        'nleDocument': {
          'rootSequenceId': 'root',
          'sequences': [
            {
              'id': 'root',
              'tracks': [
                {
                  'id': 'V1',
                  'items': [item('outer-x', 'sequence', 'seq-x')],
                },
              ],
            },
            {
              'id': 'seq-x',
              'tracks': [
                {
                  'id': 'V1',
                  'items': [
                    item('inner-m1', 'asset', 'asset-m1'),
                    item('x-to-y', 'sequence', 'seq-y'),
                    item('x-self', 'sequence', 'seq-x'),
                  ],
                },
              ],
            },
            {
              'id': 'seq-y',
              'tracks': [
                {
                  'id': 'V1',
                  'items': [item('y-to-x', 'sequence', 'seq-x')],
                },
              ],
            },
          ],
        },
      });
      expect(session.professionalPanelPreview['nleDocument'], isA<Map>());
      final changes = _record(session);
      session.replaceMedia('m1', _media('cand', hash: _hashB, uri: '/new/m1.mp4'));
      final events = _sourceMedia(changes);
      expect(events, hasLength(1));
      expect(
        events.single.affectedClipIds,
        containsAll(<String>['inner-m1', 'outer-x', 'y-to-x']),
      );
    });
  });

  group('T5: commitExternalMediaCollection & commitBatchRelinkOfflineMedia', () {
    PreparedExternalMediaCollection external(
      DesktopWorkbenchSession s,
      Map<String, MediaBinEntry> updates,
    ) => PreparedExternalMediaCollection(
      draftId: s.boundDraftId,
      updates: updates,
      report: ExternalMediaCollectionReport(
        collectedIds: updates.keys.toList(),
        offlineIds: const [],
        failedIds: const [],
      ),
    );

    PreparedBatchRelinkOfflineMedia batch(
      DesktopWorkbenchSession s,
      Map<String, MediaBinEntry> replacements,
    ) => PreparedBatchRelinkOfflineMedia(
      draftId: s.boundDraftId,
      replacements: replacements,
      report: BatchRelinkReport(
        relinkedIds: replacements.keys.toList(),
        unresolvedIds: const [],
      ),
    );

    test('external collection scopes affectedClipIds across _clips and nleDocument', () async {
      final session = DesktopWorkbenchSession()..bindDraft(draftId: 'd-t5a');
      addTearDown(session.dispose);
      session.putMedia(_media('m1'));
      session.putMedia(_media('mB', hash: _hashB));
      session.insertClip(label: 'root', assetId: 'm1', durationUs: 1000000);
      session.insertClip(label: 'inner', assetId: 'm1', durationUs: 1000000);
      session.insertClip(label: 'b', assetId: 'mB', durationUs: 1000000);
      final inserted =
          session.clips.where((c) => c.assetId == 'm1').map((c) => c.id).toList();
      session.selectClip(inserted.first);
      session.professional.compound();
      final doc = _storedNle(session);
      final rootItems = _itemsOf(doc, doc['rootSequenceId'] as String);
      final compoundItem = rootItems.firstWhere(
        (it) => (it['source'] as Map)['kind'] == 'sequence',
      );
      final outerId = compoundItem['id'] as String;
      final innerId = _itemsOf(doc, (compoundItem['source'] as Map)['id'] as String)
          .firstWhere((it) => (it['source'] as Map)['id'] == 'asset-m1')['id']
          as String;
      final rootDirectId = inserted[1];
      final clipB = session.clips.firstWhere((c) => c.assetId == 'mB').id;
      final jobB = await _completedJob(
        session,
        'asr:B',
        BackgroundTaskKind.localAsr,
        targetClipId: clipB,
      );

      final changes = _record(session);
      final undoBefore = session.undoDepth;
      session.commitExternalMediaCollection(
        external(session, {
          'm1': _media('m1', uri: 'media/m1.mp4'),
        }),
      );
      expect(session.undoDepth, undoBefore + 1);
      final events = _sourceMedia(changes);
      expect(events, hasLength(1));
      expect(events.single.reason, 'media_collected_external:1');
      expect(
        events.single.affectedClipIds,
        containsAll(<String>[rootDirectId, innerId, outerId]),
      );
      expect(events.single.affectedClipIds, isNot(contains(clipB)));
      expect(_job(session, jobB).stale, isFalse);
      expect(session.media.firstWhere((e) => e.id == 'm1').source.uri, 'media/m1.mp4');
    });

    test('batch relink scopes affectedClipIds; unchanged source identity skips broadcast', () async {
      final session = DesktopWorkbenchSession()..bindDraft(draftId: 'd-t5b');
      addTearDown(session.dispose);
      session.putMedia(_media('mA', offline: true));
      session.putMedia(_media('mB', hash: _hashB));
      session.insertClip(label: 'A', assetId: 'mA', durationUs: 1000000);
      session.insertClip(label: 'B', assetId: 'mB', durationUs: 1000000);
      final clipA = session.clips.firstWhere((c) => c.assetId == 'mA').id;
      final clipB = session.clips.firstWhere((c) => c.assetId == 'mB').id;
      final jobB = await _completedJob(
        session,
        'asr:B',
        BackgroundTaskKind.localAsr,
        targetClipId: clipB,
      );
      final changes = _record(session);

      session.commitBatchRelinkOfflineMedia(
        batch(session, {
          'mA': _media('mA', uri: '/found/mA.mp4'),
        }),
      );
      var events = _sourceMedia(changes);
      expect(events, hasLength(1));
      expect(events.single.reason, 'media_batch_relinked:1');
      expect(events.single.affectedClipIds, {clipA});
      expect(_job(session, jobB).stale, isFalse);

      // Re-committing identical entries (no source identity change) skips broadcast.
      session.commitBatchRelinkOfflineMedia(
        batch(session, {
          'mA': session.media.firstWhere((e) => e.id == 'mA'),
        }),
      );
      // External collection that only changes proxies also skips broadcast.
      session.commitExternalMediaCollection(
        external(session, {
          'mB': session.media
              .firstWhere((e) => e.id == 'mB')
              .copyWith(proxyOverride: ProxyMode.quarter),
        }),
      );
      events = _sourceMedia(changes);
      expect(events, hasLength(1));
      expect(_job(session, jobB).stale, isFalse);
    });

    test('batch commit where an unreferenced existing bin asset source changed still broadcasts', () async {
      final session = DesktopWorkbenchSession()..bindDraft(draftId: 'd-t5c');
      addTearDown(session.dispose);
      session.putMedia(_media('mU', offline: true));
      final proxyJob = await _completedJob(
        session,
        'bin-proxy:mU',
        BackgroundTaskKind.highResProxy,
        sourceId: 'mU',
      );
      final changes = _record(session);

      session.commitBatchRelinkOfflineMedia(
        batch(session, {
          'mU': _media('mU', uri: '/found/mU.mp4'),
        }),
      );
      var events = _sourceMedia(changes);
      expect(events, hasLength(1));
      expect(events.single.affectedClipIds, isEmpty);
      expect(_job(session, proxyJob).stale, isTrue);

      final waveJob = await _completedJob(
        session,
        'waveform:mU2',
        BackgroundTaskKind.waveform,
        sourceId: 'mU',
      );
      session.commitExternalMediaCollection(
        external(session, {
          'mU': _media('mU', uri: 'media/collected-mU.mp4'),
        }),
      );
      events = _sourceMedia(changes);
      expect(events, hasLength(2));
      expect(events.last.affectedClipIds, isEmpty);
      expect(_job(session, waveJob).stale, isTrue);
    });
  });
}
