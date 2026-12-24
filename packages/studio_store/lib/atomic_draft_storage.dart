import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:studio_contracts/studio_contracts.dart';

import 'atomic_file.dart';

final class DraftFileRecoveryResult {
  const DraftFileRecoveryResult({
    required this.content,
    this.recoveredFromBackup = false,
    this.warning,
  });

  final String? content;
  final bool recoveredFromBackup;
  final String? warning;
}

/// Crash-safe atomic draft storage using [AtomicFilePublisher]:
/// unique .studio-uuid.pending staging file -> flush -> atomic rename -> parent dir fsync.
/// Maintains a verified .bak backup of the last valid primary file so external
/// corruption of the primary file can be recovered without silently overwriting it.
final class AtomicDraftFileStore {
  AtomicDraftFileStore(this.path, {AtomicFilePublisher? publisher})
      : _publisher = publisher ?? AtomicFilePublisher();

  final String path;
  final AtomicFilePublisher _publisher;

  File get _primary => File(path);
  File get _backup => File('$path.bak');

  /// Removes orphaned staging files left behind by a previous crashed write.
  /// Only deletes app-owned .studio-*.pending files in the parent directory.
  int cleanupOrphanedStaging() {
    final parent = _primary.absolute.parent;
    if (!parent.existsSync()) return 0;
    var removed = 0;
    for (final entity in parent.listSync(followLinks: false)) {
      if (entity is! File) continue;
      final name = p.basename(entity.path);
      if (name.startsWith('.studio-') && name.endsWith('.pending')) {
        try {
          entity.deleteSync();
          removed++;
        } catch (_) {
          // Best-effort cleanup; ignore races.
        }
      }
    }
    return removed;
  }

  Future<String?> read() async {
    if (!await _primary.exists()) return null;
    return _primary.readAsString();
  }

  Future<DraftFileRecoveryResult> readWithRecovery() async {
    cleanupOrphanedStaging();
    final primaryExists = await _primary.exists();
    if (primaryExists) {
      try {
        final raw = await _primary.readAsString();
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          return DraftFileRecoveryResult(content: raw);
        }
      } catch (_) {
        // Fall through to backup recovery without touching corrupted primary.
      }
      if (await _backup.exists()) {
        try {
          final bakRaw = await _backup.readAsString();
          final decoded = jsonDecode(bakRaw);
          if (decoded is Map<String, dynamic>) {
            return DraftFileRecoveryResult(
              content: bakRaw,
              recoveredFromBackup: true,
              warning: '主草稿文件损坏；已从最近完整备份恢复（未覆盖原文件）。',
            );
          }
        } catch (_) {
          // Both primary and backup are unreadable.
        }
      }
      return const DraftFileRecoveryResult(
        content: null,
        warning: '草稿文件损坏且无可用备份；未覆盖原存储。',
      );
    }

    if (await _backup.exists()) {
      try {
        final bakRaw = await _backup.readAsString();
        final decoded = jsonDecode(bakRaw);
        if (decoded is Map<String, dynamic>) {
          return DraftFileRecoveryResult(
            content: bakRaw,
            recoveredFromBackup: true,
            warning: '主草稿文件缺失；已从备份恢复。',
          );
        }
      } catch (_) {
        // Backup unreadable.
      }
    }
    return const DraftFileRecoveryResult(content: null);
  }

  Future<void> write(String json) async {
    final parent = _primary.absolute.parent;
    if (!parent.existsSync()) {
      parent.createSync(recursive: true);
    }

    // Preserve previous valid primary as atomic .bak before replacing primary.
    if (_primary.existsSync()) {
      try {
        final existingBytes = _primary.readAsBytesSync();
        final decoded = jsonDecode(utf8.decode(existingBytes));
        if (decoded is Map<String, dynamic>) {
          _publisher.write(_backup, existingBytes);
        }
      } catch (_) {
        // Never overwrite a valid .bak with a corrupted primary.
      }
    }

    final bytes = utf8.encode(json);
    if (bytes.isEmpty) {
      throw const StudioException('INVALID_DRAFT_PAYLOAD');
    }
    _publisher.write(_primary, bytes);
  }
}
