import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';

import 'package:web/web.dart' as web;
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_harness/studio_harness.dart';

/// Worker-local IndexedDB pending-result outbox. Independent of the owner
/// project store: a worker may not have coordinator authority. Transaction
/// completion is the ACK; this is not SQLite/fsync qualification.
final class BrowserPendingResultOutbox {
  BrowserPendingResultOutbox._(this._db);
  final web.IDBDatabase _db;
  static const _limit = 32;
  static Future<BrowserPendingResultOutbox> open(String name) {
    final c = Completer<BrowserPendingResultOutbox>(),
        request = web.window.indexedDB.open(name, 1);
    request.onupgradeneeded = ((web.Event e) {
      final db = request.result as web.IDBDatabase;
      if (!db.objectStoreNames.contains('pending')) {
        db.createObjectStore('pending');
      }
    }).toJS;
    request.onsuccess = ((web.Event e) {
      final database = request.result as web.IDBDatabase;
      if (c.isCompleted) {
        database.close();
        return;
      }
      c.complete(BrowserPendingResultOutbox._(database));
    }).toJS;
    request.onerror = ((web.Event e) {
      if (!c.isCompleted) {
        c.completeError(const StudioException('WEB_STORAGE_OPEN_FAILED'));
      }
    }).toJS;
    request.onblocked = ((web.Event e) {
      if (!c.isCompleted) {
        c.completeError(const StudioException('WEB_STORAGE_BLOCKED'));
      }
    }).toJS;
    return c.future;
  }

  web.IDBTransaction _transaction(String mode) => _db.transaction(
    'pending'.toJS,
    mode,
    web.IDBTransactionOptions(durability: 'strict'),
  );

  void _bind(
    Completer<void> done,
    web.IDBTransaction tx,
    Object? Function() failure,
  ) {
    tx.oncomplete = ((web.Event e) {
      if (!done.isCompleted) done.complete();
    }).toJS;
    void abort(web.Event e) {
      if (!done.isCompleted) {
        done.completeError(
          failure() ?? const StudioException('WEB_STORAGE_TRANSACTION_FAILED'),
        );
      }
    }

    tx.onabort = abort.toJS;
    tx.onerror = abort.toJS;
  }

  Future<void> put(Map<String, dynamic> record) {
    final key = pendingResultKey(record),
        done = Completer<void>(),
        tx = _transaction('readwrite'),
        store = tx.objectStore('pending');
    Object? failure;
    _bind(done, tx, () => failure);
    final count = store.count(), existing = store.get(key.toJS);
    var loaded = 0;
    void apply(web.Event e) {
      if (++loaded != 2) return;
      try {
        final n = (count.result as JSNumber).toDartInt;
        if (existing.result == null && n >= _limit) {
          throw const StudioException('PENDING_RESULT_QUOTA');
        }
        store.put(jsonEncode(record).toJS, key.toJS);
      } catch (err) {
        failure = err;
        tx.abort();
      }
    }

    count.onsuccess = apply.toJS;
    existing.onsuccess = apply.toJS;
    return done.future;
  }

  Future<List<Map<String, dynamic>>> pending() {
    final records = <Map<String, dynamic>>[],
        done = Completer<void>(),
        tx = _transaction('readonly'),
        store = tx.objectStore('pending');
    Object? failure;
    _bind(done, tx, () => failure);
    final cursor = store.openCursor();
    cursor.onsuccess = ((web.Event e) {
      try {
        final raw = cursor.result;
        if (raw == null) return;
        final row = raw as web.IDBCursorWithValue, value = row.value;
        if (value == null || value.isA<JSString>() != true) {
          throw const StudioException('PENDING_RESULT_INTEGRITY');
        }
        final record = jsonDecode((value as JSString).toDart) as Map<String, dynamic>;
        if (pendingResultKey(record) != (row.key as JSString).toDart) {
          throw const StudioException('PENDING_RESULT_INTEGRITY');
        }
        records.add(record);
        row.continue_();
      } catch (err) {
        failure = err;
        tx.abort();
      }
    }).toJS;
    return done.future.then((_) {
      records.sort(
        (a, b) =>
            (a['operationId'] as String).compareTo(b['operationId'] as String),
      );
      return records;
    });
  }

  Future<void> acknowledge(String key) {
    if (!RegExp(r'^[a-f0-9]{64}$').hasMatch(key)) {
      throw const StudioException('HARNESS_HASH');
    }
    final done = Completer<void>(),
        tx = _transaction('readwrite'),
        store = tx.objectStore('pending');
    Object? failure;
    _bind(done, tx, () => failure);
    store.delete(key.toJS);
    return done.future;
  }

  void close() => _db.close();
}

/// Deliver one pending finish. The record stays until send succeeds.
Future<Map<String, dynamic>> deliverBrowserPendingResult(
  BrowserPendingResultOutbox outbox,
  Map<String, dynamic> record,
  Future<Map<String, dynamic>> Function(Map<String, dynamic> request) send, {
  required bool metadataConsent,
}) async {
  if (!metadataConsent || web.document.visibilityState != 'visible') {
    throw const StudioException('PEER_EXPLICIT_CONSENT_REQUIRED');
  }
  final key = pendingResultKey(record);
  final response = await send(pendingResultFinishRequest(record));
  await outbox.acknowledge(key);
  return response;
}
