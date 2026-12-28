import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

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

Future<void> _runAtomicDraftWriteInIsolate(String path, List<int> bytes) {
  return Isolate.run(() => _performAtomicDraftWriteSync(path, bytes));
}

Future<void> _runRecoveryWriteInIsolate(String targetPath, List<int> payloadBytes) {
  return Isolate.run(() {
    final file = File(targetPath);
    if (!file.parent.existsSync()) {
      file.parent.createSync(recursive: true);
    }
    AtomicFilePublisher().write(file, payloadBytes);
  });
}

void _performAtomicDraftWriteSync(String path, List<int> bytes) {
  final primary = File(path);
  final backup = File('$path.bak');
  final publisher = AtomicFilePublisher();
  final parent = primary.absolute.parent;
  if (!parent.existsSync()) {
    parent.createSync(recursive: true);
  }

  // Preserve previous valid primary as atomic .bak before replacing primary.
  if (primary.existsSync()) {
    try {
      final existingBytes = primary.readAsBytesSync();
      final decoded = jsonDecode(utf8.decode(existingBytes));
      if (decoded is Map<String, dynamic>) {
        publisher.write(backup, existingBytes);
      }
    } catch (_) {
      // Never overwrite a valid .bak with a corrupted primary.
    }
  }

  publisher.write(primary, bytes);
}

/// Crash-safe atomic draft storage using [AtomicFilePublisher]:
/// unique .studio-uuid.pending staging file -> flush -> atomic rename -> parent dir fsync.
/// Maintains a verified .bak backup of the last valid primary file so external
/// corruption of the primary file can be recovered without silently overwriting it.
/// Native writes are serialized in a background isolate so the UI isolate is not blocked.
final class AtomicDraftFileStore {
  AtomicDraftFileStore(
    this.path, {
    AtomicFilePublisher? publisher,
    this.useBackgroundIsolate = true,
  }) : _customPublisher = publisher;

  final String path;
  final AtomicFilePublisher? _customPublisher;
  final bool useBackgroundIsolate;

  Future<void> _serialQueue = Future<void>.value();
  int lastSerializedDraftCount = 0;
  int lastSerializedByteCount = 0;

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
    await _serialQueue.catchError((_) {});
    if (!await _primary.exists()) return null;
    return _primary.readAsString();
  }

  Future<DraftFileRecoveryResult> readWithRecovery() async {
    await _serialQueue.catchError((_) {});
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

  Future<void> write(String json) {
    final bytes = utf8.encode(json);
    if (bytes.isEmpty) {
      return Future<void>.error(const StudioException('INVALID_DRAFT_PAYLOAD'));
    }
    var draftCount = 0;
    try {
      final decoded = jsonDecode(json);
      if (decoded is Map && decoded['drafts'] is List) {
        draftCount = (decoded['drafts'] as List).length;
      }
    } catch (_) {}

    final completer = Completer<void>();
    _serialQueue = _serialQueue.catchError((_) {}).then((_) async {
      try {
        final custom = _customPublisher;
        if (custom != null || !useBackgroundIsolate) {
          final pub = custom ?? AtomicFilePublisher();
          final parent = _primary.absolute.parent;
          if (!parent.existsSync()) {
            parent.createSync(recursive: true);
          }
          if (_primary.existsSync()) {
            try {
              final existingBytes = _primary.readAsBytesSync();
              final decoded = jsonDecode(utf8.decode(existingBytes));
              if (decoded is Map<String, dynamic>) {
                pub.write(_backup, existingBytes);
              }
            } catch (_) {}
          }
          pub.write(_primary, bytes);
        } else {
          final targetPath = path;
          await _runAtomicDraftWriteInIsolate(targetPath, bytes);
        }
        lastSerializedDraftCount = draftCount;
        lastSerializedByteCount = bytes.length;
        completer.complete();
      } catch (e, st) {
        completer.completeError(e, st);
      }
    });
    return completer.future;
  }
}

/// Native per-draft autosave recovery store under `<projectRoot>/recovery/`.
/// Persists the most recent 20 recovery records atomically so they survive app restart.
final class NativeAutosaveRecoveryFileStore {
  NativeAutosaveRecoveryFileStore({this.maxRecords = 20});

  final int maxRecords;
  Future<void> _serialQueue = Future<void>.value();

  static String _safeDraftFileName(String draftId) {
    final cleaned = draftId.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    return cleaned.isEmpty ? 'draft' : cleaned;
  }

  File recoveryFileFor({required String draftId, required String projectRoot}) {
    final safe = _safeDraftFileName(draftId);
    return File(p.join(projectRoot, 'recovery', '${safe}_autosave_records.json'));
  }

  Future<void> saveRawRecords({
    required String draftId,
    required String projectRoot,
    required List<Map<String, dynamic>> records,
  }) {
    final trimmed = records.length > maxRecords
        ? records.sublist(records.length - maxRecords)
        : List<Map<String, dynamic>>.from(records);
    final targetPath = recoveryFileFor(draftId: draftId, projectRoot: projectRoot).path;
    final payloadBytes = utf8.encode(
      jsonEncode({'schema': 1, 'draftId': draftId, 'records': trimmed}),
    );
    final completer = Completer<void>();
    _serialQueue = _serialQueue.catchError((_) {}).then((_) async {
      try {
        await _runRecoveryWriteInIsolate(targetPath, payloadBytes);
        completer.complete();
      } catch (e, st) {
        completer.completeError(e, st);
      }
    });
    return completer.future;
  }

  Future<List<Map<String, dynamic>>> loadRawRecords({
    required String draftId,
    required String projectRoot,
  }) async {
    await _serialQueue.catchError((_) {});
    final file = recoveryFileFor(draftId: draftId, projectRoot: projectRoot);
    if (!await file.exists()) return const <Map<String, dynamic>>[];
    try {
      final raw = await file.readAsString();
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return const <Map<String, dynamic>>[];
      final list = decoded['records'];
      if (list is! List) return const <Map<String, dynamic>>[];
      final result = <Map<String, dynamic>>[
        for (final item in list)
          if (item is Map) Map<String, dynamic>.from(item),
      ];
      if (result.length > maxRecords) {
        return result.sublist(result.length - maxRecords);
      }
      return result;
    } catch (_) {
      return const <Map<String, dynamic>>[];
    }
  }
}
