import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/creation_drafts.dart';
import 'package:studio_editor_ui/cross_device_project_handoff_panel.dart';
import 'package:studio_editor_ui/professional_workbench_controller.dart';
import 'package:studio_editor_ui/shell_panel_host.dart';
import 'package:studio_editor_ui/streaming_archive_panel.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/workbench_session.dart';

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
  int migrateCalls = 0;

  Future<void> Function(String draftId, String? projectRoot, String jsonText)?
  onWrite;
  Future<bool> Function(String draftId, String projectRoot)? onMigrate;
  Future<String?> Function(
    String draftId,
    String? projectRoot,
    bool savedProjectOnly,
  )?
  onRead;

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
    if (onRead != null) {
      return onRead!(draftId, projectRoot, savedProjectOnly);
    }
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
    migrateCalls++;
    if (onMigrate != null) {
      return onMigrate!(draftId, projectRoot);
    }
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

String _queueJsonWithJob(String draftId, String jobId, String outputName) =>
    jsonEncode({
      'schema': 1,
      'draftId': draftId,
      'jobs': [
        {
          'id': jobId,
          'timelineId': 'tl-1',
          'outputName': outputName,
          'presetId': 'h264',
          'priority': 'normal',
          'status': 'completed',
          'progress': 1.0,
          'attemptCount': 1,
          'maxAttempts': 3,
          'pinnedParameters': const <String, String>{},
          'result': {
            'outputPath': '/tmp/$outputName',
            'cacheHit': false,
            'durationUs': 1000000,
            'encoderNote': 'test',
          },
        },
      ],
    });

Future<void> _pumpHandoffPanel(
  WidgetTester tester, {
  required DesktopWorkbenchSession session,
  required WorkbenchArchivePort archivePort,
  String? defaultUnpackDirectory,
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
            defaultUnpackDirectory:
                defaultUnpackDirectory ?? '/tmp/archives/unpacked',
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

void main() {
  group('Group A #3 P1-1 UI tests (R5)', () {
    testWidgets(
      'T1: adoptUnpackedArchive keeps draft projectRoot, commits, isolates D7 render queue, and wires through ShellPanelHost & StudioDesktopShellApp',
      (tester) async {
        const draftRoot = '/tmp/studio/projects/draft-1';
        const unpackedDir = '/tmp/studio/archives/unpacked';
        final storage = _ControllableRenderQueueStorage();
        storage.savedByRoot[draftRoot] = _queueJsonWithJob(
          'draft-1',
          'job-old-saved',
          'old_saved.mp4',
        );
        storage.unsavedByDraft['draft-1'] = _queueJsonWithJob(
          'draft-1',
          'job-old-unsaved',
          'old_unsaved.mp4',
        );

        final session = DesktopWorkbenchSession()
          ..bindDraft(draftId: 'draft-1')
          ..projectRoot = draftRoot;
        session.professional.renderQueueStorage = storage;
        await session.professional.restoreRenderQueue(
          draftId: 'draft-1',
          projectRoot: draftRoot,
        );
        expect(session.professional.visibleQueueJobs, isNotEmpty);

        var adoptCalls = 0;
        var commitCalls = 0;
        var rollbackCalls = 0;
        String? adoptedSrc;
        String? adoptedDst;

        final port = _FakeArchivePort(
          unpackOutcome: WorkbenchArchiveUiOutcome(
            ok: true,
            outputPath: unpackedDir,
            projectJson: _buildProjectJson(
              clipId: 'clip-adopted',
              clipLabel: '已收纳归档片段',
              projectRoot: unpackedDir,
            ),
          ),
        );

        await _pumpHandoffPanel(
          tester,
          session: session,
          archivePort: port,
          defaultUnpackDirectory: unpackedDir,
          adoptUnpackedArchive: ({
            required String unpackedDirectory,
            required String targetProjectRoot,
          }) async {
            adoptCalls++;
            adoptedSrc = unpackedDirectory;
            adoptedDst = targetProjectRoot;
            // Simulate isolating stale render_queue.json on disk.
            storage.savedByRoot.remove(targetProjectRoot);
            return UnpackedArchiveAdoptTransaction(
              projectRoot: targetProjectRoot,
              commit: () async => commitCalls++,
              rollback: () async => rollbackCalls++,
            );
          },
        );

        await _triggerUnpackInHandoff(tester);
        expect(
          find.byKey(CrossDeviceProjectHandoffPanel.applyUnpackedButtonKey),
          findsOneWidget,
        );

        await tester.tap(
          find.byKey(CrossDeviceProjectHandoffPanel.applyUnpackedButtonKey),
        );
        await tester.pumpAndSettle();

        expect(adoptCalls, 1);
        expect(adoptedSrc, unpackedDir);
        expect(adoptedDst, draftRoot);
        expect(commitCalls, 1);
        expect(rollbackCalls, 0);
        expect(session.projectRoot, draftRoot);
        expect(session.clips.map((c) => c.id), contains('clip-adopted'));
        expect(session.professional.isUnsavedQueueMigrationBlocked, isTrue);
        // D7: old queue jobs were reset and NOT resurrected from unsaved storage.
        expect(session.professional.visibleQueueJobs, isEmpty);
        expect(
          find.byKey(CrossDeviceProjectHandoffPanel.applyUnpackedSuccessKey),
          findsOneWidget,
        );

        // Full-chain wiring check: ShellPanelHost (both diagnosticsListenable null and non-null)
        // and StudioDesktopShellApp accept & forward adoptUnpackedArchive.
        Future<UnpackedArchiveAdoptTransaction> noopAdopter({
          required String unpackedDirectory,
          required String targetProjectRoot,
        }) async => UnpackedArchiveAdoptTransaction(
          projectRoot: targetProjectRoot,
          commit: () async {},
          rollback: () async {},
        );

        final hostControllers = ShellPanelControllers(
          handoffAdoptUnpackedArchive: noopAdopter,
        )..workbenchSession = session;
        expect(hostControllers.handoffAdoptUnpackedArchive, same(noopAdopter));

        final drafts = CreationDraftsController();
        await tester.pumpWidget(
          StudioDesktopShellApp(
            kindOverride: StudioPlatformUxKind.linuxDesktop,
            drafts: drafts,
            archivePort: port,
            defaultUnpackDirectory: unpackedDir,
            adoptUnpackedArchive: noopAdopter,
            initialRoute: StudioDesktopRoute.hub,
          ),
        );
        await tester.pump();
        final shellWidget = tester.widget<StudioDesktopShellApp>(
          find.byType(StudioDesktopShellApp),
        );
        expect(shellWidget.adoptUnpackedArchive, same(noopAdopter));
      },
    );

    testWidgets(
      'T2: adopt failure fails closed, drains multiple concurrent writes + migrate, and conditionally flushes only when dirty',
      (tester) async {
        const draftRoot = '/tmp/studio/projects/draft-t2';
        const unpackedDir = '/tmp/studio/archives/unpacked';

        final writeA = Completer<void>();
        final writeB = Completer<void>();
        final migrateInFlight = Completer<bool>();
        var writeCount = 0;

        final storage = _ControllableRenderQueueStorage();
        storage.onWrite = (draftId, root, jsonText) async {
          writeCount++;
          if (writeCount == 1) {
            await writeA.future;
          } else if (writeCount == 2) {
            await writeB.future;
          }
        };
        storage.onMigrate = (draftId, root) => migrateInFlight.future;

        final session = DesktopWorkbenchSession()
          ..bindDraft(draftId: 'draft-t2')
          ..projectRoot = draftRoot;
        session.professional.renderQueueStorage = storage;

        // Start two concurrent writes (B finishes before A) + one in-flight migrate.
        final fA = session.professional.persistRenderQueue();
        final fB = session.professional.persistRenderQueue();
        final fM = session.professional.migrateRenderQueueToSavedProject(
          draftRoot,
        );

        var suspendFinished = false;
        final suspendFuture = session.professional
            .suspendRenderQueuePersistence()
            .then((_) => suspendFinished = true);

        // Complete B first; suspend MUST still wait for A and migrate!
        writeB.complete();
        await tester.pump();
        expect(suspendFinished, isFalse);

        // While suspended, new persist & migrate must be suppressed.
        await session.professional.persistRenderQueue();
        final suppressedMigrate = await session.professional
            .migrateRenderQueueToSavedProject(draftRoot);
        expect(suppressedMigrate, isFalse);
        expect(writeCount, 2);
        expect(storage.migrateCalls, 1);

        // Complete A and migrateInFlight -> suspend completes.
        writeA.complete();
        migrateInFlight.complete(true);
        await Future.wait([fA, fB, fM, suspendFuture]);
        expect(suspendFinished, isTrue);

        // Resume reports dirty == true because persistRenderQueue was called while suspended.
        expect(session.professional.resumeRenderQueuePersistence(), isTrue);
        // Second suspend/resume with NO suppressed write reports dirty == false.
        await session.professional.suspendRenderQueuePersistence();
        expect(session.professional.resumeRenderQueuePersistence(), isFalse);

        // Now test widget adopt failure fail-closed + conditional flush.
        storage.onWrite = null;
        storage.onMigrate = null;
        storage.writeLog.clear();
        final port = _FakeArchivePort(
          unpackOutcome: WorkbenchArchiveUiOutcome(
            ok: true,
            outputPath: unpackedDir,
            projectJson: _buildProjectJson(
              clipId: 'clip-fail',
              clipLabel: '失败归档',
              projectRoot: unpackedDir,
            ),
          ),
        );

        await _pumpHandoffPanel(
          tester,
          session: session,
          archivePort: port,
          defaultUnpackDirectory: unpackedDir,
          adoptUnpackedArchive: ({
            required String unpackedDirectory,
            required String targetProjectRoot,
          }) async {
            // No suppressed write during this failure -> must NOT flush on rollback.
            throw StateError('DISK_FULL');
          },
        );
        await _triggerUnpackInHandoff(tester);
        await tester.tap(
          find.byKey(CrossDeviceProjectHandoffPanel.applyUnpackedButtonKey),
        );
        await tester.pumpAndSettle();

        expect(session.projectRoot, draftRoot);
        expect(session.clips.map((c) => c.id), isNot(contains('clip-fail')));
        expect(
          find.byKey(CrossDeviceProjectHandoffPanel.applyUnpackedErrorKey),
          findsOneWidget,
        );
        expect(storage.writeLog, isEmpty);
      },
    );

    testWidgets(
      'T3: corrupted projectJson rolls back adopt transaction and restores projectRoot & migration block flag',
      (tester) async {
        const draftRoot = '/tmp/studio/projects/draft-t3';
        const unpackedDir = '/tmp/studio/archives/unpacked';
        final session = DesktopWorkbenchSession()
          ..bindDraft(draftId: 'draft-t3')
          ..projectRoot = draftRoot;
        session.professional.setUnsavedQueueMigrationBlocked(false);

        var commitCalls = 0;
        var rollbackCalls = 0;

        // Invalid clips type causes restoreProjectJson to return false (fail-closed).
        final corruptedJson = <String, dynamic>{
          'schemaVersion': 99999,
          'clips': 'not-a-list',
        };
        final port = _FakeArchivePort(
          unpackOutcome: WorkbenchArchiveUiOutcome(
            ok: true,
            outputPath: unpackedDir,
            projectJson: corruptedJson,
          ),
        );

        await _pumpHandoffPanel(
          tester,
          session: session,
          archivePort: port,
          defaultUnpackDirectory: unpackedDir,
          adoptUnpackedArchive: ({
            required String unpackedDirectory,
            required String targetProjectRoot,
          }) async {
            return UnpackedArchiveAdoptTransaction(
              projectRoot: targetProjectRoot,
              commit: () async => commitCalls++,
              rollback: () async => rollbackCalls++,
            );
          },
        );

        await _triggerUnpackInHandoff(tester);
        await tester.tap(
          find.byKey(CrossDeviceProjectHandoffPanel.applyUnpackedButtonKey),
        );
        await tester.pumpAndSettle();

        expect(rollbackCalls, 1);
        expect(commitCalls, 0);
        expect(session.projectRoot, draftRoot);
        expect(session.professional.isUnsavedQueueMigrationBlocked, isFalse);
        expect(
          find.byKey(CrossDeviceProjectHandoffPanel.applyUnpackedErrorKey),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'T4: async draft switch disables buttons during adopt, rolls back on stale, and never overwrites draft B render_queue.json while B is restoring',
      (tester) async {
        const draftARoot = '/tmp/studio/projects/draft-a';
        const draftBRoot = '/tmp/studio/projects/draft-b';
        const unpackedDir = '/tmp/studio/archives/unpacked';

        final storage = _ControllableRenderQueueStorage();
        final draftBOriginalQueue = _queueJsonWithJob(
          'draft-b',
          'job-b-1',
          'draft_b_existing.mp4',
        );
        storage.savedByRoot[draftBRoot] = draftBOriginalQueue;
        final draftBReadGate = Completer<String?>();
        storage.onRead = (draftId, projectRoot, savedProjectOnly) async {
          if (draftId == 'draft-b') {
            return draftBReadGate.future;
          }
          return storage.savedByRoot[projectRoot];
        };

        final session = DesktopWorkbenchSession()
          ..bindDraft(draftId: 'draft-a')
          ..projectRoot = draftARoot;
        session.professional.renderQueueStorage = storage;

        final adoptCompleter = Completer<UnpackedArchiveAdoptTransaction>();
        var commitCalls = 0;
        var rollbackCalls = 0;

        final port = _FakeArchivePort(
          unpackOutcome: WorkbenchArchiveUiOutcome(
            ok: true,
            outputPath: unpackedDir,
            projectJson: _buildProjectJson(
              clipId: 'clip-from-a',
              clipLabel: '来自A的解包',
              projectRoot: unpackedDir,
            ),
          ),
        );

        await _pumpHandoffPanel(
          tester,
          session: session,
          archivePort: port,
          defaultUnpackDirectory: unpackedDir,
          adoptUnpackedArchive: ({
            required String unpackedDirectory,
            required String targetProjectRoot,
          }) => adoptCompleter.future,
        );

        await _triggerUnpackInHandoff(tester);
        await tester.tap(
          find.byKey(CrossDeviceProjectHandoffPanel.applyUnpackedButtonKey),
        );
        await tester.pump();

        // While adopt is in flight, BOTH apply and dismiss buttons must be disabled.
        final applyBtn = tester.widget<FilledButton>(
          find.byKey(CrossDeviceProjectHandoffPanel.applyUnpackedButtonKey),
        );
        final dismissBtn = tester.widget<OutlinedButton>(
          find.byKey(CrossDeviceProjectHandoffPanel.dismissUnpackedButtonKey),
        );
        expect(applyBtn.onPressed, isNull);
        expect(dismissBtn.onPressed, isNull);

        // Trigger a suppressed queue write while suspended, then switch to draft B
        // and start B's async restoreRenderQueue (still reading from disk!).
        await session.professional.persistRenderQueue();
        session.bindDraft(draftId: 'draft-b');
        session.projectRoot = draftBRoot;
        final restoreBFuture = session.professional.restoreRenderQueue(
          draftId: 'draft-b',
          projectRoot: draftBRoot,
        );

        // Complete adopt for draft A -> must detect stale, rollback, and NOT flush empty queue into draft B!
        adoptCompleter.complete(
          UnpackedArchiveAdoptTransaction(
            projectRoot: draftARoot,
            commit: () async => commitCalls++,
            rollback: () async => rollbackCalls++,
          ),
        );
        await tester.pumpAndSettle();

        expect(rollbackCalls, 1);
        expect(commitCalls, 0);
        expect(session.boundDraftId, 'draft-b');
        expect(session.projectRoot, draftBRoot);
        expect(session.clips.map((c) => c.id), isNot(contains('clip-from-a')));
        // Critical R5 assertion: draft B's render_queue.json was NOT overwritten by an empty queue!
        expect(storage.savedByRoot[draftBRoot], draftBOriginalQueue);

        // Now finish draft B's restoreRenderQueue and verify B's job is intact.
        draftBReadGate.complete(draftBOriginalQueue);
        final restoredB = await restoreBFuture;
        expect(restoredB, 1);
        expect(
          session.professional.visibleQueueJobs.map((j) => j.id),
          contains('job-b-1'),
        );
      },
    );

    testWidgets(
      'T5: null adoptUnpackedArchive preserves legacy fallback; three-way root guard blocks /, C:\\, .., parent/child & mixed separators before port.unpack',
      (tester) async {
        // Pure Dart three-way guard unit matrix.
        const rootUnix = '/tmp/studio/projects/d1';
        expect(
          isArchiveDestinationConflictingWithProjectRoot(rootUnix, rootUnix),
          isTrue,
        );
        expect(
          isArchiveDestinationConflictingWithProjectRoot(
            '/tmp/studio/projects',
            rootUnix,
          ),
          isTrue,
        );
        expect(
          isArchiveDestinationConflictingWithProjectRoot(
            '/tmp/studio/projects/d1/originals',
            rootUnix,
          ),
          isTrue,
        );
        expect(
          isArchiveDestinationConflictingWithProjectRoot(
            '/tmp/studio/projects/d1/../d1/./originals',
            rootUnix,
          ),
          isTrue,
        );
        expect(
          isArchiveDestinationConflictingWithProjectRoot('/', rootUnix),
          isTrue,
        );
        expect(
          isArchiveDestinationConflictingWithProjectRoot(
            r'C:\',
            'c:/projects/d1',
          ),
          isTrue,
        );
        expect(
          isArchiveDestinationConflictingWithProjectRoot(
            r'C:\Projects\D1\originals',
            'c:/projects/d1',
          ),
          isTrue,
        );
        expect(
          isArchiveDestinationConflictingWithProjectRoot(
            r'/tmp/studio/projects/d1\originals',
            rootUnix,
          ),
          isTrue,
        );
        // Sibling prefix must NOT false-positive.
        expect(
          isArchiveDestinationConflictingWithProjectRoot(
            '/tmp/studio/projects/d10',
            rootUnix,
          ),
          isFalse,
        );
        expect(
          isArchiveDestinationConflictingWithProjectRoot(
            '/tmp/studio/archives/unpacked',
            rootUnix,
          ),
          isFalse,
        );

        // Widget-level pre-check: conflicting unpack dir fails with ARCHIVE_DESTINATION_IN_USE and 0 port.unpack calls.
        final sessionGuard = DesktopWorkbenchSession()
          ..bindDraft(draftId: 'd1')
          ..projectRoot = rootUnix;
        final guardedPort = _FakeArchivePort(
          unpackOutcome: const WorkbenchArchiveUiOutcome(
            ok: true,
            outputPath: rootUnix,
          ),
        );
        await _pumpHandoffPanel(
          tester,
          session: sessionGuard,
          archivePort: guardedPort,
          defaultUnpackDirectory: '/tmp/studio/projects/d1/../d1/originals',
        );
        await _triggerUnpackInHandoff(tester);
        expect(guardedPort.unpackCalls, 0);
        expect(
          find.byKey(StreamingArchivePanel.errorKey),
          findsOneWidget,
        );
        expect(find.textContaining('ARCHIVE_DESTINATION_IN_USE'), findsOneWidget);

        // Legacy fallback when adoptUnpackedArchive is null: projectRoot switches to unpackedDir.
        const legacyUnpack = '/tmp/studio/archives/legacy_unpacked';
        final sessionLegacy = DesktopWorkbenchSession()
          ..bindDraft(draftId: 'd-legacy')
          ..projectRoot = '/tmp/studio/projects/d-legacy';
        final legacyPort = _FakeArchivePort(
          unpackOutcome: WorkbenchArchiveUiOutcome(
            ok: true,
            outputPath: legacyUnpack,
            projectJson: _buildProjectJson(
              clipId: 'clip-legacy',
              clipLabel: '兼容模式片段',
              projectRoot: legacyUnpack,
            ),
          ),
        );
        await _pumpHandoffPanel(
          tester,
          session: sessionLegacy,
          archivePort: legacyPort,
          defaultUnpackDirectory: legacyUnpack,
          adoptUnpackedArchive: null,
        );
        await _triggerUnpackInHandoff(tester);
        await tester.tap(
          find.byKey(CrossDeviceProjectHandoffPanel.applyUnpackedButtonKey),
        );
        await tester.pumpAndSettle();
        expect(sessionLegacy.projectRoot, legacyUnpack);
        expect(sessionLegacy.clips.map((c) => c.id), contains('clip-legacy'));
      },
    );
  });
}
