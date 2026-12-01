/// Browser IndexedDB adapter for the web-safe project command port.
/// This library does not import dart:io.
library;

import 'package:studio_document/studio_document.dart';
import 'package:studio_editor_ui/ai_project_writeback.dart';

import 'browser_store.dart';

final class BrowserProjectCommandPort implements ProjectCommandPort {
  BrowserProjectCommandPort(this.store, this.projectId, ProjectDocument seed)
    : _current = seed;

  final BrowserProjectStore store;
  final String projectId;
  ProjectDocument _current;
  var _canUndo = false;
  var _canRedo = false;

  @override
  ProjectDocument get current => _current;
  @override
  bool get canUndo => _canUndo;
  @override
  bool get canRedo => _canRedo;
  @override
  bool get manualEditingAvailable => true;

  Future<void> _refreshFlags() async {
    final flags = await store.historyFlags(projectId);
    _canUndo = flags.canUndo;
    _canRedo = flags.canRedo;
  }

  Future<void> syncFrom(ProjectDocument document) async {
    _current = document;
    await _refreshFlags();
  }

  @override
  Future<ProjectDocument> edit(
    EditOperation operation, {
    required BigInt expectedRevision,
  }) async {
    final next = await store.edit(
      projectId,
      operation,
      commandId:
          'browser-ai-${DateTime.now().microsecondsSinceEpoch}',
      expectedRevision: expectedRevision,
    );
    _current = next;
    await _refreshFlags();
    return next;
  }

  @override
  Future<ProjectDocument> undo({required BigInt expectedRevision}) async {
    final next = await store.undo(projectId, expectedRevision: expectedRevision);
    _current = next;
    await _refreshFlags();
    return next;
  }

  @override
  Future<ProjectDocument> redo({required BigInt expectedRevision}) async {
    final next = await store.redo(projectId, expectedRevision: expectedRevision);
    _current = next;
    await _refreshFlags();
    return next;
  }
}
