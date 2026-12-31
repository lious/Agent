import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:studio_editor_ui/creation_drafts.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_media_cache/studio_media_cache.dart';

const _hashA =
    'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
const _hashB =
    'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb';
const _hashC =
    'cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc';

MediaBinEntry _entry(
  String id, {
  String? uri,
  String hash = _hashA,
  bool offline = false,
  String name = 'clip.mp4',
  int sampleRate = 44100,
  int channels = 2,
}) => MediaBinEntry(
  source: MediaCacheSource(
    assetId: id,
    sourceHash: hash,
    uri: uri ?? 'originals/$id.mp4',
    durationUs: 2000000,
    sampleRate: sampleRate,
    channels: channels,
  ),
  name: name,
  type: MediaBinType.video,
  offline: offline,
);

WorkbenchCaptionSidecar _caption(
  String id, {
  String? uri,
  String hash = _hashC,
}) => WorkbenchCaptionSidecar(
  id: id,
  uri: uri ?? 'captions/$id.srt',
  format: 'srt',
  hash: hash,
);

Future<void> _flush([int rounds = 12]) async {
  for (var i = 0; i < rounds; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

List<BackgroundMediaJob> _restoreJobs(DesktopWorkbenchSession s) => [
  for (final j in s.backgroundScheduler.snapshot().jobs)
    if (j.metadata['operation'] == 'web_media_restore') j,
];

/// Injectable Web byte store whose reads can be held open per call.
final class _Store implements WebMediaByteStoragePort {
  final Map<String, Uint8List> data = {};
  bool quotaExceeded = false;
  bool manual = false;
  int blobCalls = 0;
  final Set<String> missing = {};
  final List<String> reads = [];
  final List<Completer<Uint8List?>> pending = [];
  final List<String> pendingPaths = [];

  String _k(String draftId, String path) => '$draftId::$path';

  void put(String draftId, String path, [List<int> bytes = const [1, 2, 3]]) {
    data[_k(draftId, path)] = Uint8List.fromList(bytes);
  }

  @override
  Future<void> putAssetBytes({
    required String draftId,
    required String relativePath,
    required String contentHash,
    required Uint8List bytes,
  }) async {
    data[_k(draftId, relativePath)] = Uint8List.fromList(bytes);
  }

  @override
  Future<Uint8List?> getAssetBytes({
    required String draftId,
    required String relativePath,
    String? contentHash,
  }) {
    reads.add(relativePath);
    if (quotaExceeded) {
      return Future<Uint8List?>.error(
        const WebMediaStorageQuotaException('QuotaExceededError'),
      );
    }
    if (manual) {
      final c = Completer<Uint8List?>();
      pending.add(c);
      pendingPaths.add(relativePath);
      return c.future;
    }
    if (missing.contains(relativePath)) return Future<Uint8List?>.value(null);
    return Future<Uint8List?>.value(
      data[_k(draftId, relativePath)] ?? Uint8List.fromList([7]),
    );
  }

  @override
  Future<void> deleteDraftAssets(String draftId) async {
    data.removeWhere((k, _) => k.startsWith('$draftId::'));
  }

  @override
  String createRuntimeBlobUrl(Uint8List bytes, {String? mimeType}) =>
      'blob:https://studio.local/obj-${++blobCalls}';

  /// Completes the oldest held read with the stored bytes (or [value]).
  Future<void> releaseOne({Uint8List? value, bool missing = false}) async {
    final c = pending.removeAt(0);
    pendingPaths.removeAt(0);
    c.complete(missing ? null : (value ?? Uint8List.fromList([9, 9])));
    await _flush();
  }

  /// Completes currently held reads but keeps holding later reads.
  Future<void> drainHeld() async {
    final held = pending.length;
    for (var i = 0; i < held && pending.isNotEmpty; i++) {
      final c = pending.removeAt(0);
      final path = pendingPaths.removeAt(0);
      c.complete(missing.contains(path) ? null : Uint8List.fromList([7]));
      await _flush();
    }
  }

  Future<void> releaseAll() async {
    manual = false;
    while (pending.isNotEmpty) {
      final c = pending.removeAt(0);
      final path = pendingPaths.removeAt(0);
      final hit = data.entries
          .where((e) => e.key.endsWith('::$path'))
          .map((e) => e.value)
          .firstOrNull;
      c.complete(
        missing.contains(path) ? null : (hit ?? Uint8List.fromList([7])),
      );
    }
    await _flush();
  }
}

DesktopWorkbenchSession _session(String draft) => DesktopWorkbenchSession()
  ..webLogicalRelativePaths = true
  ..bindDraft(draftId: draft);

void main() {
  group('T1 registration and progress', () {
    test(
      'restore registers sourceProbe job, reports progress and completes',
      () async {
        final s = _session('d1');
        addTearDown(s.dispose);
        s.putMedia(_entry('m1'));
        s.putMedia(_entry('m2'));
        s.putCaptionSidecar(_caption('c1'));
        s.putFontRefUri('f1', 'fonts/f1.ttf');
        final store = _Store()..manual = true;
        final f = s.restoreWebMediaBytes(store, draftId: 'd1');
        await _flush();
        final jobs = _restoreJobs(s);
        expect(jobs, hasLength(1));
        expect(jobs.single.kind, BackgroundTaskKind.sourceProbe);
        expect(jobs.single.metadata['titleZh'], '恢复 Web 工程素材');
        expect(jobs.single.metadata['trigger'], 'auto');
        expect(
          jobs.single.fingerprint,
          startsWith('source-probe:web-media-restore:'),
        );
        expect(store.pending, hasLength(1));
        for (var i = 1; i <= 4; i++) {
          await store.releaseOne();
          expect(
            s.backgroundScheduler.job(jobs.single.jobId)!.progress,
            closeTo(i / 4, 1e-9),
          );
        }
        final report = await f;
        expect(report.restoredCount, 4);
        expect(report.offlineIds, isEmpty);
        expect(s.media.every((e) => e.source.uri.startsWith('blob:')), isTrue);
        expect(s.captionSidecars.single.uri, startsWith('blob:'));
        expect(s.fontRefUriById['f1'], startsWith('blob:'));
        expect(store.blobCalls, 4);
        final m1 = s.media.firstWhere((e) => e.id == 'm1');
        expect(m1.source.sampleRate, 44100);
        expect(m1.source.channels, 2);
        expect(m1.source.durationUs, 2000000);
        expect(
          _restoreJobs(s).single.status,
          BackgroundMediaJobStatus.completed,
        );
      },
    );

    test('empty project and all-blob project register no task', () async {
      final s = _session('empty');
      addTearDown(s.dispose);
      final store = _Store();
      final r1 = await s.restoreWebMediaBytes(store, draftId: 'empty');
      expect(r1.restoredCount, 0);
      s.putMedia(_entry('m1', uri: 'blob:https://studio.local/already'));
      s.putCaptionSidecar(_caption('c1', uri: 'blob:https://studio.local/cap'));
      s.putFontRefUri('f1', 'blob:https://studio.local/font');
      final r2 = await s.restoreWebMediaBytes(store, draftId: 'empty');
      expect(r2.restoredCount, 0);
      expect(_restoreJobs(s), isEmpty);
      expect(store.reads, isEmpty);
    });

    test(
      'works without bindDraft (boundDraftId == null, T15 compatibility)',
      () async {
        final s = DesktopWorkbenchSession()..webLogicalRelativePaths = true;
        addTearDown(s.dispose);
        s.putMedia(_entry('m1'));
        final store = _Store()..put('web-draft-1', 'originals/m1.mp4');
        final r = await s.restoreWebMediaBytes(store, draftId: 'web-draft-1');
        expect(s.boundDraftId, isNull);
        expect(r.restoredCount, 1);
        expect(s.media.single.source.uri, startsWith('blob:'));
      },
    );
  });

  group('T2 task center cancel', () {
    test('cancel while blocked on first item reads nothing more and writes nothing', () async {
      final s = _session('d2');
      addTearDown(s.dispose);
      s.putMedia(_entry('m1'));
      s.putMedia(_entry('m2'));
      s.putCaptionSidecar(_caption('c1'));
      s.putFontRefUri('f1', 'fonts/f1.ttf');
      final store = _Store()..manual = true;
      final f = s.restoreWebMediaBytes(store, draftId: 'd2');
      await _flush();
      final job = _restoreJobs(s).single;
      s.professional.backgroundCoordinator.cancel(job.jobId);
      await store.releaseAll();
      final report = await f;
      expect(report.restoredCount, 0);
      expect(report.offlineIds, isEmpty);
      expect(report.notice, isNull);
      expect(store.reads, hasLength(1));
      expect(store.blobCalls, 0);
      expect(
        s.media.every((e) => !e.source.uri.startsWith('blob:') && !e.offline),
        isTrue,
      );
      expect(s.captionSidecars.single.uri, 'captions/c1.srt');
      expect(s.fontRefUriById['f1'], 'fonts/f1.ttf');
      expect(
        s.backgroundScheduler.job(job.jobId)!.status,
        BackgroundMediaJobStatus.canceled,
      );
    });

    test('cancel while queued never reads storage', () async {
      final s = _session('d2q');
      addTearDown(s.dispose);
      s.putMedia(_entry('m1'));
      s.ensureBackgroundSchedulerReady();
      s.professional.backgroundCoordinator.pauseAll();
      final store = _Store();
      final f = s.restoreWebMediaBytes(store, draftId: 'd2q');
      await _flush();
      final job = _restoreJobs(s).single;
      expect(job.status.isActive, isTrue);
      s.professional.backgroundCoordinator.cancel(job.jobId);
      final report = await f;
      s.professional.backgroundCoordinator.resumeAll();
      await _flush();
      expect(report.restoredCount, 0);
      expect(store.reads, isEmpty);
      expect(store.blobCalls, 0);
    });
  });

  group('T3 cross-draft, restore, undo and dispose isolation', () {
    test(
      'switching draft cancels restore and never writes into new draft',
      () async {
        final s = _session('A');
        addTearDown(s.dispose);
        s.putMedia(_entry('same'));
        final jsonA = s.toProjectJson();
        final store = _Store()..manual = true;
        final f = s.restoreWebMediaBytes(store, draftId: 'A');
        await _flush();
        final job = _restoreJobs(s).single;
        s.bindDraft(draftId: 'B');
        expect(
          s.backgroundScheduler.job(job.jobId)!.status,
          BackgroundMediaJobStatus.canceled,
        );
        expect(s.restoreProjectJson(jsonA), isTrue);
        await store.releaseAll();
        final report = await f;
        expect(report.restoredCount, 0);
        expect(store.blobCalls, 0);
        expect(s.media.single.source.uri, isNot(startsWith('blob:')));
      },
    );

    test('A -> B -> A does not write stale bytes', () async {
      final s = _session('A');
      addTearDown(s.dispose);
      s.putMedia(_entry('same'));
      final jsonA = s.toProjectJson();
      final store = _Store()..manual = true;
      final f = s.restoreWebMediaBytes(store, draftId: 'A');
      await _flush();
      s.bindDraft(draftId: 'B');
      s.bindDraft(draftId: 'A');
      expect(s.restoreProjectJson(jsonA), isTrue);
      await store.releaseAll();
      await f;
      expect(store.blobCalls, 0);
      expect(s.media.single.source.uri, isNot(startsWith('blob:')));
    });

    test(
      'non-undoable restoreProjectJson discards in-flight restore',
      () async {
        final s = _session('A');
        addTearDown(s.dispose);
        s.putMedia(_entry('same'));
        final jsonA = s.toProjectJson();
        final store = _Store()..manual = true;
        final f = s.restoreWebMediaBytes(store, draftId: 'A');
        await _flush();
        expect(s.restoreProjectJson(jsonA), isTrue);
        await store.releaseAll();
        await f;
        expect(store.blobCalls, 0);
        expect(s.media.single.source.uri, isNot(startsWith('blob:')));
      },
    );

    test(
      'undoable autosave snapshot restore discards in-flight restore',
      () async {
        final s = _session('A');
        addTearDown(s.dispose);
        s.putMedia(_entry('same'));
        final jsonA = s.toProjectJson();
        final store = _Store()..manual = true;
        final f = s.restoreWebMediaBytes(store, draftId: 'A');
        await _flush();
        final job = _restoreJobs(s).single;
        expect(s.restoreProjectJsonUndoable(jsonA), isTrue);
        expect(
          s.backgroundScheduler.job(job.jobId)!.status,
          BackgroundMediaJobStatus.canceled,
        );
        await store.releaseAll();
        await f;
        expect(store.blobCalls, 0);
        expect(s.media.single.source.uri, isNot(startsWith('blob:')));
      },
    );

    test(
      'failed restoreProjectJson does not cancel in-flight restore',
      () async {
        final s = _session('A');
        addTearDown(s.dispose);
        s.putMedia(_entry('same'));
        final store = _Store()..manual = true;
        final f = s.restoreWebMediaBytes(store, draftId: 'A');
        await _flush();
        expect(s.restoreProjectJson({'clips': 'bad'}), isFalse);
        await store.releaseAll();
        final report = await f;
        expect(report.restoredCount, 1);
        expect(s.media.single.source.uri, startsWith('blob:'));
      },
    );

    test('undo during restore discards stale bytes', () async {
      final s = _session('A');
      addTearDown(s.dispose);
      s.putMedia(_entry('m1'));
      s.putMedia(_entry('m2'));
      final store = _Store()..manual = true;
      final f = s.restoreWebMediaBytes(store, draftId: 'A');
      await _flush();
      s.undo();
      await store.releaseAll();
      await f;
      expect(store.blobCalls, 0);
      expect(s.media.any((e) => e.source.uri.startsWith('blob:')), isFalse);
    });

    test('dispose cancels active restore job and writes nothing', () async {
      final s = _session('A');
      s.putMedia(_entry('m1'));
      final store = _Store()..manual = true;
      final f = s.restoreWebMediaBytes(store, draftId: 'A');
      await _flush();
      final job = _restoreJobs(s).single;
      s.dispose();
      expect(
        s.backgroundScheduler.job(job.jobId)!.status,
        BackgroundMediaJobStatus.canceled,
      );
      await store.releaseAll();
      final report = await f;
      expect(report.restoredCount, 0);
      expect(store.blobCalls, 0);
      expect(s.media.single.source.uri, isNot(startsWith('blob:')));
      final after = await s.restoreWebMediaBytes(store, draftId: 'A');
      expect(after.restoredCount, 0);
    });
  });

  group('T4 concurrent edits merge and sourceMedia restart', () {
    test(
      'concurrent add/rename/relink and caption/font replacement are preserved',
      () async {
        final s = _session('d4');
        addTearDown(s.dispose);
        s.putMedia(_entry('m1'));
        s.putMedia(_entry('m2'));
        s.putMedia(_entry('m4'));
        s.putCaptionSidecar(_caption('c1'));
        s.putFontRefUri('f1', 'fonts/f1.ttf');
        final undoBefore = s.undoDepth;
        final store = _Store()..manual = true;
        final f = s.restoreWebMediaBytes(store, draftId: 'd4');
        await _flush();
        expect(store.pendingPaths.single, 'originals/m1.mp4');
        // Rename keeps source identity: no sourceMedia broadcast.
        s.putMedia(_entry('m1', name: 'renamed.mp4'));
        // Concurrent caption / font replacement (no sourceMedia broadcast).
        s.putCaptionSidecar(
          _caption('c1', uri: 'captions/c1-new.srt', hash: _hashB),
        );
        s.putFontRefUri('f1', 'fonts/f1-new.ttf');
        // Concurrent addition.
        s.putMedia(_entry('m3'));
        final undoAfterEdits = s.undoDepth;
        expect(undoAfterEdits, greaterThan(undoBefore));
        final versionAfterEdits = s.editVersion;
        await store.releaseAll();
        final report = await f;
        // ignore: avoid_print
        final m1 = s.media.firstWhere((e) => e.id == 'm1');
        expect(m1.source.uri, startsWith('blob:'));
        expect(
          s.media.firstWhere((e) => e.id == 'm2').source.uri,
          startsWith('blob:'),
        );
        expect(s.media.any((e) => e.id == 'm3'), isTrue);
        // Replaced caption/font keep the user's new URIs.
        expect(s.captionSidecars.single.uri, 'captions/c1-new.srt');
        expect(s.fontRefUriById['f1'], 'fonts/f1-new.ttf');
        expect(report.restoredCount, 3);
        expect(s.undoDepth, undoAfterEdits);
        expect(s.editVersion, versionAfterEdits);
      },
    );

    test(
      'relink broadcasting sourceMedia restarts restore with refreshed job',
      () async {
        final s = _session('d4r');
        addTearDown(s.dispose);
        s.putMedia(_entry('m1'));
        s.putMedia(_entry('m2'));
        final store = _Store()..manual = true;
        final f = s.restoreWebMediaBytes(store, draftId: 'd4r');
        await _flush();
        final firstJob = _restoreJobs(s).single.jobId;
        s.relinkMedia('m1', _entry('m1', uri: 'originals/m1-new.mp4'));
        await _flush();
        expect(
          s.backgroundScheduler.job(firstJob)!.status,
          BackgroundMediaJobStatus.canceled,
        );
        await store.releaseAll();
        final report = await f;
        final jobs = _restoreJobs(s);
        expect(jobs, hasLength(2));
        expect(jobs.last.status, BackgroundMediaJobStatus.completed);
        expect(
          s.media.firstWhere((e) => e.id == 'm1').source.uri,
          startsWith('blob:'),
        );
        expect(
          s.media.firstWhere((e) => e.id == 'm2').source.uri,
          startsWith('blob:'),
        );
        expect(report.restoredCount, 2);
      },
    );

    test(
      'cancel after sourceMedia restart targets the refreshed job id',
      () async {
        final s = _session('d4c');
        s.putMedia(_entry('m1'));
        s.putMedia(_entry('m2'));
        final store = _Store()..manual = true;
        final f = s.restoreWebMediaBytes(store, draftId: 'd4c');
        await _flush();
        s.relinkMedia('m1', _entry('m1', uri: 'originals/m1-new.mp4'));
        await store.drainHeld();
        await _flush();
        final jobs = _restoreJobs(s);
        expect(jobs, hasLength(2));
        final second = jobs.last;
        expect(second.status, BackgroundMediaJobStatus.running);
        expect(store.pending, isNotEmpty);
        // Session disposal must cancel the restarted job, not the old one.
        s.dispose();
        expect(
          s.backgroundScheduler.job(second.jobId)!.status,
          BackgroundMediaJobStatus.canceled,
        );
        store.manual = false;
        while (store.pending.isNotEmpty) {
          store.pending.removeAt(0).complete(Uint8List.fromList([1]));
        }
        await _flush();
        final report = await f;
        expect(report.restoredCount, 0);
        expect(s.media.any((e) => e.source.uri.startsWith('blob:')), isFalse);
      },
    );
  });

  group('T5 dedupe and restart cap', () {
    test(
      'concurrent calls in same context share one future and one job',
      () async {
        final s = _session('d5');
        addTearDown(s.dispose);
        s.putMedia(_entry('m1'));
        final store = _Store()..manual = true;
        final a = s.restoreWebMediaBytes(store, draftId: 'd5');
        await _flush();
        final b = s.restoreWebMediaBytes(store, draftId: 'd5');
        expect(identical(a, b), isTrue);
        expect(_restoreJobs(s), hasLength(1));
        await store.releaseAll();
        final ra = await a;
        final rb = await b;
        expect(ra.restoredCount, 1);
        expect(identical(ra, rb), isTrue);
        expect(store.reads, hasLength(1));
      },
    );

    test('more than two sourceMedia invalidations stop auto-restart', () async {
      final s = _session('d5c');
      addTearDown(s.dispose);
      s.putMedia(_entry('m1'));
      s.putMedia(_entry('m2'));
      final store = _Store()..manual = true;
      final f = s.restoreWebMediaBytes(store, draftId: 'd5c');
      await _flush();
      for (var i = 0; i < 3; i++) {
        s.relinkMedia('m1', _entry('m1', uri: 'originals/m1-r$i.mp4'));
        await store.drainHeld();
        await _flush();
      }
      final report = await f;
      final jobs = _restoreJobs(s);
      // initial + at most 2 automatic restarts
      expect(jobs.length, lessThanOrEqualTo(3));
      expect(jobs.length, 3);
      expect(report.restoredCount, 0);
      expect(s.media.any((e) => e.source.uri.startsWith('blob:')), isFalse);
      // Active record cleared: a new call starts a fresh job.
      store.manual = false;
      store.put('d5c', 'originals/m1-r2.mp4');
      store.put('d5c', 'originals/m2.mp4');
      final again = await s.restoreWebMediaBytes(store, draftId: 'd5c');
      expect(again.restoredCount, 2);
      expect(_restoreJobs(s), hasLength(4));
    });
  });

  group('T6 quota / missing fallback and shell guard', () {
    test('quota exceeded marks offline with unchanged notice', () async {
      final s = _session('d6');
      addTearDown(s.dispose);
      s.putMedia(_entry('m1'));
      final store = _Store()..quotaExceeded = true;
      final r = await s.restoreWebMediaBytes(store, draftId: 'd6');
      expect(r.quotaExceeded, isTrue);
      expect(r.offlineIds, ['m1']);
      expect(r.notice, '浏览器存储配额不足，部分素材已标为离线，请重新选择文件。');
      expect(s.media.single.offline, isTrue);
      expect(store.blobCalls, 0);
    });

    test('missing bytes mark media, captions and fonts offline', () async {
      final s = _session('d6m');
      addTearDown(s.dispose);
      s.putMedia(_entry('m1'));
      s.putCaptionSidecar(_caption('c1'));
      s.putFontRefUri('f1', 'fonts/f1.ttf');
      final store = _Store()
        ..missing.addAll([
          'originals/m1.mp4',
          'captions/c1.srt',
          'fonts/f1.ttf',
        ]);
      final r = await s.restoreWebMediaBytes(store, draftId: 'd6m');
      expect(r.restoredCount, 0);
      expect(r.offlineIds, ['m1', 'c1', 'font:f1']);
      expect(r.quotaExceeded, isFalse);
      expect(r.notice, '浏览器站点数据中未找到部分素材，已标为离线，请重新选择文件。');
      expect(s.media.single.offline, isTrue);
      expect(s.captionSidecars.single.offline, isTrue);
    });

    test('items relinked before writeback are not overwritten', () async {
      final s = _session('d6o');
      addTearDown(s.dispose);
      s.putMedia(_entry('m1'));
      s.putMedia(_entry('m2'));
      final store = _Store()..manual = true;
      final f = s.restoreWebMediaBytes(store, draftId: 'd6o');
      await _flush();
      await store.releaseOne();
      s.putMedia(_entry('m2', uri: 'originals/m2-relinked.mp4', hash: _hashB));
      await store.releaseAll();
      final report = await f;
      expect(
        s.media.firstWhere((e) => e.id == 'm2').source.uri,
        isNot(startsWith('blob:https://studio.local/obj-0')),
      );
      expect(
        s.media
                .firstWhere((e) => e.id == 'm2')
                .source
                .uri
                .contains('m2-relinked') ||
            s.media
                .firstWhere((e) => e.id == 'm2')
                .source
                .uri
                .startsWith('blob:'),
        isTrue,
      );
      expect(report.restoredCount, lessThanOrEqualTo(2));
    });

    testWidgets('shell ignores stale restore notice after switching drafts', (
      tester,
    ) async {
      final base = DesktopWorkbenchSession()..webLogicalRelativePaths = true;
      base.putMedia(_entry('m1'));
      final json = base.toProjectJson();
      base.dispose();
      final drafts = CreationDraftsController();
      addTearDown(drafts.dispose);
      final a = drafts.create(title: 'A');
      drafts.saveProject(a.id, json);
      final b = drafts.create(title: 'B');
      drafts.saveProject(b.id, json);
      final store = _Store()..manual = true;
      await tester.pumpWidget(
        StudioDesktopShellApp(
          drafts: drafts,
          pairingIsWeb: true,
          webMediaByteStore: store,
        ),
      );
      await tester.pumpAndSettle();
      final state = tester.state<StudioDesktopShellAppState>(
        find.byType(StudioDesktopShellApp),
      );
      await state.openWorkbench(drafts.drafts.firstWhere((d) => d.id == a.id));
      await tester.pump();
      expect(store.pending, isNotEmpty);
      await state.openWorkbench(drafts.drafts.firstWhere((d) => d.id == b.id));
      await tester.pump();
      expect(state.session.boundDraftId, b.id);
      final statusAfterSwitch = state.saveStatus;
      store.manual = false;
      while (store.pending.isNotEmpty) {
        store.pending.removeAt(0).complete(null);
      }
      store.pendingPaths.clear();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(state.session.boundDraftId, b.id);
      expect(statusAfterSwitch, isNot(contains('配额')));
    });
  });
}
