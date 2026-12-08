/// Injectable browser storage sidecars for collab ledger + play sessions.
/// Host wires localStorage (or a test map). Honest: eviction possible; not SQLite.
library;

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
