/// Unified workbench Undo/Redo & Panel Edit Session facade (Slice U2).
/// Pure Dart/Flutter Web-safe (zero native IO or legacy material imports).
library;

import 'package:studio_document/studio_document.dart';

import 'ai_project_writeback.dart';
import 'draft_bound_project_port.dart';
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

  /// Panel-session local history depth (0 outside a panel session).
  bool get canPanelLocalUndo => session.canPanelLocalUndo;
  bool get canPanelLocalRedo => session.canPanelLocalRedo;
  int get panelLocalUndoDepth => session.panelLocalUndoDepth;
  int get panelLocalRedoDepth => session.panelLocalRedoDepth;

  /// Scope-aware availability: local stack inside a panel session, global
  /// stack otherwise.
  bool get canUndoActiveScope => session.canUndoActiveScope;
  bool get canRedoActiveScope => session.canRedoActiveScope;

  /// Scope-aware Undo/Redo (CapCut / Adobe aligned). Inside a panel session
  /// routes strictly to the local stack and never penetrates the global one.
  Future<bool> undoActiveScope() async => session.undoActiveScope();
  Future<bool> redoActiveScope() async => session.redoActiveScope();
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

  /// Current cached preview document for the active panel session (or baseline).
  ProjectDocument get editSessionPreview => port.editSessionPreview;

  /// Applies a lightweight deferred preview step when backed by
  /// [MemoryProjectCommandPort] or [DraftBoundProjectPort], falling back to
  /// [SessionProjectCommandPort.previewEditSession] for custom ports.
  void previewEditStep(EditOperation operation) {
    final p = port;
    if (p is MemoryProjectCommandPort) {
      p.previewEditSessionStep(operation);
      return;
    }
    if (p is DraftBoundProjectPort) {
      p.previewEditSessionStep(operation);
      return;
    }
    p.previewEditSession(operation);
  }

  /// Backward-compatible synchronous preview step (triggers one cached
  /// materialize on [MemoryProjectCommandPort] / [DraftBoundProjectPort]).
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
