import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:studio_editor_ui/workbench_session.dart';
import 'package:web/web.dart' as web;

/// IndexedDB-backed Web media/caption/font byte store and per-draft autosave
/// recovery store (last 20 records). Uses asynchronous browser IndexedDB
/// transactions on the main thread; does NOT claim native sandbox durability.
final class IndexedDbWebMediaByteStore
    implements WebMediaByteStoragePort, AutosaveRecoveryStorePort {
  IndexedDbWebMediaByteStore._(this._db);

  static const String defaultDbName = 'studio-web-media-v1';
  static const String _assetsStore = 'assets';
  static const String _recoveryStore = 'autosave_records';

  final web.IDBDatabase _db;

  static Future<IndexedDbWebMediaByteStore> open({
    String dbName = defaultDbName,
  }) {
    final c = Completer<IndexedDbWebMediaByteStore>();
    final req = web.window.indexedDB.open(dbName, 1);
    req.onupgradeneeded = ((web.Event _) {
      final db = req.result as web.IDBDatabase;
      if (!db.objectStoreNames.contains(_assetsStore)) {
        db.createObjectStore(_assetsStore);
      }
      if (!db.objectStoreNames.contains(_recoveryStore)) {
        db.createObjectStore(_recoveryStore);
      }
    }).toJS;
    req.onsuccess = ((web.Event _) {
      final db = req.result as web.IDBDatabase;
      if (c.isCompleted) {
        db.close();
        return;
      }
      c.complete(IndexedDbWebMediaByteStore._(db));
    }).toJS;
    req.onerror = ((web.Event _) {
      if (!c.isCompleted) {
        c.completeError(StateError('WEB_IDB_OPEN_FAILED'));
      }
    }).toJS;
    req.onblocked = ((web.Event _) {
      if (!c.isCompleted) {
        c.completeError(StateError('WEB_IDB_BLOCKED'));
      }
    }).toJS;
    return c.future;
  }

  static bool _isQuotaError(Object? err) {
    final text = '$err';
    return text.contains('QuotaExceededError') || text.contains('quota');
  }

  String _assetKey(String draftId, String relativePath) =>
      '$draftId::$relativePath';

  @override
  Future<void> putAssetBytes({
    required String draftId,
    required String relativePath,
    required String contentHash,
    required Uint8List bytes,
  }) {
    final c = Completer<void>();
    final tx = _db.transaction(_assetsStore.toJS, 'readwrite');
    final store = tx.objectStore(_assetsStore);
    final payload = jsonEncode({
      'hash': contentHash,
      'b64': base64Encode(bytes),
    });
    final req = store.put(payload.toJS, _assetKey(draftId, relativePath).toJS);
    tx.oncomplete = ((web.Event _) {
      if (!c.isCompleted) c.complete();
    }).toJS;
    tx.onabort = ((web.Event _) {
      if (!c.isCompleted) {
        final err = tx.error;
        c.completeError(
          _isQuotaError(err)
              ? const WebMediaStorageQuotaException()
              : StateError('WEB_IDB_ABORT:$err'),
        );
      }
    }).toJS;
    req.onerror = ((web.Event _) {
      if (!c.isCompleted) {
        final err = req.error;
        c.completeError(
          _isQuotaError(err)
              ? const WebMediaStorageQuotaException()
              : StateError('WEB_IDB_PUT_ERROR:$err'),
        );
      }
    }).toJS;
    return c.future;
  }

  @override
  Future<Uint8List?> getAssetBytes({
    required String draftId,
    required String relativePath,
    String? contentHash,
  }) {
    final c = Completer<Uint8List?>();
    final tx = _db.transaction(_assetsStore.toJS, 'readonly');
    final store = tx.objectStore(_assetsStore);
    final req = store.get(_assetKey(draftId, relativePath).toJS);
    req.onsuccess = ((web.Event _) {
      if (c.isCompleted) return;
      final raw = req.result;
      if (raw == null) {
        c.complete(null);
        return;
      }
      try {
        final map = jsonDecode((raw as JSString).toDart) as Map<String, dynamic>;
        final b64 = map['b64'] as String?;
        if (b64 == null || b64.isEmpty) {
          c.complete(null);
          return;
        }
        c.complete(base64Decode(b64));
      } catch (_) {
        c.complete(null);
      }
    }).toJS;
    req.onerror = ((web.Event _) {
      if (!c.isCompleted) {
        c.completeError(StateError('WEB_IDB_GET_ERROR:${req.error}'));
      }
    }).toJS;
    return c.future;
  }

  @override
  Future<void> deleteDraftAssets(String draftId) async {
    // Best-effort clear of recovery record for this draft.
    final c = Completer<void>();
    final tx = _db.transaction(_recoveryStore.toJS, 'readwrite');
    tx.objectStore(_recoveryStore).delete(draftId.toJS);
    tx.oncomplete = ((web.Event _) {
      if (!c.isCompleted) c.complete();
    }).toJS;
    tx.onerror = ((web.Event _) {
      if (!c.isCompleted) c.complete();
    }).toJS;
    await c.future;
  }

  @override
  String createRuntimeBlobUrl(Uint8List bytes, {String? mimeType}) {
    final blob = web.Blob(
      [bytes.toJS].toJS,
      mimeType != null ? web.BlobPropertyBag(type: mimeType) : web.BlobPropertyBag(),
    );
    return web.URL.createObjectURL(blob);
  }

  @override
  Future<void> saveRecords({
    required String draftId,
    String? projectRoot,
    required List<WorkbenchAutosaveRecord> records,
  }) {
    final trimmed = records.length > 20
        ? records.sublist(records.length - 20)
        : records;
    final encoded = jsonEncode([for (final r in trimmed) r.toJson()]);
    final c = Completer<void>();
    final tx = _db.transaction(_recoveryStore.toJS, 'readwrite');
    final store = tx.objectStore(_recoveryStore);
    final req = store.put(encoded.toJS, draftId.toJS);
    tx.oncomplete = ((web.Event _) {
      if (!c.isCompleted) c.complete();
    }).toJS;
    tx.onabort = ((web.Event _) {
      if (!c.isCompleted) {
        final err = tx.error;
        c.completeError(
          _isQuotaError(err)
              ? const WebMediaStorageQuotaException()
              : StateError('WEB_RECOVERY_ABORT:$err'),
        );
      }
    }).toJS;
    req.onerror = ((web.Event _) {
      if (!c.isCompleted) {
        final err = req.error;
        c.completeError(
          _isQuotaError(err)
              ? const WebMediaStorageQuotaException()
              : StateError('WEB_RECOVERY_PUT_ERROR:$err'),
        );
      }
    }).toJS;
    return c.future;
  }

  @override
  Future<AutosaveRecoveryLoadResult> loadRecords({
    required String draftId,
    String? projectRoot,
  }) {
    final c = Completer<AutosaveRecoveryLoadResult>();
    try {
      final tx = _db.transaction(_recoveryStore.toJS, 'readonly');
      final req = tx.objectStore(_recoveryStore).get(draftId.toJS);
      req.onsuccess = ((web.Event _) {
        if (c.isCompleted) return;
        final raw = req.result;
        if (raw == null) {
          c.complete(const AutosaveRecoveryLoadResult(records: []));
          return;
        }
        try {
          final list = jsonDecode((raw as JSString).toDart);
          if (list is! List) {
            c.complete(
              const AutosaveRecoveryLoadResult(
                records: [],
                unavailable: true,
                unavailableReason: '恢复记录格式损坏',
              ),
            );
            return;
          }
          final records = <WorkbenchAutosaveRecord>[
            for (final item in list)
              if (item is Map)
                WorkbenchAutosaveRecord.fromJson(Map<String, dynamic>.from(item)),
          ];
          c.complete(AutosaveRecoveryLoadResult(records: records));
        } catch (_) {
          c.complete(
            const AutosaveRecoveryLoadResult(
              records: [],
              unavailable: true,
              unavailableReason: '恢复记录不可读',
            ),
          );
        }
      }).toJS;
      req.onerror = ((web.Event _) {
        if (!c.isCompleted) {
          c.complete(
            const AutosaveRecoveryLoadResult(
              records: [],
              unavailable: true,
              unavailableReason: '浏览器 IndexedDB 不可用或站点数据已清理',
            ),
          );
        }
      }).toJS;
    } catch (_) {
      if (!c.isCompleted) {
        c.complete(
          const AutosaveRecoveryLoadResult(
            records: [],
            unavailable: true,
            unavailableReason: '浏览器 IndexedDB 不可用',
          ),
        );
      }
    }
    return c.future;
  }
}

/// Fallback Web recovery port when IndexedDB failed to open.
final class UnavailableWebRecoveryStore implements AutosaveRecoveryStorePort {
  const UnavailableWebRecoveryStore([
    this.reason = '浏览器 IndexedDB 不可用或站点数据已清理',
  ]);

  final String reason;

  @override
  Future<void> saveRecords({
    required String draftId,
    String? projectRoot,
    required List<WorkbenchAutosaveRecord> records,
  }) async {
    throw StateError(reason);
  }

  @override
  Future<AutosaveRecoveryLoadResult> loadRecords({
    required String draftId,
    String? projectRoot,
  }) async => AutosaveRecoveryLoadResult(
    records: const [],
    unavailable: true,
    unavailableReason: reason,
  );
}
