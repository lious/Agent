/// Native IO / SQLite [StudioWorkspace] adapter for [WorkbenchHistoryFacade] (Slice U2 + U8b-wire-4).
/// Kept separate from `workbench_history_facade.dart` so the core facade stays 100% Web-safe.
library;

import 'package:studio_sdk/studio_sdk.dart';

import 'workbench_history_facade.dart';

/// Facade for official SQLite-backed [StudioWorkspace] (delegates to U1).
///
/// Slice U8b-wire-4: continuous slider/drag previews via [previewEditStep]
/// accumulate inside an in-memory [PanelPreviewSession] (O(1) per step with
/// deferred validation/canonicalization) and flush to [workspace] only when
/// [previewEdit] is mixed in or [applyPanelSession] commits a net change.
final class WorkspaceWorkbenchHistoryFacade implements WorkbenchHistoryFacade {
  WorkspaceWorkbenchHistoryFacade(this.workspace);

  final StudioWorkspace workspace;
  EditSession? _activeSession;
  PanelPreviewSession? _previewSession;
  Map<String, BigInt> _previewVersions = <String, BigInt>{};
  int _previewIdSeq = 0;
  int _flushedToWorkspaceCount = 0;
  int _debugWorkspacePreviewCalls = 0;

  /// Number of calls forwarded to [StudioWorkspace.previewEditSession] by this
  /// facade instance (diagnostic counter for tests).
  int get debugWorkspacePreviewCalls => _debugWorkspacePreviewCalls;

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
  int get activePanelSessionOpCount {
    final p = _previewSession;
    if (p != null && !p.isClosed) return p.stepCount;
    return workspace.activeEditSessionOpCount;
  }

  @override
  bool get activePanelSessionHasChanges {
    final s = _activeSession;
    if (s == null || s.finished) return false;
    final p = _previewSession;
    if (p != null && !p.isClosed) {
      if (!p.hasOperations) return false;
      return documentContentHashWithoutClocks(p.materialize()) !=
          documentContentHashWithoutClocks(p.base);
    }
    return s.preview.hash != s.base.hash;
  }

  /// Current preview document (materialized lazily from [PanelPreviewSession]
  /// while a panel session is active, otherwise [StudioWorkspace.current]).
  ProjectDocument get editSessionPreview {
    final s = _activeSession;
    final p = _previewSession;
    if (s != null && !s.finished && p != null && !p.isClosed) {
      return p.materialize();
    }
    return workspace.current;
  }

  /// Lightweight O(1) preview step for continuous panel drags (Slice U8b-wire-4).
  void previewEditStep(EditOperation operation) {
    final s = _activeSession;
    final p = _previewSession;
    if (s == null || s.finished || p == null || p.isClosed) {
      throw const StudioException('EDIT_SESSION_NOT_ACTIVE');
    }
    _requireSessionOperationAdmitted(operation);
    _applyStepAtomically(p, operation);
  }

  /// Legacy immediate-materialization preview path.
  ///
  /// When mixed with [previewEditStep] in the same session, flushes any
  /// unflushed steps to [workspace] first so operation order is preserved with
  /// zero duplicates and zero loss.
  ProjectDocument previewEdit(EditOperation operation) {
    final s = _activeSession;
    final p = _previewSession;
    if (s == null || s.finished || p == null || p.isClosed) {
      throw const StudioException('EDIT_SESSION_NOT_ACTIVE');
    }
    _requireSessionOperationAdmitted(operation);
    _flushUnflushedToWorkspace(s, p);
    final next = _workspacePreview(s, operation);
    _applyStepAtomically(p, operation);
    _flushedToWorkspaceCount = p.operations.length;
    return next;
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
    final session = workspace.beginEditSession(label: label);
    _activeSession = session;
    _previewSession = PanelPreviewSession.open(session.base);
    _previewVersions = _collectMaxVersions(session.base);
    _previewIdSeq = 0;
    _flushedToWorkspaceCount = 0;
  }

  @override
  void cancelPanelSession() {
    final s = _activeSession;
    final p = _previewSession;
    _clearSessionState();
    if (p != null && !p.isClosed) {
      p.cancel();
    }
    if (s != null && !s.finished) {
      workspace.cancelEditSession(s);
    }
  }

  @override
  Future<bool> applyPanelSession() async {
    final s = _activeSession;
    final p = _previewSession;
    if (s == null) return false;
    try {
      if (p != null && !p.isClosed) {
        final compound = p.buildApplyOperation(
          currentRevision: workspace.current.revision,
          label: s.label,
        );
        if (compound == null) {
          _clearSessionState();
          p.cancel();
          if (!s.finished) {
            workspace.cancelEditSession(s);
          }
          return false;
        }
        _flushUnflushedToWorkspace(s, p);
        p.cancel();
      }
      _clearSessionState();
      final beforeRev = workspace.current.revision;
      final after = workspace.commitEditSession(s);
      return after.revision != beforeRev;
    } catch (_) {
      _clearSessionState();
      if (p != null && !p.isClosed) {
        p.cancel();
      }
      rethrow;
    }
  }

  void _clearSessionState() {
    _activeSession = null;
    _previewSession = null;
    _previewVersions = <String, BigInt>{};
    _previewIdSeq = 0;
    _flushedToWorkspaceCount = 0;
  }

  ProjectDocument _workspacePreview(EditSession s, EditOperation op) {
    _debugWorkspacePreviewCalls++;
    return workspace.previewEditSession(s, op);
  }

  void _flushUnflushedToWorkspace(EditSession s, PanelPreviewSession p) {
    final ops = p.operations;
    if (_flushedToWorkspaceCount >= ops.length) return;
    final tail = ops.sublist(_flushedToWorkspaceCount);
    final batch = tail.length == 1
        ? tail.single
        : CompoundEditOperation(tail, label: s.label);
    _workspacePreview(s, batch);
    _flushedToWorkspaceCount = ops.length;
  }

  void _applyStepAtomically(PanelPreviewSession p, EditOperation operation) {
    final savedVersions = Map<String, BigInt>.from(_previewVersions);
    final savedIdSeq = _previewIdSeq;
    try {
      p.previewStep(
        operation,
        nextVersion: (id) {
          final next = (_previewVersions[id] ?? BigInt.zero) + BigInt.one;
          _previewVersions[id] = next;
          return next.toString();
        },
        newId: () => 'ws-facade-preview-${++_previewIdSeq}',
      );
    } catch (_) {
      _previewVersions = savedVersions;
      _previewIdSeq = savedIdSeq;
      rethrow;
    }
  }

  static void _requireSessionOperationAdmitted(EditOperation operation) {
    if (operation is CompoundEditOperation) {
      for (final step in operation.operations) {
        _requireSessionOperationAdmitted(step);
      }
      return;
    }
    if (operation is AppendVideoAsset ||
        operation is AttachPreviewProxies ||
        operation is DiscardPreviewProxies ||
        operation is CommitNestedWriteback) {
      throw const StudioException('CONTROLLED_IMPORT_REQUIRED');
    }
  }

  static Map<String, BigInt> _collectMaxVersions(ProjectDocument base) {
    final versions = <String, BigInt>{};
    void collect(dynamic node) {
      if (node is Map) {
        if (node['id'] is String && node['version'] is String) {
          final parsed = BigInt.tryParse(node['version'] as String);
          if (parsed != null &&
              parsed > (versions[node['id']] ?? BigInt.zero)) {
            versions[node['id'] as String] = parsed;
          }
        }
        for (final child in node.values) {
          collect(child);
        }
      } else if (node is List) {
        for (final child in node) {
          collect(child);
        }
      }
    }

    collect(base.toJson());
    return versions;
  }
}
