import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/cross_device_project_handoff_panel.dart';
import 'package:studio_editor_ui/professional_workbench_controller.dart';
import 'package:studio_editor_ui/streaming_archive_panel.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_media_cache/studio_media_cache.dart';

final class _FakeArchivePort implements WorkbenchArchivePort {
  _FakeArchivePort({required this.unpackOutcome});

  WorkbenchArchiveUiOutcome unpackOutcome;
  int unpackCalls = 0;

  @override
  Future<WorkbenchArchiveUiOutcome> pack({
    required Map<String, dynamic> projectJson,
    required String destinationPath,
    required WorkbenchArchiveUiMode mode,
    required WorkbenchArchiveCancelSignal cancelSignal,
    required void Function(WorkbenchArchiveUiProgress progress) onProgress,
    Map<String, String> runtimeSourcePaths = const <String, String>{},
  }) async {
    return WorkbenchArchiveUiOutcome(ok: true, outputPath: destinationPath);
  }

  @override
  Future<WorkbenchArchiveUiOutcome> unpack({
    required String archivePath,
    required String destinationDirectory,
    required WorkbenchArchiveCancelSignal cancelSignal,
    required void Function(WorkbenchArchiveUiProgress progress) onProgress,
  }) async {
    unpackCalls++;
    onProgress(
      const WorkbenchArchiveUiProgress(
        phase: 'unpack',
        entriesCompleted: 1,
        entriesTotal: 1,
      ),
    );
    return unpackOutcome;
  }
}

final class _ControllableRenderQueueStorage implements RenderQueueStoragePort {
  final Map<String, String> savedByRoot = <String, String>{};
  final Map<String, String> unsavedByDraft = <String, String>{};
  final List<String> writeLog = <String>[];

  Future<void> Function(String draftId, String? projectRoot, String jsonText)?
  onWrite;

  @override
  RenderQueueStorageMode storageModeFor({String? projectRoot}) {
    if (projectRoot != null && projectRoot.trim().isNotEmpty) {
      return RenderQueueStorageMode.savedProjectFile;
    }
    return RenderQueueStorageMode.unsavedLocalTemp;
  }

  @override
  Future<String?> readQueueJson({
    required String draftId,
    String? projectRoot,
    bool savedProjectOnly = false,
  }) async {
    if (projectRoot != null && projectRoot.trim().isNotEmpty) {
      final saved = savedByRoot[projectRoot];
      if (saved != null) return saved;
      if (savedProjectOnly) return null;
    }
    return unsavedByDraft[draftId];
  }

  @override
  Future<void> writeQueueJson({
    required String draftId,
    String? projectRoot,
    required String jsonText,
  }) async {
    writeLog.add('$draftId@${projectRoot ?? "unsaved"}');
    if (onWrite != null) {
      await onWrite!(draftId, projectRoot, jsonText);
    }
    if (projectRoot != null && projectRoot.trim().isNotEmpty) {
      savedByRoot[projectRoot] = jsonText;
    } else {
      unsavedByDraft[draftId] = jsonText;
    }
  }

  @override
  Future<bool> migrateUnsavedToProject({
    required String draftId,
    required String projectRoot,
  }) async {
    final unsaved = unsavedByDraft.remove(draftId);
    if (unsaved == null) return false;
    savedByRoot.putIfAbsent(projectRoot, () => unsaved);
    return true;
  }

  Future<void> deleteQueueJson({
    required String draftId,
    String? projectRoot,
  }) async {
    if (projectRoot != null && projectRoot.trim().isNotEmpty) {
      savedByRoot.remove(projectRoot);
    }
    unsavedByDraft.remove(draftId);
  }
}

/// Controllable adopter: records calls and can hold each call open.
final class _Adopter {
  _Adopter({this.manual = false, this.manualRollback = false});

  bool manual;
  bool manualRollback;
  int adoptCalls = 0;
  int commitCalls = 0;
  int rollbackCalls = 0;
  int rollbackFinished = 0;
  final List<Completer<UnpackedArchiveAdoptTransaction>> pending = [];
  final List<Completer<void>> rollbackGates = [];

  UnpackedArchiveAdoptTransaction transaction(String root) =>
      UnpackedArchiveAdoptTransaction(
        projectRoot: root,
        commit: () async => commitCalls++,
        rollback: () async {
          rollbackCalls++;
          if (manualRollback) {
            final gate = Completer<void>();
            rollbackGates.add(gate);
            await gate.future;
          }
          rollbackFinished++;
        },
      );

  Future<UnpackedArchiveAdoptTransaction> call({
    required String unpackedDirectory,
    required String targetProjectRoot,
  }) {
    adoptCalls++;
    if (manual) {
      final c = Completer<UnpackedArchiveAdoptTransaction>();
      pending.add(c);
      return c.future;
    }
    return Future<UnpackedArchiveAdoptTransaction>.value(
      transaction(targetProjectRoot),
    );
  }

  void releaseOne(String root) {
    pending.removeAt(0).complete(transaction(root));
  }

  void releaseRollback() {
    rollbackGates.removeAt(0).complete();
  }
}

Map<String, dynamic> _buildProjectJson({
  required String clipId,
  required String clipLabel,
  required String projectRoot,
}) {
  final sourceSession = DesktopWorkbenchSession()..projectRoot = projectRoot;
  final json = Map<String, dynamic>.from(sourceSession.toProjectJson());
  json['clips'] = <Map<String, dynamic>>[
    <String, dynamic>{
      'id': clipId,
      'assetId': null,
      'trackId': 'video-main',
      'label': clipLabel,
      'startUs': 0,
      'durationUs': 4000000,
      'sourceInUs': 0,
      'rate': 1.0,
      'gainDb': 0.0,
      'muted': false,
      'selected': false,
    },
  ];
  return json;
}

Future<void> _pumpHandoffPanel(
  WidgetTester tester, {
  required DesktopWorkbenchSession session,
  required WorkbenchArchivePort archivePort,
  required String unpackDirectory,
  UnpackedArchiveAdopter? adoptUnpackedArchive,
}) async {
  tester.view.physicalSize = const Size(1280, 960);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeData.dark(),
      home: Scaffold(
        body: SingleChildScrollView(
          child: CrossDeviceProjectHandoffPanel(
            session: session,
            archivePort: archivePort,
            defaultArchivePath: '/tmp/bundle.zip',
            defaultUnpackDirectory: unpackDirectory,
            adoptUnpackedArchive: adoptUnpackedArchive,
            initialStep: CrossDeviceHandoffStep.archive,
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _triggerUnpackInHandoff(WidgetTester tester) async {
  if (find.byKey(StreamingArchivePanel.unpackButtonKey).evaluate().isEmpty) {
    await tester.ensureVisible(find.byKey(StreamingArchivePanel.toggleKey));
    await tester.tap(find.byKey(StreamingArchivePanel.toggleKey));
    await tester.pumpAndSettle();
  }
  await tester.ensureVisible(find.byKey(StreamingArchivePanel.unpackButtonKey));
  await tester.tap(find.byKey(StreamingArchivePanel.unpackButtonKey));
  await tester.pumpAndSettle();
}

Future<void> _tapApply(WidgetTester tester, {bool settle = false}) async {
  final finder = find.byKey(
    CrossDeviceProjectHandoffPanel.applyUnpackedButtonKey,
  );
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
    await tester.pump();
  }
}

bool _applyDisabled(WidgetTester tester) =>
    tester
        .widget<FilledButton>(
          find.byKey(CrossDeviceProjectHandoffPanel.applyUnpackedButtonKey),
        )
        .onPressed ==
    null;

List<BackgroundMediaJob> _adoptJobs(DesktopWorkbenchSession s) => [
  for (final j in s.backgroundScheduler.snapshot().jobs)
    if (j.metadata['operation'] == 'adopt_unpacked_archive') j,
];

_FakeArchivePort _port(String unpackedDir, String clipId) => _FakeArchivePort(
  unpackOutcome: WorkbenchArchiveUiOutcome(
    ok: true,
    outputPath: unpackedDir,
    projectJson: _buildProjectJson(
      clipId: clipId,
      clipLabel: '解包片段 $clipId',
      projectRoot: unpackedDir,
    ),
  ),
);

/// Holds a projectArchive job running so it owns archive:write.
Future<Completer<void>> _holdArchiveLock(
  DesktopWorkbenchSession session,
) async {
  session.ensureBackgroundSchedulerReady();
  final gate = Completer<void>();
  final nowUtc = session.backgroundSchedulerClock().toUtc();
  unawaited(
    session.professional.backgroundCoordinator.runScheduled<void>(
      BackgroundMediaJobRequest(
        fingerprint: 'archive:pack:blocker:${nowUtc.microsecondsSinceEpoch}',
        priority: MediaJobPriority.playheadDirtyPrerender,
        kind: BackgroundTaskKind.projectArchive,
        userInitiated: true,
        writeLocks: const {'archive:write'},
        estimatedBytes: 1024,
        createdAt: nowUtc,
        metadata: const {'operation': 'pack', 'titleZh': '打包工程归档'},
      ),
      (context) => gate.future,
      retryOnFailure: false,
    ),
  );
  // Let the blocker be admitted to running (no real timer: widget-test fake async).
  await Future<void>.microtask(() {});
  return gate;
}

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
  const draftRoot = '/tmp/studio/projects/draft-tc';
  const unpackedDir = '/tmp/studio/archives/unpacked-tc';

  testWidgets('T1: adopt enqueues visible projectArchive job with generation '
      'metadata and completes with one commit', (tester) async {
    final session = DesktopWorkbenchSession()
      ..bindDraft(draftId: 'draft-t1')
      ..projectRoot = draftRoot;
    addTearDown(session.dispose);
    final startGeneration = session.projectGeneration;
    final adopter = _Adopter(manual: true);
    await _pumpHandoffPanel(
      tester,
      session: session,
      archivePort: _port(unpackedDir, 'clip-t1'),
      unpackDirectory: unpackedDir,
      adoptUnpackedArchive: adopter.call,
    );
    await _triggerUnpackInHandoff(tester);
    // Scheduler is not manually initialized by this test before clicking apply.

    await _tapApply(tester);
    final jobs = _adoptJobs(session);
    expect(jobs, hasLength(1));
    final job = jobs.single;
    expect(job.kind, BackgroundTaskKind.projectArchive);
    expect(job.userInitiated, isTrue);
    expect(job.metadata['titleZh'], '收纳解包归档到工程目录');
    expect(job.writeLocks, contains('archive:write'));
    expect(job.projectId, 'draft-t1');
    expect(job.generation, startGeneration);
    expect(job.status, BackgroundMediaJobStatus.running);
    expect(job.fingerprint, startsWith('archive:adopt:'));
    expect(adopter.adoptCalls, 1);
    expect(_applyDisabled(tester), isTrue);

    adopter.releaseOne(draftRoot);
    await tester.pumpAndSettle();
    expect(
      session.backgroundScheduler.job(job.jobId)!.status,
      BackgroundMediaJobStatus.completed,
    );
    expect(adopter.commitCalls, 1);
    expect(adopter.rollbackCalls, 0);
    expect(session.projectRoot, draftRoot);
    expect(session.clips.map((c) => c.id), contains('clip-t1'));
    expect(
      find.byKey(CrossDeviceProjectHandoffPanel.applyUnpackedSuccessKey),
      findsOneWidget,
    );
  });

  testWidgets('T2: archive:write admission queues adopt without suspending '
      'render queue persistence until running', (tester) async {
    final storage = _ControllableRenderQueueStorage();
    final session = DesktopWorkbenchSession()
      ..bindDraft(draftId: 'draft-t2')
      ..projectRoot = draftRoot;
    addTearDown(session.dispose);
    session.professional.renderQueueStorage = storage;
    final adopter = _Adopter();
    await _pumpHandoffPanel(
      tester,
      session: session,
      archivePort: _port(unpackedDir, 'clip-t2'),
      unpackDirectory: unpackedDir,
      adoptUnpackedArchive: adopter.call,
    );
    await _triggerUnpackInHandoff(tester);

    final blocker = await _holdArchiveLock(session);
    await _tapApply(tester);
    final job = _adoptJobs(session).single;
    expect(job.status, BackgroundMediaJobStatus.queued);
    expect(adopter.adoptCalls, 0);
    expect(_applyDisabled(tester), isTrue);

    // Queued: persistence is not suspended, so a write reaches storage.
    final writesBefore = storage.writeLog.length;
    await session.professional.persistRenderQueue(
      draftId: 'draft-t2',
      projectRoot: draftRoot,
    );
    expect(storage.writeLog.length, writesBefore + 1);
    expect(adopter.adoptCalls, 0);

    blocker.complete();
    await tester.pumpAndSettle();
    expect(adopter.adoptCalls, 1);
    expect(adopter.commitCalls, 1);
    expect(
      session.backgroundScheduler.job(job.jobId)!.status,
      BackgroundMediaJobStatus.completed,
    );
    expect(session.clips.map((c) => c.id), contains('clip-t2'));
  });

  testWidgets('T3: cancel while queued keeps card; immediate retry under fixed '
      'clock uses a new fingerprint and completes', (tester) async {
    final fixed = DateTime.utc(2026, 12, 31, 2, 0, 0);
    final session = DesktopWorkbenchSession()
      ..bindDraft(draftId: 'draft-t3')
      ..projectRoot = draftRoot;
    addTearDown(session.dispose);
    session.backgroundSchedulerClock = () => fixed;
    final adopter = _Adopter();
    await _pumpHandoffPanel(
      tester,
      session: session,
      archivePort: _port(unpackedDir, 'clip-t3'),
      unpackDirectory: unpackedDir,
      adoptUnpackedArchive: adopter.call,
    );
    await _triggerUnpackInHandoff(tester);

    session.ensureBackgroundSchedulerReady();
    session.professional.backgroundCoordinator.pauseAll();
    await _tapApply(tester);
    final first = _adoptJobs(session).single;
    expect(first.status, isNot(BackgroundMediaJobStatus.running));
    expect(first.status.isActive, isTrue);
    expect(adopter.adoptCalls, 0);

    session.professional.backgroundCoordinator.cancel(first.jobId);
    await tester.pumpAndSettle();
    expect(adopter.adoptCalls, 0);
    expect(
      session.backgroundScheduler.job(first.jobId)!.status,
      BackgroundMediaJobStatus.canceled,
    );
    expect(
      find.byKey(CrossDeviceProjectHandoffPanel.applyUnpackedButtonKey),
      findsOneWidget,
    );
    expect(_applyDisabled(tester), isFalse);
    expect(find.textContaining('已取消解包归档收纳'), findsOneWidget);
    expect(session.clips.map((c) => c.id), isNot(contains('clip-t3')));

    session.professional.backgroundCoordinator.resumeAll();
    await tester.pump();
    await _tapApply(tester, settle: true);
    final jobs = _adoptJobs(session);
    expect(jobs, hasLength(2));
    final second = jobs.firstWhere((j) => j.jobId != first.jobId);
    expect(second.fingerprint, isNot(first.fingerprint));
    expect(second.status, BackgroundMediaJobStatus.completed);
    expect(adopter.adoptCalls, 1);
    expect(adopter.commitCalls, 1);
    expect(session.clips.map((c) => c.id), contains('clip-t3'));
  });

  testWidgets(
    'T4: cancel while running waits for shared orphan rollback before '
    'unlocking buttons and resuming persistence',
    (tester) async {
      final storage = _ControllableRenderQueueStorage();
      final session = DesktopWorkbenchSession()
        ..bindDraft(draftId: 'draft-t4')
        ..projectRoot = draftRoot;
      addTearDown(session.dispose);
      session.professional.renderQueueStorage = storage;
      final adopter = _Adopter(manual: true, manualRollback: true);
      await _pumpHandoffPanel(
        tester,
        session: session,
        archivePort: _port(unpackedDir, 'clip-t4'),
        unpackDirectory: unpackedDir,
        adoptUnpackedArchive: adopter.call,
      );
      await _triggerUnpackInHandoff(tester);
      await _tapApply(tester);
      final job = _adoptJobs(session).single;
      expect(job.status, BackgroundMediaJobStatus.running);
      expect(adopter.adoptCalls, 1);

      // Suppressed while suspended: must not reach storage yet.
      await session.professional.persistRenderQueue(
        draftId: 'draft-t4',
        projectRoot: draftRoot,
      );
      final writesWhileSuspended = storage.writeLog.length;

      session.professional.backgroundCoordinator.cancel(job.jobId);
      await tester.pump();
      expect(
        session.backgroundScheduler.job(job.jobId)!.status,
        BackgroundMediaJobStatus.canceled,
      );
      // Adopter still in flight: buttons stay locked, persistence still suspended.
      expect(_applyDisabled(tester), isTrue);
      await session.professional.persistRenderQueue(
        draftId: 'draft-t4',
        projectRoot: draftRoot,
      );
      expect(storage.writeLog.length, writesWhileSuspended);

      adopter.releaseOne(draftRoot);
      await tester.pump();
      await tester.pump();
      expect(adopter.rollbackCalls, 1);
      expect(adopter.rollbackFinished, 0);
      // Rollback still running: buttons locked and persistence not resumed.
      expect(_applyDisabled(tester), isTrue);
      await session.professional.persistRenderQueue(
        draftId: 'draft-t4',
        projectRoot: draftRoot,
      );
      expect(storage.writeLog.length, writesWhileSuspended);

      adopter.releaseRollback();
      await tester.pumpAndSettle();
      expect(adopter.rollbackCalls, 1);
      expect(adopter.rollbackFinished, 1);
      expect(adopter.commitCalls, 0);
      expect(_applyDisabled(tester), isFalse);
      expect(find.textContaining('已取消解包归档收纳'), findsOneWidget);
      expect(
        find.byKey(CrossDeviceProjectHandoffPanel.applyUnpackedButtonKey),
        findsOneWidget,
      );
      expect(session.projectRoot, draftRoot);
      expect(session.clips.map((c) => c.id), isNot(contains('clip-t4')));
      // Persistence resumed after rollback: suppressed write flushed.
      expect(storage.writeLog.length, greaterThan(writesWhileSuspended));
    },
  );

  testWidgets(
    'T5a: bindDraft while running cancels job via scheduler and rolls '
    'back orphan once without polluting new draft',
    (tester) async {
      const draftBRoot = '/tmp/studio/projects/draft-t5b';
      final session = DesktopWorkbenchSession()
        ..bindDraft(draftId: 'draft-t5a')
        ..projectRoot = draftRoot;
      addTearDown(session.dispose);
      final adopter = _Adopter(manual: true);
      await _pumpHandoffPanel(
        tester,
        session: session,
        archivePort: _port(unpackedDir, 'clip-t5'),
        unpackDirectory: unpackedDir,
        adoptUnpackedArchive: adopter.call,
      );
      await _triggerUnpackInHandoff(tester);
      await _tapApply(tester);
      final job = _adoptJobs(session).single;
      expect(job.status, BackgroundMediaJobStatus.running);
      expect(adopter.adoptCalls, 1);

      session.bindDraft(draftId: 'draft-t5b');
      session.projectRoot = draftBRoot;
      await tester.pump();
      final after = session.backgroundScheduler.job(job.jobId);
      expect(
        after == null || after.status == BackgroundMediaJobStatus.canceled,
        isTrue,
      );

      adopter.releaseOne(draftRoot);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(adopter.rollbackCalls, 1);
      expect(adopter.commitCalls, 0);
      expect(session.boundDraftId, 'draft-t5b');
      expect(session.projectRoot, draftBRoot);
      expect(session.clips.map((c) => c.id), isNot(contains('clip-t5')));
    },
  );

  testWidgets('T5b: disposing panel while running cancels job and orphan rolls '
      'back once without setState after unmount', (tester) async {
    final session = DesktopWorkbenchSession()
      ..bindDraft(draftId: 'draft-t5d')
      ..projectRoot = draftRoot;
    addTearDown(session.dispose);
    final adopter = _Adopter(manual: true);
    await _pumpHandoffPanel(
      tester,
      session: session,
      archivePort: _port(unpackedDir, 'clip-t5d'),
      unpackDirectory: unpackedDir,
      adoptUnpackedArchive: adopter.call,
    );
    await _triggerUnpackInHandoff(tester);
    await _tapApply(tester);
    final job = _adoptJobs(session).single;
    expect(job.status, BackgroundMediaJobStatus.running);

    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
    await tester.pump();
    expect(
      session.backgroundScheduler.job(job.jobId)!.status,
      BackgroundMediaJobStatus.canceled,
    );

    adopter.releaseOne(draftRoot);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(adopter.rollbackCalls, 1);
    expect(adopter.commitCalls, 0);
    expect(session.projectRoot, draftRoot);
    expect(session.clips.map((c) => c.id), isNot(contains('clip-t5d')));
  });

  testWidgets('T6a: pause/resume while suspendRenderQueuePersistence waits '
      'never adopts before old write ends and adopts exactly once', (
    tester,
  ) async {
    final storage = _ControllableRenderQueueStorage();
    final writeGate = Completer<void>();
    var writes = 0;
    storage.onWrite = (draftId, root, json) async {
      writes++;
      if (writes == 1) await writeGate.future;
    };
    final session = DesktopWorkbenchSession()
      ..bindDraft(draftId: 'draft-t6a')
      ..projectRoot = draftRoot;
    addTearDown(session.dispose);
    session.professional.renderQueueStorage = storage;
    final adopter = _Adopter();
    await _pumpHandoffPanel(
      tester,
      session: session,
      archivePort: _port(unpackedDir, 'clip-t6a'),
      unpackDirectory: unpackedDir,
      adoptUnpackedArchive: adopter.call,
    );
    await _triggerUnpackInHandoff(tester);

    final inFlightWrite = session.professional.persistRenderQueue(
      draftId: 'draft-t6a',
      projectRoot: draftRoot,
    );
    await tester.pump();
    expect(writes, 1);

    await _tapApply(tester);
    final job = _adoptJobs(session).single;
    expect(job.status, BackgroundMediaJobStatus.running);
    expect(adopter.adoptCalls, 0);

    // Manual pause while suspend waits for the in-flight write.
    session.professional.backgroundCoordinator.pauseAll();
    await tester.pump();
    expect(adopter.adoptCalls, 0);
    session.professional.backgroundCoordinator.resumeAll();
    await tester.pump();
    await tester.pump();
    expect(adopter.adoptCalls, 0, reason: 'old write still in flight');

    // Export preemption while still waiting, then resume.
    final exportId = _enqueueUserExport(session);
    await tester.pump();
    expect(adopter.adoptCalls, 0);
    _finishUserExport(session, exportId);
    await tester.pump();
    await tester.pump();
    expect(adopter.adoptCalls, 0, reason: 'old write still in flight');

    writeGate.complete();
    await inFlightWrite;
    await tester.pumpAndSettle();
    expect(adopter.adoptCalls, 1);
    expect(adopter.commitCalls, 1);
    expect(adopter.rollbackCalls, 0);
    expect(session.clips.map((c) => c.id), contains('clip-t6a'));
    expect(
      session.backgroundScheduler.job(job.jobId)!.status,
      BackgroundMediaJobStatus.completed,
    );
  });

  testWidgets('T6b: pause/resume and export preemption while adopt runs keep '
      'adopt calls at exactly one', (tester) async {
    final session = DesktopWorkbenchSession()
      ..bindDraft(draftId: 'draft-t6b')
      ..projectRoot = draftRoot;
    addTearDown(session.dispose);
    final adopter = _Adopter(manual: true);
    await _pumpHandoffPanel(
      tester,
      session: session,
      archivePort: _port(unpackedDir, 'clip-t6b'),
      unpackDirectory: unpackedDir,
      adoptUnpackedArchive: adopter.call,
    );
    await _triggerUnpackInHandoff(tester);
    await _tapApply(tester);
    final job = _adoptJobs(session).single;
    expect(adopter.adoptCalls, 1);

    session.professional.backgroundCoordinator.pauseAll();
    await tester.pump();
    session.professional.backgroundCoordinator.resumeAll();
    await tester.pump();
    await tester.pump();
    expect(adopter.adoptCalls, 1);

    final exportId = _enqueueUserExport(session);
    await tester.pump();
    expect(adopter.adoptCalls, 1);
    _finishUserExport(session, exportId);
    await tester.pump();
    await tester.pump();
    expect(adopter.adoptCalls, 1);

    adopter.releaseOne(draftRoot);
    await tester.pumpAndSettle();
    expect(adopter.adoptCalls, 1);
    expect(adopter.commitCalls, 1);
    expect(adopter.rollbackCalls, 0);
    expect(session.clips.map((c) => c.id), contains('clip-t6b'));
    expect(
      session.backgroundScheduler.job(job.jobId)!.status,
      BackgroundMediaJobStatus.completed,
    );
  });

  group('T7: shouldAdopt == false fast paths never enqueue', () {
    testWidgets('null adopter restores synchronously', (tester) async {
      final session = DesktopWorkbenchSession()
        ..bindDraft(draftId: 'draft-t7a')
        ..projectRoot = draftRoot;
      addTearDown(session.dispose);
      await _pumpHandoffPanel(
        tester,
        session: session,
        archivePort: _port(unpackedDir, 'clip-t7a'),
        unpackDirectory: unpackedDir,
      );
      await _triggerUnpackInHandoff(tester);
      await _tapApply(tester, settle: true);
      expect(_adoptJobs(session), isEmpty);
      expect(session.projectRoot, unpackedDir);
      expect(session.clips.map((c) => c.id), contains('clip-t7a'));
    });

    testWidgets('adopter injected but no valid projectRoot restores '
        'synchronously', (tester) async {
      final session = DesktopWorkbenchSession()
        ..bindDraft(draftId: 'draft-t7b');
      addTearDown(session.dispose);
      session.projectRoot = null;
      final adopter = _Adopter();
      await _pumpHandoffPanel(
        tester,
        session: session,
        archivePort: _port(unpackedDir, 'clip-t7b'),
        unpackDirectory: unpackedDir,
        adoptUnpackedArchive: adopter.call,
      );
      await _triggerUnpackInHandoff(tester);
      await _tapApply(tester, settle: true);
      expect(_adoptJobs(session), isEmpty);
      expect(adopter.adoptCalls, 0);
      expect(session.projectRoot, unpackedDir);
      expect(session.clips.map((c) => c.id), contains('clip-t7b'));
    });

    testWidgets('unpackedRoot == previousRootTrimmed restores synchronously', (
      tester,
    ) async {
      final session = DesktopWorkbenchSession()
        ..bindDraft(draftId: 'draft-t7c')
        ..projectRoot = draftRoot;
      addTearDown(session.dispose);
      final adopter = _Adopter();
      await _pumpHandoffPanel(
        tester,
        session: session,
        // Unpack destination must not overlap the project root (pre-unpack guard);
        // the fake port reports outputPath == draftRoot so unpackedRoot == previousRootTrimmed.
        archivePort: _port(draftRoot, 'clip-t7c'),
        unpackDirectory: '/tmp/studio/archives/unpacked-t7c',
        adoptUnpackedArchive: adopter.call,
      );
      await _triggerUnpackInHandoff(tester);
      await _tapApply(tester, settle: true);
      expect(_adoptJobs(session), isEmpty);
      expect(adopter.adoptCalls, 0);
      expect(session.clips.map((c) => c.id), contains('clip-t7c'));
      expect(
        find.byKey(CrossDeviceProjectHandoffPanel.applyUnpackedSuccessKey),
        findsOneWidget,
      );
    });
  });
}
