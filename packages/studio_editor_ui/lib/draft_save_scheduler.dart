/// Debounced, coalesced, uncommitted-session-safe draft autosave scheduler.
/// Pure Dart / Web-safe (zero dart:io).
library;

import 'dart:async';
import 'dart:convert';

enum DraftSaveStatus { idle, dirty, saving, saved, error }

final class DraftSaveSnapshot {
  const DraftSaveSnapshot({
    required this.fingerprint,
    required this.payload,
  });

  final String fingerprint;
  final Object payload;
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

  int writeCount = 0;
  int coalescedCount = 0;
  int skippedUnchangedCount = 0;
  int skippedUncommittedCount = 0;
  int lastUiSnapshotUs = 0;
  int lastEncodeMs = 0;
  int lastWriteMs = 0;

  bool get isDirty => _dirty;
  bool get isSaving => _inFlight;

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
    onStatusChanged?.call(DraftSaveStatus.dirty, null);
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
      return _activeFuture;
    }

    if (!_dirty) return;
    _dirty = false;

    final swSnap = Stopwatch()..start();
    final snap = snapshotDocument();
    swSnap.stop();
    lastUiSnapshotUs = swSnap.elapsedMicroseconds;

    if (snap == null) {
      skippedUncommittedCount++;
      return;
    }

    if (_lastSavedFingerprint != null &&
        snap.fingerprint == _lastSavedFingerprint) {
      skippedUnchangedCount++;
      onStatusChanged?.call(DraftSaveStatus.saved, null);
      return;
    }

    final startEpoch = _baselineEpoch;
    _inFlight = true;
    onStatusChanged?.call(DraftSaveStatus.saving, null);

    final completer = Completer<void>();
    _activeFuture = completer.future;
    try {
      final swEncode = Stopwatch()..start();
      final encoded = await encodePayload(snap.payload);
      swEncode.stop();
      lastEncodeMs = swEncode.elapsedMilliseconds;

      final swWrite = Stopwatch()..start();
      await writeEncoded(encoded);
      swWrite.stop();
      lastWriteMs = swWrite.elapsedMilliseconds;

      if (_baselineEpoch == startEpoch) {
        _lastSavedFingerprint = snap.fingerprint;
      }
      writeCount++;
      onStatusChanged?.call(DraftSaveStatus.saved, null);
    } catch (e) {
      _dirty = true;
      onStatusChanged?.call(DraftSaveStatus.error, e);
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
