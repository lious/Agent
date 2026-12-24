part of 'studio_sdk.dart';

/// Multi-operation panel/transaction session bound to an immutable base and writer.
/// Previews live strictly in memory: never persisted to SQLite, never touching
/// undo/redo history or AutosaveScheduler until [StudioWorkspace.commitEditSession].
final class EditSession {
  EditSession._({
    required this.id,
    required this.label,
    required this.base,
    required this._writer,
    this._parent,
  }) : _preview = base;

  final String id;
  final String label;
  final ProjectDocument base;
  final WriterToken _writer;
  final EditSession? _parent;
  final List<EditOperation> _operations = [];
  ProjectDocument _preview;
  int _generation = 0;
  bool _finished = false;

  bool get finished => _finished;
  bool get isNested => _parent != null;
  int get operationCount => _operations.length;
  List<EditOperation> get operations =>
      List<EditOperation>.unmodifiable(_operations);
  ProjectDocument get preview => _preview;
}

extension WorkspaceEditSessions on StudioWorkspace {
  bool get hasActiveEditSession => _editSession != null;

  int get activeEditSessionOpCount {
    var count = 0;
    var s = _editSession;
    while (s != null) {
      count += s._operations.length;
      s = s._parent;
    }
    return count;
  }

  ProjectDocument get editSessionPreview => _editSession?.preview ?? current;

  EditSession beginEditSession({
    String label = '',
    BigInt? expectedRevision,
    EditSession? parent,
  }) {
    _requireMetadata();
    if (_closed || _writer == null) {
      throw const StudioException('PROJECT_NOT_OPEN');
    }
    if (_editGesture != null) {
      throw const StudioException('GESTURE_IN_PROGRESS');
    }
    if (parent != null) {
      _checkEditSession(parent);
      if (parent.isNested) {
        throw const StudioException('EDIT_SESSION_NESTING_LIMIT');
      }
      final child = EditSession._(
        id: _uuid.v7(),
        label: label,
        base: parent._preview,
        writer: parent._writer,
        parent: parent,
      );
      _editSession = child;
      return child;
    }
    if (_editSession != null) {
      throw const StudioException('EDIT_SESSION_IN_PROGRESS');
    }
    final base = current;
    if (expectedRevision != null && base.revision != expectedRevision) {
      throw const StudioException('REVISION_CONFLICT');
    }
    _repository.commandHistory(base.projectId);
    stopTimelinePlayback();
    cancelSourcePreview();
    final session = EditSession._(
      id: _uuid.v7(),
      label: label,
      base: base,
      writer: _writer!,
    );
    _editSession = session;
    return session;
  }

  EditSession _rootEditSession(EditSession session) {
    var cur = session;
    for (var next = cur._parent; next != null; next = cur._parent) {
      cur = next;
    }
    return cur;
  }

  void _checkEditSession(EditSession session) {
    if (_closed || session._finished || !identical(_editSession, session)) {
      throw const StudioException('EDIT_SESSION_NOT_ACTIVE');
    }
    final root = _rootEditSession(session);
    if (!identical(_writer, root._writer) ||
        projectId != root.base.projectId ||
        _repository.writerEpoch(projectId) != root._writer.epoch) {
      throw const StudioException('WRITER_FENCED');
    }
    if (current.hash != root.base.hash) {
      throw const StudioException('REVISION_CONFLICT');
    }
  }

  void _requireSessionOperationAdmitted(EditOperation operation) {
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

  ProjectDocument _applyEphemeralPreview(
    ProjectDocument base,
    EditOperation operation,
    int generation,
  ) {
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
    final allocated = <String, String>{};
    var serial = 0;
    return applyEdit(
      base,
      operation,
      nextVersion: (id) => allocated.putIfAbsent(
        id,
        () => ((versions[id] ?? BigInt.zero) + BigInt.one).toString(),
      ),
      newId: () => 'session-preview-$generation-${serial++}',
    );
  }

  ProjectDocument previewEditSession(
    EditSession session,
    EditOperation operation,
  ) {
    _checkEditSession(session);
    _requireSessionOperationAdmitted(operation);
    final next = _applyEphemeralPreview(
      session._preview,
      operation,
      session._generation + 1,
    );
    session._operations.add(operation);
    session._preview = next;
    session._generation++;
    cancelSourcePreview();
    return next;
  }

  ProjectDocument previewEditSessionAll(
    EditSession session,
    List<EditOperation> operations,
  ) {
    _checkEditSession(session);
    for (final op in operations) {
      _requireSessionOperationAdmitted(op);
    }
    if (operations.isEmpty) return session._preview;
    var candidate = session._preview;
    var gen = session._generation;
    for (final op in operations) {
      gen++;
      candidate = _applyEphemeralPreview(candidate, op, gen);
    }
    session._operations.addAll(operations);
    session._preview = candidate;
    session._generation = gen;
    cancelSourcePreview();
    return candidate;
  }

  ProjectDocument commitEditSession(EditSession session) {
    _checkEditSession(session);
    if (session._parent case final parent?) {
      parent._operations.addAll(session._operations);
      parent._preview = session._preview;
      parent._generation++;
      session._finished = true;
      session._operations.clear();
      _editSession = parent;
      return parent._preview;
    }

    final unchanged =
        session._operations.isEmpty ||
        documentContentHashWithoutClocks(session._preview) ==
            documentContentHashWithoutClocks(session.base);
    if (unchanged) {
      session._finished = true;
      session._operations.clear();
      _editSession = null;
      cancelSourcePreview();
      return current;
    }

    final compound = CompoundEditOperation(
      session._operations,
      label: session.label,
    );
    final receipt = _repository.edit(
      writer: session._writer,
      commandId: session.id,
      receiptKey: session.id,
      expectedRevision: session.base.revision,
      operation: compound,
    );
    session._finished = true;
    session._operations.clear();
    _editSession = null;
    cancelSourcePreview();
    if (receipt.disposition == 'applied') _durableCommit();
    return current;
  }

  ProjectDocument cancelEditSession(EditSession session) {
    if (session._finished) return editSessionPreview;
    if (!identical(_editSession, session)) {
      throw const StudioException('EDIT_SESSION_NOT_ACTIVE');
    }
    session._finished = true;
    session._generation++;
    session._operations.clear();
    if (session._parent case final parent?) {
      _editSession = parent;
      cancelSourcePreview();
      return parent._preview;
    }
    _editSession = null;
    cancelSourcePreview();
    return current;
  }

  void _cancelActiveEditSession() {
    while (_editSession != null) {
      final active = _editSession!;
      active._finished = true;
      active._generation++;
      active._operations.clear();
      _editSession = active._parent;
    }
  }
}
