/// Binds collab to the open creation-hub draft's project document.
/// Web-safe: no dart:io.
library;

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_editor_ui/ai_project_writeback.dart';
import 'package:studio_editor_ui/creation_drafts.dart';

/// One shared [ProjectCommandPort] per open draft. Edits mutate this port and
/// are written back into [CreationDraft.project], preserving workbench fields.
final class DraftBoundProjectPort implements SessionProjectCommandPort {
  DraftBoundProjectPort._(this.draftId, this._port, this._persist);

  final String draftId;
  final MemoryProjectCommandPort _port;
  final void Function(ProjectDocument document) _persist;

  static DraftBoundProjectPort bind({
    required CreationDraft draft,
    required Map<String, dynamic> Function() readProject,
    required void Function(Map<String, dynamic> project) writeProject,
  }) {
    final document = documentForDraft(draft);
    final port = MemoryProjectCommandPort(document);
    return DraftBoundProjectPort._(draft.id, port, (doc) {
      final current = Map<String, dynamic>.from(readProject());
      if (_looksLikeBareProjectDocument(current)) {
        writeProject(Map<String, dynamic>.from(doc.toJson()));
      } else {
        current['collabDocument'] = doc.toJson();
        writeProject(current);
      }
    });
  }

  static bool _looksLikeBareProjectDocument(Map<String, dynamic> json) {
    return json.containsKey('projectId') &&
        json.containsKey('namespace') &&
        json.containsKey('revision') &&
        !json.containsKey('clips');
  }

  /// Prefer embedded collab document, else bare ProjectDocument, else empty
  /// document that still carries the draft identity (not a hub fixture).
  static ProjectDocument documentForDraft(CreationDraft draft) {
    final raw = draft.project;
    if (raw.isEmpty) {
      return ProjectDocument.empty(
        namespace: Namespace('studio', 'local', 'draft-${draft.id}'),
        projectId: draft.id,
        title: draft.title,
      );
    }
    final embedded = raw['collabDocument'];
    if (embedded is Map) {
      try {
        return ProjectDocument.fromJson(Map<String, dynamic>.from(embedded));
      } catch (_) {/* fall through */}
    }
    if (_looksLikeBareProjectDocument(raw)) {
      try {
        return ProjectDocument.fromJson(Map<String, dynamic>.from(raw));
      } catch (_) {/* fall through */}
    }
    return ProjectDocument.empty(
      namespace: Namespace('studio', 'local', 'draft-${draft.id}'),
      projectId: draft.id,
      title: draft.title,
    );
  }

  @override
  ProjectDocument get current => _port.current;
  @override
  bool get canUndo => _port.canUndo;
  @override
  bool get canRedo => _port.canRedo;
  @override
  int get undoDepth => _port.undoDepth;
  @override
  int get redoDepth => _port.redoDepth;
  @override
  bool get hasActiveEditSession => _port.hasActiveEditSession;
  @override
  String? get activeEditSessionLabel => _port.activeEditSessionLabel;
  @override
  int get activeEditSessionOpCount => _port.activeEditSessionOpCount;
  @override
  bool get activeEditSessionHasChanges => _port.activeEditSessionHasChanges;
  @override
  ProjectDocument get editSessionPreview => _port.editSessionPreview;
  @override
  bool get manualEditingAvailable => _port.manualEditingAvailable;

  @override
  void beginEditSession({String label = ''}) =>
      _port.beginEditSession(label: label);

  /// Applies a lightweight deferred preview step without persisting the draft
  /// or paying full-document materialize; callers read [editSessionPreview]
  /// when a validated [ProjectDocument] is needed.
  void previewEditSessionStep(EditOperation operation) =>
      _port.previewEditSessionStep(operation);

  /// Backward-compatible synchronous preview step (triggers one cached
  /// materialize on the underlying [PanelPreviewSession], zero draft writes).
  @override
  ProjectDocument previewEditSession(EditOperation operation) =>
      _port.previewEditSession(operation);

  @override
  void cancelEditSession() => _port.cancelEditSession();

  @override
  Future<ProjectDocument> commitEditSession() async {
    final beforeRev = _port.current.revision;
    final next = await _port.commitEditSession();
    if (next.revision != beforeRev) {
      _persist(next);
    }
    return next;
  }

  @override
  Future<ProjectDocument> edit(
    EditOperation operation, {
    required BigInt expectedRevision,
  }) async {
    final next =
        await _port.edit(operation, expectedRevision: expectedRevision);
    _persist(next);
    return next;
  }

  @override
  Future<ProjectDocument> undo({required BigInt expectedRevision}) async {
    final next = await _port.undo(expectedRevision: expectedRevision);
    _persist(next);
    return next;
  }

  @override
  Future<ProjectDocument> redo({required BigInt expectedRevision}) async {
    final next = await _port.redo(expectedRevision: expectedRevision);
    _persist(next);
    return next;
  }
}
