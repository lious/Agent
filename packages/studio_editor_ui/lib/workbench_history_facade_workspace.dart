/// Native IO / SQLite [StudioWorkspace] adapter for [WorkbenchHistoryFacade] (Slice U2).
/// Kept separate from `workbench_history_facade.dart` so the core facade stays 100% Web-safe.
library;

import 'package:studio_sdk/studio_sdk.dart';

import 'workbench_history_facade.dart';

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
