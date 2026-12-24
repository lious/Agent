/// Unified workbench Undo/Redo & Panel Edit Session facade (Slice U2).
/// Pure Dart/Flutter Web-safe (zero native IO or legacy material imports).
library;

import 'package:studio_sdk/studio_sdk.dart';

import 'ai_project_writeback.dart';
import 'studio_workbench_models.dart';
import 'workbench_session.dart';

/// Unified Undo/Redo & transactional panel edit session contract across all
/// workbench backends (StudioWorkspace, DesktopWorkbenchSession, Memory/Draft
/// command ports, and StudioWorkbenchController).
abstract interface class WorkbenchHistoryFacade {
  bool get canUndo;
  bool get canRedo;
  int get undoDepth;
  int get redoDepth;

  bool get hasActivePanelSession;
  String? get activePanelSessionLabel;
  int get activePanelSessionOpCount;
  bool get activePanelSessionHasChanges;

  Future<void> undo();
  Future<void> redo();

  void beginPanelSession({String label = ''});
  void cancelPanelSession();
  Future<bool> applyPanelSession();
}

/// Plan A facade for [DesktopWorkbenchSession] (draft timeline).
final class DesktopSessionHistoryFacade implements WorkbenchHistoryFacade {
  DesktopSessionHistoryFacade(this.session);

  final DesktopWorkbenchSession session;

  @override
  bool get canUndo => session.canUndo;
  @override
  bool get canRedo => session.canRedo;
  @override
  int get undoDepth => session.undoDepth;
  @override
  int get redoDepth => session.redoDepth;

  @override
  bool get hasActivePanelSession => session.hasActivePanelSession;
  @override
  String? get activePanelSessionLabel => session.activePanelSessionLabel;
  @override
  int get activePanelSessionOpCount => session.activePanelSessionOpCount;
  @override
  bool get activePanelSessionHasChanges => session.activePanelSessionHasChanges;

  @override
  Future<void> undo() async => session.undo();

  @override
  Future<void> redo() async => session.redo();

  @override
  void beginPanelSession({String label = ''}) =>
      session.beginPanelSession(label: label);

  @override
  void cancelPanelSession() => session.cancelPanelSession();

  @override
  Future<bool> applyPanelSession() async => session.applyPanelSession();
}

/// Facade for official SQLite-backed [StudioWorkspace] (delegates to U1).
final class WorkspaceWorkbenchHistoryFacade implements WorkbenchHistoryFacade {
  WorkspaceWorkbenchHistoryFacade(this.workspace);

  final StudioWorkspace workspace;
  EditSession? _activeSession;

  @override
  bool get canUndo => workspace.canUndo;
  @override
  bool get canRedo => workspace.canRedo;
  @override
  int get undoDepth => workspace.canUndo ? 1 : 0;
  @override
  int get redoDepth => workspace.canRedo ? 1 : 0;

  @override
  bool get hasActivePanelSession => workspace.hasActiveEditSession;
  @override
  String? get activePanelSessionLabel => _activeSession?.label;
  @override
  int get activePanelSessionOpCount => workspace.activeEditSessionOpCount;
  @override
  bool get activePanelSessionHasChanges {
    final s = _activeSession;
    if (s == null || s.finished) return false;
    return s.preview.hash != s.base.hash;
  }

  ProjectDocument previewEdit(EditOperation operation) {
    final s = _activeSession;
    if (s == null || s.finished) {
      throw const StudioException('EDIT_SESSION_NOT_ACTIVE');
    }
    return workspace.previewEditSession(s, operation);
  }

  @override
  Future<void> undo() async {
    workspace.undo(expectedRevision: workspace.current.revision);
  }

  @override
  Future<void> redo() async {
    workspace.redo(expectedRevision: workspace.current.revision);
  }

  @override
  void beginPanelSession({String label = ''}) {
    _activeSession = workspace.beginEditSession(label: label);
  }

  @override
  void cancelPanelSession() {
    final s = _activeSession;
    if (s == null) return;
    _activeSession = null;
    if (!s.finished) {
      workspace.cancelEditSession(s);
    }
  }

  @override
  Future<bool> applyPanelSession() async {
    final s = _activeSession;
    if (s == null) return false;
    _activeSession = null;
    final beforeRev = workspace.current.revision;
    final after = workspace.commitEditSession(s);
    return after.revision != beforeRev;
  }
}

/// Facade for [MemoryProjectCommandPort] and [DraftBoundProjectPort] (S-3).
final class MemoryPortHistoryFacade implements WorkbenchHistoryFacade {
  MemoryPortHistoryFacade(this.port);

  final SessionProjectCommandPort port;

  @override
  bool get canUndo => port.canUndo;
  @override
  bool get canRedo => port.canRedo;
  @override
  int get undoDepth => port.undoDepth;
  @override
  int get redoDepth => port.redoDepth;

  @override
  bool get hasActivePanelSession => port.hasActiveEditSession;
  @override
  String? get activePanelSessionLabel => port.activeEditSessionLabel;
  @override
  int get activePanelSessionOpCount => port.activeEditSessionOpCount;
  @override
  bool get activePanelSessionHasChanges => port.activeEditSessionHasChanges;

  ProjectDocument previewEdit(EditOperation operation) =>
      port.previewEditSession(operation);

  @override
  Future<void> undo() async {
    await port.undo(expectedRevision: port.current.revision);
  }

  @override
  Future<void> redo() async {
    await port.redo(expectedRevision: port.current.revision);
  }

  @override
  void beginPanelSession({String label = ''}) =>
      port.beginEditSession(label: label);

  @override
  void cancelPanelSession() => port.cancelEditSession();

  @override
  Future<bool> applyPanelSession() async {
    final beforeRev = port.current.revision;
    final after = await port.commitEditSession();
    return after.revision != beforeRev;
  }
}

/// Compatibility facade for [StudioWorkbenchController] (S-2).
final class StudioWorkbenchControllerHistoryFacade
    implements WorkbenchHistoryFacade {
  StudioWorkbenchControllerHistoryFacade(this.controller);

  final StudioWorkbenchController controller;

  @override
  bool get canUndo => controller.canUndo;
  @override
  bool get canRedo => controller.canRedo;
  @override
  int get undoDepth => controller.undoDepth;
  @override
  int get redoDepth => controller.redoDepth;

  @override
  bool get hasActivePanelSession => controller.hasActivePanelSession;
  @override
  String? get activePanelSessionLabel => controller.activePanelSessionLabel;
  @override
  int get activePanelSessionOpCount => controller.activePanelSessionOpCount;
  @override
  bool get activePanelSessionHasChanges =>
      controller.activePanelSessionHasChanges;

  @override
  Future<void> undo() async => controller.undo();

  @override
  Future<void> redo() async => controller.redo();

  @override
  void beginPanelSession({String label = ''}) =>
      controller.beginPanelSession(label: label);

  @override
  void cancelPanelSession() => controller.cancelPanelSession();

  @override
  Future<bool> applyPanelSession() async => controller.applyPanelSession();
}
