import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:studio_editor_ui/creation_drafts_storage.dart';

/// Desktop-only delegate. Editor UI never imports this library.
/// Uses unique staging file + flush + atomic rename + verified .bak backup +
/// startup orphan .pending cleanup.
final class FileCreationDraftsStorage implements CreationDraftsStorage {
  FileCreationDraftsStorage(this.path) {
    _cleanupOrphanedStaging();
  }

  final String path;
  static final Random _rng = Random.secure();

  File get _primary => File(path);
  File get _backup => File('$path.bak');

  void _cleanupOrphanedStaging() {
    final parent = _primary.absolute.parent;
    if (!parent.existsSync()) return;
    for (final entity in parent.listSync(followLinks: false)) {
      if (entity is! File) continue;
      final name = entity.uri.pathSegments.isEmpty
          ? entity.path
          : entity.uri.pathSegments.last;
      if (name.startsWith('.studio-draft-') && name.endsWith('.pending')) {
        try {
          entity.deleteSync();
        } catch (_) {}
      }
    }
  }

  String _nextStagingPath() {
    final parent = _primary.absolute.parent.path;
    final stamp = DateTime.now().microsecondsSinceEpoch;
    final nonce = _rng.nextInt(1 << 30).toRadixString(16);
    return '$parent/.studio-draft-$stamp-$nonce.pending';
  }

  @override
  Future<String?> read() async {
    _cleanupOrphanedStaging();
    if (await _primary.exists()) {
      try {
        final raw = await _primary.readAsString();
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) return raw;
      } catch (_) {
        // Primary corrupted; try verified backup without overwriting primary.
        if (await _backup.exists()) {
          try {
            final bak = await _backup.readAsString();
            final decoded = jsonDecode(bak);
            if (decoded is Map<String, dynamic>) return bak;
          } catch (_) {}
        }
        return _primary.readAsString();
      }
    }
    if (await _backup.exists()) {
      return _backup.readAsString();
    }
    return null;
  }

  @override
  Future<void> write(String json) async {
    await _primary.parent.create(recursive: true);
    if (await _primary.exists()) {
      try {
        final existing = await _primary.readAsString();
        if (jsonDecode(existing) is Map<String, dynamic>) {
          final bakStage = File(_nextStagingPath());
          try {
            await bakStage.writeAsString(existing, flush: true);
            await bakStage.rename(_backup.path);
          } finally {
            if (await bakStage.exists()) {
              await bakStage.delete();
            }
          }
        }
      } catch (_) {
        // Keep previous valid backup if primary is corrupt.
      }
    }
    final pending = File(_nextStagingPath());
    try {
      await pending.writeAsString(json, flush: true);
      await pending.rename(_primary.path);
    } finally {
      if (await pending.exists()) {
        await pending.delete();
      }
    }
  }
}
