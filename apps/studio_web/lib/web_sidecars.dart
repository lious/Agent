/// Injectable browser storage sidecars for collab ledger + play sessions.
/// Host wires localStorage (or a test map). Honest: eviction possible; not SQLite.
library;

import 'package:studio_editor_ui/professional_workbench_controller.dart';
import 'package:studio_editor_ui/studio_workbench_models.dart';

import 'dart:convert';

import 'package:studio_collab_edit/studio_collab_edit.dart';

typedef WebStorageGet = String? Function(String key);
typedef WebStorageSet = void Function(String key, String value);

final class WebCollabLedgerStore {
  WebCollabLedgerStore({
    required WebStorageGet getItem,
    required WebStorageSet setItem,
    this.prefix = 'studio.collab.ledger.v1',
  })  : _getItem = getItem,
        _setItem = setItem;

  final String prefix;
  final WebStorageGet _getItem;
  final WebStorageSet _setItem;

  String _key(String namespace, String projectId) =>
      '$prefix:${Uri.encodeComponent(namespace)}:${Uri.encodeComponent(projectId)}';

  Future<void> write(CollabLedgerSnapshot snapshot) async {
    _setItem(
      _key(snapshot.namespace, snapshot.projectId),
      jsonEncode(snapshot.toJson()),
    );
  }

  Future<CollabLedgerSnapshot?> read(String namespace, String projectId) async {
    final raw = _getItem(_key(namespace, projectId));
    if (raw == null) return null;
    final json = jsonDecode(raw);
    if (json is! Map) return null;
    return CollabLedgerSnapshot.fromJson(Map<String, Object?>.from(json));
  }
}

final class WebPlaySessionStore {
  WebPlaySessionStore({
    required WebStorageGet getItem,
    required WebStorageSet setItem,
    this.prefix = 'studio.play.session.v1',
  })  : _getItem = getItem,
        _setItem = setItem;

  final String prefix;
  final WebStorageGet _getItem;
  final WebStorageSet _setItem;

  String _key(String sessionId) => '$prefix:${Uri.encodeComponent(sessionId)}';

  Future<void> write(String sessionId, Map<String, Object?> document) async {
    _setItem(
      _key(sessionId),
      jsonEncode({
        'schemaVersion': 1,
        'sessionId': sessionId,
        ...document,
      }),
    );
  }

  Future<Map<String, Object?>?> read(String sessionId) async {
    final raw = _getItem(_key(sessionId));
    if (raw == null) return null;
    final json = jsonDecode(raw);
    if (json is! Map) return null;
    return Map<String, Object?>.from(json);
  }
}

/// Web render queue persistence over browser `localStorage` (key
/// `studio.renderQueue.<draftId>`; never `indexedDB`).
final class WebLocalStorageRenderQueuePort implements RenderQueueStoragePort {
  WebLocalStorageRenderQueuePort({
    required this.getItem,
    required this.setItem,
  });

  final WebStorageGet getItem;
  final WebStorageSet setItem;

  static String storageKeyFor(String draftId) => 'studio.renderQueue.$draftId';

  @override
  RenderQueueStorageMode storageModeFor({String? projectRoot}) =>
      RenderQueueStorageMode.webLocalStorage;

  @override
  Future<String?> readQueueJson({
    required String draftId,
    String? projectRoot,
    bool savedProjectOnly = false,
  }) async => getItem(storageKeyFor(draftId));

  @override
  Future<void> writeQueueJson({
    required String draftId,
    String? projectRoot,
    required String jsonText,
  }) async {
    setItem(storageKeyFor(draftId), jsonText);
  }

  @override
  Future<bool> migrateUnsavedToProject({
    required String draftId,
    required String projectRoot,
  }) async => false;
}

/// Web named workspace layout persistence over browser `localStorage`
/// (default key `studio.workspaceLayouts.v1`).
final class WebLocalStorageWorkspaceLayoutStoragePort
    implements WorkspaceLayoutStoragePort {
  WebLocalStorageWorkspaceLayoutStoragePort({
    required this.getItem,
    required this.setItem,
    this.key = kWebWorkspaceLayoutsStorageKey,
  });

  final WebStorageGet getItem;
  final WebStorageSet setItem;
  final String key;

  @override
  WorkspaceLayoutStorageMode get storageMode =>
      WorkspaceLayoutStorageMode.webLocalStorage;

  @override
  String? readRawJson() => getItem(key);

  @override
  void writeRawJson(String jsonText) {
    setItem(key, jsonText);
  }
}
