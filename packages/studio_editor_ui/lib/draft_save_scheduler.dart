/// Debounced, coalesced, uncommitted-session-safe draft autosave scheduler.
/// Pure Dart / Web-safe (zero dart:io).
library;

import 'dart:async';
import 'dart:convert';

enum DraftSaveStatus { idle, dirty, saving, saved, memoryOnly, error }

/// Thrown by `writeEncoded` when persistent storage is absent or blocked.
/// The scheduler keeps edits in memory and never reports `saved`.
final class DraftStorageUnavailableException implements Exception {
  const DraftStorageUnavailableException([
    this.message = '存储不可用；当前仅保存在内存',
  ]);

  final String message;

  @override
  String toString() => 'DraftStorageUnavailableException($message)';
}

final class DraftSaveSnapshot {
  const DraftSaveSnapshot({
    required this.fingerprint,
    required this.payload,
    this.committedDraftId,
    this.committedDraftProjectJson,
    this.draftCount = 0,
  });

  final String fingerprint;
  final Object payload;
  final String? committedDraftId;
  final Map<String, dynamic>? committedDraftProjectJson;
  final int draftCount;
}

/// Computes a committed document fingerprint that strips view-only transient
/// fields (playheadUs, clip selected flags) so playhead scrubbing and selection
/// clicks never trigger draft write storms.
String computeCommittedProjectFingerprint(Map<String, dynamic> projectJson) {
  final filtered = Map<String, dynamic>.from(projectJson)..remove('playheadUs');
  final clips = filtered['clips'];
  if (clips is List) {
    filtered['clips'] = [
      for (final raw in clips)
        if (raw is Map<String, dynamic>)
          (Map<String, dynamic>.from(raw)..remove('selected'))
        else
          raw,
    ];
  }
  return jsonEncode(filtered);
}

/// Debounces rapid edits (idle + max-wait), coalesces concurrent writes into
/// a single latest-snapshot write, skips unchanged view-only notifications,
/// and never persists uncommitted edit-session previews.
final class DraftSaveScheduler {
  DraftSaveScheduler({
    required this.snapshotDocument,
    required this.encodePayload,
    required this.writeEncoded,
    this.onWriteSucceeded,
    this.onStatusChanged,
    this.idle = const Duration(seconds: 1),
    this.maximum = const Duration(seconds: 10),
  }) {
    if (idle <= Duration.zero || maximum < idle) {
      throw ArgumentError('Invalid draft save debounce policy');
    }
  }

  final DraftSaveSnapshot? Function() snapshotDocument;
  final Future<String> Function(Object payload) encodePayload;
  final Future<void> Function(String json) writeEncoded;
  final FutureOr<void> Function(DraftSaveSnapshot snapshot, String encoded)?
      onWriteSucceeded;
  final void Function(DraftSaveStatus status, Object? error)? onStatusChanged;
  final Duration idle;
  final Duration maximum;

  Timer? _idleTimer;
  Timer? _maxTimer;
  bool _dirty = false;
  bool _inFlight = false;
  bool _pendingAfterInFlight = false;
  bool _disposed = false;
  String? _lastSavedFingerprint;
  int _baselineEpoch = 0;
  Future<void> _activeFuture = Future<void>.value();
  DraftSaveStatus _lastStatus = DraftSaveStatus.idle;
  Object? _lastError;

  int writeCount = 0;
  int coalescedCount = 0;
  int skippedUnchangedCount = 0;
  int skippedUncommittedCount = 0;
  int lastUiSnapshotUs = 0;
  int lastEncodeMs = 0;
  int lastWriteMs = 0;
  int lastSerializedDraftCount = 0;
  int lastSerializedByteCount = 0;

  bool get isDirty => _dirty;
  bool get isSaving => _inFlight;
  DraftSaveStatus get lastStatus => _lastStatus;
  Object? get lastError => _lastError;
  bool get lastFlushFailed => _lastStatus == DraftSaveStatus.error;

  void _emitStatus(DraftSaveStatus status, Object? error) {
    _lastStatus = status;
    _lastError = error;
    onStatusChanged?.call(status, error);
  }

  void setBaselineFingerprint(String? fingerprint) {
    _baselineEpoch++;
    _lastSavedFingerprint = fingerprint;
  }

  void markChanged() {
    if (_disposed) return;
    if (_dirty || _idleTimer != null) {
      coalescedCount++;
    }
    _dirty = true;
    _emitStatus(DraftSaveStatus.dirty, null);
    _idleTimer?.cancel();
    _idleTimer = Timer(idle, () {
      unawaited(flush());
    });
    _maxTimer ??= Timer(maximum, () {
      unawaited(flush());
    });
  }

  Future<void> flush() async {
    if (_disposed) return;
    _idleTimer?.cancel();
    _maxTimer?.cancel();
    _idleTimer = null;
    _maxTimer = null;

    if (_inFlight) {
      if (_dirty) _pendingAfterInFlight = true;
      await _activeFuture;
      if (_dirty && !_disposed && !_inFlight) {
        return flush();
      }
      return;
    }

    if (!_dirty) return;

    final swSnap = Stopwatch()..start();
    DraftSaveSnapshot? snap;
    try {
      snap = snapshotDocument();
    } catch (e) {
      swSnap.stop();
      lastUiSnapshotUs = swSnap.elapsedMicroseconds;
      _dirty = true;
      _emitStatus(DraftSaveStatus.error, e);
      return;
    }
    swSnap.stop();
    lastUiSnapshotUs = swSnap.elapsedMicroseconds;

    if (snap == null) {
      // Keep `_dirty = true` so pending committed edits are not lost once
      // the uncommitted preview session ends.
      skippedUncommittedCount++;
      return;
    }

    _dirty = false;

    if (_lastSavedFingerprint != null &&
        snap.fingerprint == _lastSavedFingerprint) {
      skippedUnchangedCount++;
      _emitStatus(DraftSaveStatus.saved, null);
      return;
    }

    final startEpoch = _baselineEpoch;
    _inFlight = true;
    _emitStatus(DraftSaveStatus.saving, null);

    final completer = Completer<void>();
    _activeFuture = completer.future;
    try {
      final swEncode = Stopwatch()..start();
      final encoded = await encodePayload(snap.payload);
      swEncode.stop();
      lastEncodeMs = swEncode.elapsedMilliseconds;
      lastSerializedDraftCount = snap.draftCount;
      lastSerializedByteCount = utf8.encode(encoded).length;

      final swWrite = Stopwatch()..start();
      await writeEncoded(encoded);
      swWrite.stop();
      lastWriteMs = swWrite.elapsedMilliseconds;

      if (_baselineEpoch == startEpoch) {
        _lastSavedFingerprint = snap.fingerprint;
      }
      writeCount++;
      await onWriteSucceeded?.call(snap, encoded);
      _emitStatus(DraftSaveStatus.saved, null);
    } on DraftStorageUnavailableException catch (e) {
      _dirty = true;
      _emitStatus(DraftSaveStatus.memoryOnly, e);
    } catch (e) {
      _dirty = true;
      _emitStatus(DraftSaveStatus.error, e);
    } finally {
      _inFlight = false;
      completer.complete();
      if (_pendingAfterInFlight && !_disposed) {
        _pendingAfterInFlight = false;
        _dirty = true;
        unawaited(flush());
      }
    }
  }

  void dispose() {
    _idleTimer?.cancel();
    _maxTimer?.cancel();
    _idleTimer = null;
    _maxTimer = null;
    _disposed = true;
  }
}
