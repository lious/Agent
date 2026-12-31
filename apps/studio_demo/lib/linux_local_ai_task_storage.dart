/// Group A #4: Desktop dart:io atomic file storage for local AI background
/// task snapshots and artifact SHA-256 verification.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:studio_editor_ui/local_ai_task_persistence.dart';
import 'package:studio_model_install/studio_model_install.dart';

final class LinuxLocalAiTaskStorage
    implements LocalAiTaskStoragePort, LocalAiTaskBackupPort {
  LinuxLocalAiTaskStorage({required this.directory});

  final Directory directory;

  static int _tmpSeq = 0;
  static final Map<String, Future<void>> _draftQueues = {};

  String _hashDraftId(String draftId) => sha256Hex(utf8.encode(draftId));

  File _mainFile(String draftId) =>
      File('${directory.path}/${_hashDraftId(draftId)}.json');

  File _backupFile(String draftId) =>
      File('${directory.path}/${_hashDraftId(draftId)}.json.bak');

  Future<T> _enqueue<T>(String draftId, Future<T> Function() action) {
    final key = '${directory.path}|$draftId';
    final prev = _draftQueues[key] ?? Future<void>.value();
    final completer = Completer<T>();
    final next = prev.then((_) async {
      try {
        completer.complete(await action());
      } catch (e, st) {
        completer.completeError(e, st);
      }
    });
    _draftQueues[key] = next.catchError((Object _) {});
    return completer.future;
  }

  @override
  Future<String?> read({required String draftId}) => _enqueue(draftId, () async {
    final f = _mainFile(draftId);
    if (!await f.exists()) return null;
    return f.readAsString();
  });

  @override
  Future<String?> readBackup({required String draftId}) =>
      _enqueue(draftId, () async {
        final f = _backupFile(draftId);
        if (!await f.exists()) return null;
        return f.readAsString();
      });

  @override
  Future<void> write({required String draftId, required String jsonText}) =>
      _enqueue(draftId, () async {
        if (!await directory.exists()) {
          await directory.create(recursive: true);
        }
        final main = _mainFile(draftId);
        final bak = _backupFile(draftId);
        if (await main.exists()) {
          try {
            final prev = await main.readAsString();
            jsonDecode(prev);
            final bakTmp = File('${bak.path}.tmp.$pid.${++_tmpSeq}');
            await bakTmp.writeAsString(prev, flush: true);
            await bakTmp.rename(bak.path);
          } catch (_) {
            // Do not overwrite a valid backup with an unparseable primary.
          }
        }
        final tmp = File('${main.path}.tmp.$pid.${++_tmpSeq}');
        await tmp.writeAsString(jsonText, flush: true);
        await tmp.rename(main.path);
      });

  @override
  Future<void> archiveCorrupt({required String draftId}) =>
      _enqueue(draftId, () async {
        if (!await directory.exists()) return;
        final main = _mainFile(draftId);
        final bak = _backupFile(draftId);
        var n = 1;
        while (await File('${main.path}.corrupt-$n').exists()) {
          n++;
        }
        if (await main.exists()) {
          await main.rename('${main.path}.corrupt-$n');
        }
        if (await bak.exists()) {
          await bak.rename('${bak.path}.corrupt-$n');
        }
      });

  String _toLocalPath(String path) {
    if (path.startsWith('file://')) {
      try {
        return Uri.parse(path).toFilePath();
      } catch (_) {
        return path;
      }
    }
    return path;
  }

  @override
  Future<String?> hashFile(String path) async {
    final local = _toLocalPath(path);
    if (local.isEmpty) return null;
    try {
      final type = await FileSystemEntity.type(local, followLinks: true);
      if (type != FileSystemEntityType.file) return null;
      final file = File(local);
      final stat = await file.stat();
      if (stat.size <= 0) return null;
      final builder = BytesBuilder(copy: false);
      await for (final chunk in file.openRead()) {
        builder.add(chunk);
      }
      final bytes = builder.takeBytes();
      if (bytes.isEmpty) return null;
      return sha256Hex(bytes);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<LocalAiFileCheck> checkArtifact(String path, String? sha256HexExpected) async {
    final actual = await hashFile(path);
    if (actual == null) return LocalAiFileCheck.missing;
    if (sha256HexExpected != null &&
        sha256HexExpected.isNotEmpty &&
        actual.toLowerCase() != sha256HexExpected.toLowerCase()) {
      return LocalAiFileCheck.mismatch;
    }
    return LocalAiFileCheck.valid;
  }
}
