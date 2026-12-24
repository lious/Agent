import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:studio_editor_ui/ai_project_writeback.dart';
import 'package:studio_editor_ui/creation_drafts.dart';
import 'package:studio_editor_ui/draft_bound_project_port.dart';
import 'package:studio_editor_ui/studio_workbench_models.dart';
import 'package:studio_editor_ui/workbench_history_facade.dart';
import 'package:studio_editor_ui/workbench_history_facade_workspace.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_sdk/studio_sdk.dart';

ProjectDocument _seedDocument() {
  return ProjectDocument.empty(
    namespace: Namespace('studio', 'local', 'u2-test'),
    projectId: 'proj-u2',
    title: 'U2 Test',
  );
}

void main() {
  group('Slice U2: WorkbenchHistoryFacade — DesktopSessionHistoryFacade (Plan A)', () {
    test('panel session live preview + Cancel rolls back & preserves undo/redo stacks', () async {
      final session = DesktopWorkbenchSession();
      addTearDown(session.dispose);
      final facade = DesktopSessionHistoryFacade(session);

      // Build a pre-existing undo + redo stack: 2 edits then 1 undo => undoDepth=1, redoDepth=1
      session.professional.set('exposure', 0.25);
      session.professional.set('contrast', 0.40);
      await facade.undo();
      expect(facade.canUndo, isTrue);
      expect(facade.canRedo, isTrue);
      expect(facade.undoDepth, 1);
      expect(facade.redoDepth, 1);

      final beforeJson = session.toProjectJson();

      facade.beginPanelSession(label: '调色');
      expect(facade.hasActivePanelSession, isTrue);
      expect(facade.activePanelSessionLabel, '调色');

      // Multiple live parameter tweaks inside the panel session
      session.professional.set('exposure', 0.85);
      session.professional.set('contrast', 0.90);
      session.professional.set('saturation', 1.35);
      session.setClipGain('clip-v1', -4.5);

      expect(session.professional.number('exposure', 0), closeTo(0.85, 1e-6));
      expect(session.professional.number('saturation', 1), closeTo(1.35, 1e-6));
      expect(facade.activePanelSessionOpCount, 4);
      expect(facade.activePanelSessionHasChanges, isTrue);
      // Stacks untouched during live preview
      expect(facade.undoDepth, 1);
      expect(facade.redoDepth, 1);

      // Direct undo/redo while session is active must not corrupt stacks
      await facade.undo();
      await facade.redo();
      expect(facade.undoDepth, 1);
      expect(facade.redoDepth, 1);

      // Cancel rolls back seamlessly to exact pre-panel state and keeps redo intact
      facade.cancelPanelSession();
      expect(facade.hasActivePanelSession, isFalse);
      expect(session.toProjectJson(), beforeJson);
      expect(facade.undoDepth, 1);
      expect(facade.redoDepth, 1);
      expect(facade.canRedo, isTrue);
    });

    test('panel session Apply commits multiple edits as ONE atomic undo/redo step', () async {
      final session = DesktopWorkbenchSession();
      addTearDown(session.dispose);
      final facade = DesktopSessionHistoryFacade(session);

      final beforeJson = session.toProjectJson();

      facade.beginPanelSession(label: '调色');
      session.professional.set('exposure', 0.6);
      session.professional.set('contrast', 0.7);
      session.professional.set('temperature', 0.3);
      session.setClipGain('clip-v1', -3.0);

      final committed = await facade.applyPanelSession();
      expect(committed, isTrue);
      expect(facade.hasActivePanelSession, isFalse);
      expect(facade.undoDepth, 1);
      expect(facade.redoDepth, 0);

      final appliedJson = session.toProjectJson();
      expect(appliedJson, isNot(equals(beforeJson)));

      // Single Undo returns to exact pre-panel state
      await facade.undo();
      expect(session.toProjectJson(), beforeJson);
      expect(facade.undoDepth, 0);
      expect(facade.redoDepth, 1);

      // Single Redo restores exact applied panel state
      await facade.redo();
      expect(session.toProjectJson(), appliedJson);
      expect(facade.undoDepth, 1);
      expect(facade.redoDepth, 0);
    });

    test('net no-op Apply does not pollute history or clear redo stack', () async {
      final session = DesktopWorkbenchSession();
      addTearDown(session.dispose);
      final facade = DesktopSessionHistoryFacade(session);

      session.professional.set('exposure', 0.2);
      session.professional.set('exposure', 0.5);
      await facade.undo();
      expect(facade.undoDepth, 1);
      expect(facade.redoDepth, 1);

      facade.beginPanelSession(label: '调色');
      session.professional.set('exposure', 0.9);
      session.professional.set('exposure', 0.2); // back to base value
      expect(facade.activePanelSessionHasChanges, isFalse);

      final committed = await facade.applyPanelSession();
      expect(committed, isFalse);
      expect(facade.hasActivePanelSession, isFalse);
      expect(facade.undoDepth, 1);
      expect(facade.redoDepth, 1);
      expect(facade.canRedo, isTrue);
    });

    test('double beginPanelSession throws EDIT_SESSION_IN_PROGRESS', () {
      final session = DesktopWorkbenchSession();
      addTearDown(session.dispose);
      final facade = DesktopSessionHistoryFacade(session);

      facade.beginPanelSession(label: '调色');
      expect(
        () => facade.beginPanelSession(label: '动效'),
        throwsA(
          isA<StudioException>().having(
            (e) => e.code,
            'code',
            'EDIT_SESSION_IN_PROGRESS',
          ),
        ),
      );
      facade.cancelPanelSession();
    });
  });

  group('Slice U2: MemoryProjectCommandPort & DraftBoundProjectPort (S-3) EditSession', () {
    test('preview + Cancel + Apply as 1 atomic step + DraftBoundProjectPort persists only on Apply', () async {
      final seed = _seedDocument();
      var persistedJson = <String, dynamic>{'collabDocument': seed.toJson()};
      var persistCount = 0;
      final draft = CreationDraft(
        id: 'draft-u2',
        title: 'U2 Draft',
        kind: CreationDraftKind.video,
        updatedAt: DateTime.utc(2026, 12, 24),
        project: persistedJson,
      );
      final draftPort = DraftBoundProjectPort.bind(
        draft: draft,
        readProject: () => persistedJson,
        writeProject: (next) {
          persistedJson = next;
          persistCount += 1;
        },
      );
      final facade = MemoryPortHistoryFacade(draftPort);

      // Seed 1 undo + 1 redo
      await draftPort.edit(
        const RenameProject('Seed 1'),
        expectedRevision: draftPort.current.revision,
      );
      await draftPort.edit(
        const RenameProject('Seed 2'),
        expectedRevision: draftPort.current.revision,
      );
      await facade.undo();
      expect(facade.undoDepth, 1);
      expect(facade.redoDepth, 1);
      final basePersistCount = persistCount;
      final beforeHash = draftPort.current.hash;

      // Open panel session, preview 2 different operations
      facade.beginPanelSession(label: '属性面板');
      facade.previewEdit(const RenameProject('Preview A'));
      facade.previewEdit(
        const SetMasterAudio(gainDb: -6.0),
      );
      expect(facade.activePanelSessionOpCount, 2);
      expect(persistCount, basePersistCount); // Never persisted during preview

      // Direct edit during active session must fail with EDIT_SESSION_IN_PROGRESS
      await expectLater(
        () => draftPort.edit(
          const RenameProject('Blocked'),
          expectedRevision: draftPort.current.revision,
        ),
        throwsA(
          isA<StudioException>().having(
            (e) => e.code,
            'code',
            'EDIT_SESSION_IN_PROGRESS',
          ),
        ),
      );

      // Cancel: rolls back, 0 persist writes, preserves redo
      facade.cancelPanelSession();
      expect(draftPort.current.hash, beforeHash);
      expect(persistCount, basePersistCount);
      expect(facade.undoDepth, 1);
      expect(facade.redoDepth, 1);

      // Open again and Apply as 1 atomic step
      facade.beginPanelSession(label: '属性面板');
      facade.previewEdit(const RenameProject('Applied Title'));
      facade.previewEdit(
        const SetMasterAudio(gainDb: -3.5),
      );
      final applied = await facade.applyPanelSession();
      expect(applied, isTrue);
      expect(persistCount, basePersistCount + 1);
      expect(facade.undoDepth, 2);
      expect(facade.redoDepth, 0);
      Map<String, dynamic> contentWithoutRevision(ProjectDocument doc) {
        final m = Map<String, dynamic>.from(doc.toJson());
        m.remove('revision');
        return m;
      }
      final beforeContent = contentWithoutRevision(
        ProjectDocument.fromJson(
          (persistedJson['collabDocument'] as Map).cast<String, dynamic>(),
        ),
      );
      expect(beforeContent['title'], 'Applied Title');
      final afterContent = contentWithoutRevision(draftPort.current);

      // Single undo restores exact pre-panel content; single redo restores applied content
      await facade.undo();
      expect(draftPort.current.title, 'Seed 1');
      await facade.redo();
      expect(contentWithoutRevision(draftPort.current), afterContent);
    });
  });

  group('Slice U2: StudioWorkbenchControllerHistoryFacade (S-2 compat)', () {
    test('panel session Cancel & Apply work identically on StudioWorkbenchController', () async {
      final controller = StudioWorkbenchController();
      addTearDown(controller.dispose);
      final facade = StudioWorkbenchControllerHistoryFacade(controller);

      final beforeTransform = controller.transform;
      facade.beginPanelSession(label: '画面变换');
      controller.setTransform(scale: 1.5, positionX: 20, positionY: -10, rotation: 15);
      controller.setTransform(scale: 1.8, positionX: 30, positionY: -5, rotation: 25);
      expect(facade.undoDepth, 0);

      facade.cancelPanelSession();
      expect(controller.transform.scale, closeTo(beforeTransform.scale, 1e-6));
      expect(controller.transform.rotation, closeTo(beforeTransform.rotation, 1e-6));
      expect(facade.undoDepth, 0);

      facade.beginPanelSession(label: '画面变换');
      controller.setTransform(scale: 1.4, positionX: 10, positionY: 5, rotation: 10);
      controller.setTransform(scale: 1.6, positionX: 12, positionY: 8, rotation: 12);
      expect(await facade.applyPanelSession(), isTrue);
      expect(facade.undoDepth, 1);

      await facade.undo();
      expect(controller.transform.scale, closeTo(beforeTransform.scale, 1e-6));
      await facade.redo();
      expect(controller.transform.scale, closeTo(1.6, 1e-6));
    });
  });

  group('Slice U2: W9 WorkspaceWorkbenchHistoryFacade parity with MemoryPortHistoryFacade', () {
    test('same panel session sequence produces identical undo/redo state on StudioWorkspace and MemoryPort', () async {
      final dir = Directory.systemTemp.createTempSync('u2_facade_parity_');
      addTearDown(() => dir.deleteSync(recursive: true));
      final ws = StudioWorkspace.open(
        profile: AppProfile(appId: 'studio', region: 'local', features: const {'project.metadata'}),
        databasePath: '${dir.path}/u2_parity.db',
        tenantId: 'local',
        workspaceId: 'u2-ws',
        allowUnqualifiedSqliteForDevelopment: true,
      );
      addTearDown(ws.close);
      ws.openOrCreateProject(projectId: 'proj-u2-ws', title: 'Parity');
      final base = ws.current;
      final memPort = MemoryProjectCommandPort(base);

      final wsFacade = WorkspaceWorkbenchHistoryFacade(ws);
      final memFacade = MemoryPortHistoryFacade(memPort);

      final ops = <EditOperation>[
        const RenameProject('Step 1'),
        const RenameProject('Step 2'),
      ];

      wsFacade.beginPanelSession(label: '重命名');
      memFacade.beginPanelSession(label: '重命名');
      for (final op in ops) {
        wsFacade.previewEdit(op);
        memFacade.previewEdit(op);
      }

      expect(await wsFacade.applyPanelSession(), isTrue);
      expect(await memFacade.applyPanelSession(), isTrue);
      expect(wsFacade.canUndo, memFacade.canUndo);
      expect(ws.current.title, memPort.current.title);

      await wsFacade.undo();
      await memFacade.undo();
      expect(ws.current.title, memPort.current.title);
      expect(wsFacade.canRedo, memFacade.canRedo);

      await wsFacade.redo();
      await memFacade.redo();
      expect(ws.current.title, memPort.current.title);
    });
  });
}
