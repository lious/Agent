import 'dart:convert';
import 'dart:io';

import 'package:studio_collab_edit/studio_collab_edit.dart';
import 'package:studio_contracts/studio_contracts.dart';

/// Independent collab ledger sidecar. Never bumps studio_store user_version.
final class CollabLedgerFileStore {
  CollabLedgerFileStore(this.rootDirectory);

  final Directory rootDirectory;

  File _file(String namespace, String projectId) {
    final safeNs = namespace.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    final safeProject = projectId.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    final dir = Directory('${rootDirectory.path}/collab_ledger/$safeNs');
    return File('${dir.path}/$safeProject.json');
  }

  Future<void> write(CollabLedgerSnapshot snapshot) async {
    final file = _file(snapshot.namespace, snapshot.projectId);
    await file.parent.create(recursive: true);
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsString(jsonEncode(snapshot.toJson()));
    if (await file.exists()) await file.delete();
    await tmp.rename(file.path);
  }

  Future<CollabLedgerSnapshot?> read(String namespace, String projectId) async {
    final file = _file(namespace, projectId);
    if (!await file.exists()) return null;
    final json = jsonDecode(await file.readAsString());
    if (json is! Map) throw const StudioException('COLLAB_LEDGER_CORRUPT');
    return CollabLedgerSnapshot.fromJson(Map<String, Object?>.from(json));
  }
}

/// Independent play session sidecar (JSON snapshot + event log).
final class PlaySessionFileStore {
  PlaySessionFileStore(this.rootDirectory);

  final Directory rootDirectory;

  File _file(String sessionId) {
    final safe = sessionId.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    final dir = Directory('${rootDirectory.path}/play_session');
    return File('${dir.path}/$safe.json');
  }

  Future<void> write(String sessionId, Map<String, Object?> document) async {
    final file = _file(sessionId);
    await file.parent.create(recursive: true);
    final tmp = File('${file.path}.tmp');
    final payload = {
      'schemaVersion': 1,
      'sessionId': sessionId,
      ...document,
    };
    await tmp.writeAsString(jsonEncode(payload));
    if (await file.exists()) await file.delete();
    await tmp.rename(file.path);
  }

  Future<Map<String, Object?>?> read(String sessionId) async {
    final file = _file(sessionId);
    if (!await file.exists()) return null;
    final json = jsonDecode(await file.readAsString());
    if (json is! Map) throw const StudioException('PLAY_LEDGER_CORRUPT');
    return Map<String, Object?>.from(json);
  }
}
