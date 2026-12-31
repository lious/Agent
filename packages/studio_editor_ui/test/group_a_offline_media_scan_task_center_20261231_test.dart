import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_editor_ui/ai_project_writeback.dart';
import 'package:studio_editor_ui/collab_edit_panel.dart';
import 'package:studio_editor_ui/collab_session_bind.dart';
import 'package:studio_editor_ui/creation_drafts.dart';
import 'package:studio_editor_ui/media_bin_panel.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_media_cache/studio_media_cache.dart';

const _hashA = 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
const _hashB = 'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb';
const _hashC = 'cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc';

MediaBinEntry _entry(
  String id, {
  String? uri,
  String hash = _hashA,
  bool offline = false,
  String name = 'clip.mp4',
  List<String> tags = const [],
  List<ProxyArtifact> proxies = const [],
}) => MediaBinEntry(
  source: MediaCacheSource(
    assetId: id,
    sourceHash: hash,
    uri: uri ?? '/media/$id.mp4',
    durationUs: 2000000,
    sampleRate: 48000,
    channels: 2,
  ),
  name: name,
  type: MediaBinType.video,
  offline: offline,
  tags: tags,
  proxies: proxies,
);

WorkbenchCaptionSidecar _caption(String id, {String? uri, bool offline = false}) =>
    WorkbenchCaptionSidecar(
      id: id,
      uri: uri ?? '/captions/$id.srt',
      format: 'srt',
      hash: _hashC,
      offline: offline,
    );

Future<void> _flush([int rounds = 12]) async {
  for (var i = 0; i < rounds; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

List<BackgroundMediaJob> _scanJobs(DesktopWorkbenchSession s) => [
  for (final j in s.backgroundScheduler.snapshot().jobs)
    if (j.metadata['operation'] == 'offline_media_scan') j,
];

/// Host existence check whose completion can be controlled per call.
final class _Probe {
  _Probe({Set<String> missing = const {}, this.manual = true})
    : missing = {...missing};

  final Set<String> missing;
  bool manual;
  final List<String> calls = [];
  final List<Completer<bool>> pending = [];
  final List<String> pendingUris = [];
  Object? throwOn;

  Future<bool> call(String uri) {
    calls.add(uri);
    if (throwOn != null) return Future<bool>.error(throwOn!);
    if (!manual) return Future<bool>.value(!missing.contains(uri));
    final c = Completer<bool>();
    pending.add(c);
    pendingUris.add(uri);
    return c.future;
  }

  Future<void> releaseOne({bool? value}) async {
    final c = pending.removeAt(0);
    final uri = pendingUris.removeAt(0);
    c.complete(value ?? !missing.contains(uri));
    await _flush();
  }

  Future<void> releaseAll() async {
    manual = false;
    while (pending.isNotEmpty) {
      await releaseOne();
    }
  }
}

DesktopWorkbenchSession _session(String draft) =>
    DesktopWorkbenchSession()..bindDraft(draftId: draft);

String _enqueueUserExport(DesktopWorkbenchSession session) {
  session.ensureBackgroundSchedulerReady();
  final nowUtc = session.backgroundSchedulerClock().toUtc();
  final res = session.backgroundScheduler.enqueue(
    BackgroundMediaJobRequest(
      fingerprint: 'export:user:${nowUtc.microsecondsSinceEpoch}',
      priority: MediaJobPriority.playheadDirtyPrerender,
      kind: BackgroundTaskKind.exportRender,
      userInitiated: true,
      estimatedBytes: 1024 * 1024,
      createdAt: nowUtc,
      metadata: const {'titleZh': '用户导出'},
    ),
  );
  session.backgroundScheduler.setUserExportActive(true);
  session.professional.backgroundCoordinator.reconcileWithScheduler();
  return res.job.jobId;
}

void _finishUserExport(DesktopWorkbenchSession session, String exportJobId) {
  final job = session.backgroundScheduler.job(exportJobId);
  if (job != null && job.status.isActive) {
    if (job.status == BackgroundMediaJobStatus.running) {
      session.backgroundScheduler.complete(exportJobId);
    } else {
      session.backgroundScheduler.cancel(exportJobId);
    }
  }
  session.backgroundScheduler.setUserExportActive(false);
  session.professional.backgroundCoordinator.reconcileWithScheduler();
}

void main() {
  group('T1 entry points, registration and progress', () {
    test('session full scan registers sourceProbe with Chinese title and progress', () async {
      final s = _session('d1');
      addTearDown(s.dispose);
      s.putMedia(_entry('m1'));
      s.putMedia(_entry('m2'));
      s.putCaptionSidecar(_caption('c1'));
      final probe = _Probe(missing: {'/media/m2.mp4', '/captions/c1.srt'});
      final f = s.detectOfflineMedia(probe.call);
      await _flush();
      final jobs = _scanJobs(s);
      expect(jobs, hasLength(1));
      expect(jobs.single.kind, BackgroundTaskKind.sourceProbe);
      expect(jobs.single.metadata['titleZh'], '检测离线素材与字幕');
      expect(jobs.single.metadata['trigger'], 'auto');
      expect(jobs.single.status, BackgroundMediaJobStatus.running);
      await probe.releaseOne();
      expect(s.backgroundScheduler.job(jobs.single.jobId)!.progress, closeTo(1 / 3, 1e-9));
      await probe.releaseAll();
      await f;
      expect(s.media.firstWhere((e) => e.id == 'm1').offline, isFalse);
      expect(s.media.firstWhere((e) => e.id == 'm2').offline, isTrue);
      expect(s.captionSidecars.single.offline, isTrue);
      expect(_scanJobs(s).single.status, BackgroundMediaJobStatus.completed);
    });

    test('empty project registers no task', () async {
      final s = _session('empty');
      addTearDown(s.dispose);
      await s.detectOfflineMedia((_) async => false);
      expect(_scanJobs(s), isEmpty);
    });

    testWidgets('media bin auto mount and button register media-only scans', (tester) async {
      final s = _session('bin');
      addTearDown(s.dispose);
      s.putMedia(_entry('m1'));
      final probe = _Probe(missing: {'/media/m1.mp4'}, manual: false);
      await tester.pumpWidget(
        MaterialApp(home: Scaffold(body: MediaBinPanel(session: s, exists: probe.call))),
      );
      await tester.pumpAndSettle();
      var jobs = _scanJobs(s);
      expect(jobs, hasLength(1));
      expect(jobs.single.metadata['titleZh'], '检测离线素材');
      expect(jobs.single.metadata['trigger'], 'auto');
      expect(s.media.single.offline, isTrue);
      expect(probe.calls, hasLength(1));

      await tester.tap(find.text('检测离线'));
      await tester.pumpAndSettle();
      jobs = _scanJobs(s);
      expect(jobs, hasLength(2));
      expect(jobs.last.metadata['trigger'], 'manual');
      expect(jobs.last.metadata['titleZh'], '检测离线素材');
      expect(probe.calls, hasLength(2));
    });

    testWidgets('opening a draft from the shell registers a full scan', (tester) async {
      final base = _session('src')..projectRoot = '/sandbox/A/d1';
      base.putMedia(_entry('m1', uri: '/sandbox/A/d1/originals/m1.mp4'));
      base.putCaptionSidecar(_caption('c1'));
      final json = base.toProjectJson();
      base.dispose();
      final drafts = CreationDraftsController();
      addTearDown(drafts.dispose);
      final draft = drafts.create(title: 'D');
      drafts.saveProject(draft.id, json);
      await tester.pumpWidget(
        StudioDesktopShellApp(
          drafts: drafts,
          projectRootForDraft: (id) => '/sandbox/A/d1',
          mediaExists: (uri) async => false,
        ),
      );
      await tester.pumpAndSettle();
      final state = tester.state<StudioDesktopShellAppState>(find.byType(StudioDesktopShellApp));
      await state.openWorkbench(drafts.drafts.firstWhere((d) => d.id == draft.id));
      await tester.pumpAndSettle();
      final jobs = _scanJobs(state.session);
      expect(jobs, hasLength(1));
      expect(jobs.single.metadata['titleZh'], '检测离线素材与字幕');
      expect(state.session.media.single.offline, isTrue);
      expect(state.session.captionSidecars.single.offline, isTrue);
    });
  });

  group('T2 merging', () {
    test('overlapping identical full scans share one job; media-only shares full', () async {
      final s = _session('d2');
      addTearDown(s.dispose);
      s.putMedia(_entry('m1'));
      s.putCaptionSidecar(_caption('c1'));
      final probe = _Probe();
      final full = s.detectOfflineMedia(probe.call);
      await _flush();
      final again = s.detectOfflineMedia(probe.call);
      final mediaOnly = s.detectOfflineMedia(probe.call, includeCaptionSidecars: false);
      expect(identical(full, again), isTrue);
      expect(identical(full, mediaOnly), isTrue);
      expect(_scanJobs(s), hasLength(1));
      await probe.releaseAll();
      await Future.wait([full, again, mediaOnly]);
      expect(probe.calls, hasLength(2));
    });

    test('media-only scan upgraded to full scan checks captions too', () async {
      final s = _session('d2u');
      addTearDown(s.dispose);
      s.putMedia(_entry('m1'));
      s.putCaptionSidecar(_caption('c1'));
      final probe = _Probe(missing: {'/media/m1.mp4', '/captions/c1.srt'});
      final mediaOnly = s.detectOfflineMedia(probe.call, includeCaptionSidecars: false);
      await _flush();
      expect(probe.pending, hasLength(1));
      final full = s.detectOfflineMedia(probe.call);
      await _flush();
      await mediaOnly; // upgrade cancellation completes normally
      await probe.releaseAll();
      await full;
      expect(s.media.single.offline, isTrue);
      expect(s.captionSidecars.single.offline, isTrue);
      final jobs = _scanJobs(s);
      expect(jobs, hasLength(2));
      expect(jobs.first.status, BackgroundMediaJobStatus.canceled);
      expect(jobs.last.metadata['titleZh'], '检测离线素材与字幕');
      expect(jobs.last.status, BackgroundMediaJobStatus.completed);
    });

    test('completed scan is not reused; manual re-detect checks disk again', () async {
      final s = _session('d2r');
      addTearDown(s.dispose);
      s.putMedia(_entry('m1'));
      final missing = <String>{'/media/m1.mp4'};
      final probe = _Probe(missing: missing, manual: false);
      await s.detectOfflineMedia(probe.call, includeCaptionSidecars: false);
      expect(s.media.single.offline, isTrue);
      probe.missing.clear();
      await s.detectOfflineMedia(probe.call, includeCaptionSidecars: false, userInitiated: true);
      expect(s.media.single.offline, isFalse);
      expect(probe.calls, hasLength(2));
    });
  });

  group('T3 cross-draft isolation', () {
    for (final stage in ['media', 'caption']) {
      test('switching draft while stopped in $stage stage leaves new draft untouched', () async {
        final s = _session('A');
        addTearDown(s.dispose);
        s.putMedia(_entry('same', uri: '/shared/x.mp4'));
        s.putCaptionSidecar(_caption('cap', uri: '/shared/x.srt'));
        final jsonA = s.toProjectJson();
        final probe = _Probe(missing: {'/shared/x.mp4', '/shared/x.srt'});
        final f = s.detectOfflineMedia(probe.call);
        await _flush();
        if (stage == 'caption') await probe.releaseOne();
        s.bindDraft(draftId: 'B');
        expect(s.restoreProjectJson(jsonA), isTrue);
        await probe.releaseAll();
        await f;
        expect(s.media.single.offline, isFalse);
        expect(s.captionSidecars.single.offline, isFalse);
      });
    }

    test('A -> B -> A does not write stale results', () async {
      final s = _session('A');
      addTearDown(s.dispose);
      s.putMedia(_entry('same', uri: '/shared/x.mp4'));
      final jsonA = s.toProjectJson();
      final probe = _Probe(missing: {'/shared/x.mp4'});
      final f = s.detectOfflineMedia(probe.call);
      await _flush();
      s.bindDraft(draftId: 'B');
      s.bindDraft(draftId: 'A');
      expect(s.restoreProjectJson(jsonA), isTrue);
      await probe.releaseAll();
      await f;
      expect(s.media.single.offline, isFalse);
    });

    test('re-restoring the same draft discards the old scan', () async {
      final s = _session('A');
      addTearDown(s.dispose);
      s.putMedia(_entry('same', uri: '/shared/x.mp4'));
      final jsonA = s.toProjectJson();
      final probe = _Probe(missing: {'/shared/x.mp4'});
      final f = s.detectOfflineMedia(probe.call);
      await _flush();
      expect(s.restoreProjectJson(jsonA), isTrue);
      await probe.releaseAll();
      await f;
      expect(s.media.single.offline, isFalse);
    });

    test('project root change discards the old scan', () async {
      final s = _session('A')..projectRoot = '/root/one';
      addTearDown(s.dispose);
      s.putMedia(_entry('same', uri: '/shared/x.mp4'));
      final probe = _Probe(missing: {'/shared/x.mp4'});
      final f = s.detectOfflineMedia(probe.call);
      await _flush();
      s.projectRoot = '/root/two';
      await probe.releaseAll();
      await f;
      expect(s.media.single.offline, isFalse);
    });
  });

  group('T4 concurrent edits and sourceMedia broadcasts', () {
    test('rename/tags edits and additions during scan are preserved', () async {
      final s = _session('d4');
      addTearDown(s.dispose);
      s.putMedia(_entry('m1'));
      s.putMedia(_entry('m2'));
      final probe = _Probe(missing: {'/media/m1.mp4', '/media/m2.mp4'});
      final f = s.detectOfflineMedia(probe.call, includeCaptionSidecars: false);
      await _flush();
      s.putMedia(_entry('m1', name: 'renamed.mp4', tags: ['t']));
      s.putMedia(_entry('m3')); // added during scan
      await probe.releaseAll();
      await f;
      final m1 = s.media.firstWhere((e) => e.id == 'm1');
      expect(m1.name, 'renamed.mp4');
      expect(m1.tags, ['t']);
      expect(m1.offline, isTrue);
      expect(s.media.firstWhere((e) => e.id == 'm2').offline, isTrue);
      expect(s.media.firstWhere((e) => e.id == 'm3').offline, isFalse);
    });

    test('relink broadcasting sourceMedia auto-restarts and writes back unchanged media', () async {
      final s = _session('d4r');
      addTearDown(s.dispose);
      s.putMedia(_entry('m1', offline: true));
      s.putMedia(_entry('m2'));
      s.putCaptionSidecar(_caption('c1'));
      final probe = _Probe(missing: {'/media/m2.mp4', '/captions/c1.srt'});
      final f = s.detectOfflineMedia(probe.call);
      await _flush();
      expect(probe.pending, hasLength(1));
      s.relinkMedia('m1', _entry('m1', uri: '/media/m1-new.mp4'));
      await _flush();
      await probe.releaseAll();
      await f;
      expect(s.media.firstWhere((e) => e.id == 'm1').source.uri, '/media/m1-new.mp4');
      expect(s.media.firstWhere((e) => e.id == 'm1').offline, isFalse);
      expect(s.media.firstWhere((e) => e.id == 'm2').offline, isTrue);
      expect(s.captionSidecars.single.offline, isTrue);
      final jobs = _scanJobs(s);
      expect(jobs.length, 2);
      expect(jobs.first.status, BackgroundMediaJobStatus.canceled);
      expect(jobs.last.status, BackgroundMediaJobStatus.completed);
      expect(jobs.map((j) => j.fingerprint).toSet(), hasLength(2));
    });

    test('replace broadcasting sourceMedia auto-restarts the scan', () async {
      final s = _session('d4p');
      addTearDown(s.dispose);
      s.putMedia(_entry('m1'));
      s.putMedia(_entry('m2'));
      final probe = _Probe(missing: {'/media/m2.mp4'});
      final f = s.detectOfflineMedia(probe.call, includeCaptionSidecars: false);
      await _flush();
      s.replaceMedia('m1', _entry('m1', uri: '/media/m1-repl.mp4', hash: _hashB));
      await _flush();
      await probe.releaseAll();
      await f;
      expect(s.media.firstWhere((e) => e.id == 'm2').offline, isTrue);
      expect(_scanJobs(s).last.status, BackgroundMediaJobStatus.completed);
    });
  });

  group('T5 cancel, failure, preemption, dispose', () {
    test('cancel while running writes nothing and completes normally', () async {
      final s = _session('d5');
      addTearDown(s.dispose);
      s.putMedia(_entry('m1'));
      final probe = _Probe(missing: {'/media/m1.mp4'});
      final f = s.detectOfflineMedia(probe.call);
      await _flush();
      final job = _scanJobs(s).single;
      s.professional.backgroundCoordinator.cancel(job.jobId);
      await probe.releaseAll();
      await f;
      expect(s.media.single.offline, isFalse);
      expect(s.backgroundScheduler.job(job.jobId)!.status, BackgroundMediaJobStatus.canceled);
    });

    test('cancel while queued writes nothing', () async {
      final s = _session('d5q');
      addTearDown(s.dispose);
      s.putMedia(_entry('m1'));
      s.ensureBackgroundSchedulerReady();
      s.professional.backgroundCoordinator.pauseAll();
      final probe = _Probe(missing: {'/media/m1.mp4'}, manual: false);
      final f = s.detectOfflineMedia(probe.call);
      await _flush();
      final job = _scanJobs(s).single;
      expect(job.status.isActive, isTrue);
      expect(job.status, isNot(BackgroundMediaJobStatus.running));
      s.professional.backgroundCoordinator.cancel(job.jobId);
      await f;
      s.professional.backgroundCoordinator.resumeAll();
      await _flush();
      expect(probe.calls, isEmpty);
      expect(s.media.single.offline, isFalse);
    });

    test('host failure marks job failed and keeps state', () async {
      final s = _session('d5f');
      addTearDown(s.dispose);
      s.putMedia(_entry('m1'));
      final probe = _Probe(manual: false)..throwOn = StateError('disk');
      await expectLater(s.detectOfflineMedia(probe.call), throwsStateError);
      expect(s.media.single.offline, isFalse);
      expect(_scanJobs(s).single.status, BackgroundMediaJobStatus.failed);
    });

    test('export preemption then resume completes; old run cannot overwrite', () async {
      final s = _session('d5p');
      addTearDown(s.dispose);
      s.putMedia(_entry('m1'));
      final probe = _Probe(missing: {'/media/m1.mp4'});
      final f = s.detectOfflineMedia(probe.call, includeCaptionSidecars: false);
      await _flush();
      expect(probe.pending, hasLength(1));
      final exportId = _enqueueUserExport(s);
      await _flush();
      // Old execution returns after preemption.
      probe.pending.removeAt(0).complete(true);
      probe.pendingUris.removeAt(0);
      await _flush();
      expect(s.media.single.offline, isFalse);
      _finishUserExport(s, exportId);
      await _flush();
      await probe.releaseAll();
      await f;
      expect(s.media.single.offline, isTrue);
    });

    test('disposing the session stops writeback', () async {
      final s = _session('d5d');
      s.putMedia(_entry('m1'));
      final probe = _Probe(missing: {'/media/m1.mp4'});
      final f = s.detectOfflineMedia(probe.call);
      await _flush();
      s.dispose();
      await probe.releaseAll();
      await f;
      expect(s.media.single.offline, isFalse);
    });
  });

  group('T6 open draft and collaboration', () {
    testWidgets('paused scheduler does not block collab rebind; resume completes scan', (tester) async {
      final base = _session('src')..projectRoot = '/sandbox/A/d1';
      base.putMedia(_entry('m1', uri: '/sandbox/A/d1/originals/m1.mp4'));
      final json = base.toProjectJson();
      base.dispose();
      final drafts = CreationDraftsController();
      addTearDown(drafts.dispose);
      final draft = drafts.create(title: 'D');
      drafts.saveProject(draft.id, json);
      var binds = 0;
      await tester.pumpWidget(
        StudioDesktopShellApp(
          drafts: drafts,
          projectRootForDraft: (id) => '/sandbox/A/d1',
          mediaExists: (uri) async => false,
          bindCollabSession: (d) async {
            binds++;
            return CollabSessionBinding(port: ProjectCommandCollabPort(MemoryProjectCommandPort(ProjectDocument.empty(namespace: Namespace('studio', 'local', 'scan'), projectId: 'scan', title: 'Scan'))));
          },
        ),
      );
      await tester.pumpAndSettle();
      final state = tester.state<StudioDesktopShellAppState>(find.byType(StudioDesktopShellApp));
      state.session.ensureBackgroundSchedulerReady();
      state.session.professional.backgroundCoordinator.pauseAll();
      await state.openWorkbench(drafts.drafts.firstWhere((d) => d.id == draft.id));
      await tester.pump();
      expect(binds, 1);
      final job = _scanJobs(state.session).single;
      expect(job.status, isNot(BackgroundMediaJobStatus.running));
      expect(state.session.media.single.offline, isFalse);
      state.session.professional.backgroundCoordinator.resumeAll();
      await tester.pumpAndSettle();
      expect(state.session.media.single.offline, isTrue);
    });

    testWidgets('background scan failure produces no unhandled error', (tester) async {
      final base = _session('src')..projectRoot = '/sandbox/A/d1';
      base.putMedia(_entry('m1', uri: '/sandbox/A/d1/originals/m1.mp4'));
      final json = base.toProjectJson();
      base.dispose();
      final drafts = CreationDraftsController();
      addTearDown(drafts.dispose);
      final draft = drafts.create(title: 'D');
      drafts.saveProject(draft.id, json);
      await tester.pumpWidget(
        StudioDesktopShellApp(
          drafts: drafts,
          projectRootForDraft: (id) => '/sandbox/A/d1',
          mediaExists: (uri) async => throw StateError('io'),
        ),
      );
      await tester.pumpAndSettle();
      final state = tester.state<StudioDesktopShellAppState>(find.byType(StudioDesktopShellApp));
      await state.openWorkbench(drafts.drafts.firstWhere((d) => d.id == draft.id));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(_scanJobs(state.session).single.status, BackgroundMediaJobStatus.failed);
    });
  });

  group('T7 undo and UI', () {
    test('scan adds no undo step', () async {
      final s = _session('d7');
      addTearDown(s.dispose);
      s.putMedia(_entry('m1'));
      final before = s.undoDepth;
      final probe = _Probe(missing: {'/media/m1.mp4'}, manual: false);
      await s.detectOfflineMedia(probe.call);
      expect(s.media.single.offline, isTrue);
      expect(s.undoDepth, before);
    });

    test('undo during scan prevents stale writeback', () async {
      final s = _session('d7u');
      addTearDown(s.dispose);
      s.putMedia(_entry('m1'));
      s.putMedia(_entry('m2'));
      final probe = _Probe(missing: {'/media/m1.mp4', '/media/m2.mp4'});
      final f = s.detectOfflineMedia(probe.call, includeCaptionSidecars: false);
      await _flush();
      s.undo();
      await probe.releaseAll();
      await f;
      expect(s.media.any((e) => e.offline), isFalse);
    });

    testWidgets('unmounting media bin lets shared scan finish without errors', (tester) async {
      final s = _session('d7w');
      addTearDown(s.dispose);
      s.putMedia(_entry('m1'));
      final probe = _Probe(missing: {'/media/m1.mp4'});
      await tester.pumpWidget(
        MaterialApp(home: Scaffold(body: MediaBinPanel(session: s, exists: probe.call))),
      );
      await tester.pump();
      expect(probe.pending, hasLength(1));
      await tester.pumpWidget(const MaterialApp(home: SizedBox()));
      probe.pending.removeAt(0).complete(false);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(s.media.single.offline, isTrue);
    });
  });
}
