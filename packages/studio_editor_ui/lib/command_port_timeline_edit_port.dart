/// Web-safe [TimelineEditPort] adapter over [ProjectCommandPort]
/// (Workspace / Memory / DraftBound / Browser) for Slice A4.
library;

import 'package:studio_agent/timeline_capability_router.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';

import 'ai_project_writeback.dart';

/// Adapts any [ProjectCommandPort] to [TimelineEditPort] so that the same
/// [TimelineCapabilityRouter] executes identically across SQLite workspace,
/// in-memory, draft-bound, and browser command stacks.
final class CommandPortTimelineEditPort implements TimelineEditPort {
  CommandPortTimelineEditPort(
    this.port, {
    this.supportsCompound = true,
    this.isPanelSessionActive,
  });

  final ProjectCommandPort port;

  /// Optional predicate checked before commit/undo/redo to enforce
  /// `PANEL_SESSION_ACTIVE` even when `widget.projectPort != null`.
  final bool Function()? isPanelSessionActive;

  @override
  final bool supportsCompound;

  @override
  ProjectDocument get current => port.current;

  @override
  BigInt get revision => port.current.revision;

  bool get canUndo => port.canUndo;
  bool get canRedo => port.canRedo;

  void _guardPanelSession() {
    if (isPanelSessionActive?.call() == true) {
      throw const StudioException('PANEL_SESSION_ACTIVE', 'panelSession');
    }
  }

  void _guardWorkbenchOnlyOps(EditOperation op) {
    if (op is PasteClips) {
      throw const StudioException('WORKBENCH_PORT_REQUIRED', 'pasteClips');
    }
    if (op is CommitNestedWriteback) {
      throw const StudioException(
        'WORKBENCH_PORT_REQUIRED',
        'commitNestedWriteback',
      );
    }
    if (op is CompoundEditOperation) {
      for (final child in op.operations) {
        _guardWorkbenchOnlyOps(child);
      }
    }
  }

  @override
  Future<ProjectDocument> commit(
    EditOperation op, {
    required BigInt expectedRevision,
  }) async {
    _guardPanelSession();
    _guardWorkbenchOnlyOps(op);
    return port.edit(op, expectedRevision: expectedRevision);
  }

  @override
  Future<ProjectDocument> undo({required BigInt expectedRevision}) async {
    _guardPanelSession();
    return port.undo(expectedRevision: expectedRevision);
  }

  @override
  Future<ProjectDocument> redo({required BigInt expectedRevision}) async {
    _guardPanelSession();
    return port.redo(expectedRevision: expectedRevision);
  }
}
