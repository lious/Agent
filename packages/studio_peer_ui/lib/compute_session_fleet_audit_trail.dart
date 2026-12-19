import 'dart:async';
import 'dart:collection';
import 'dart:convert';

import 'package:crypto/crypto.dart';

import 'compute_session_fleet_control_loop.dart';
import 'compute_session_fleet_live_transport_bridge.dart';

/// Immutable cycle-to-cycle transition delta computed for each recorded
/// [ComputeSessionFleetControlLoopSnapshot].
final class ComputeSessionFleetCycleDelta {
  ComputeSessionFleetCycleDelta({
    required this.isBaseline,
    required this.previousCycleSequence,
    required this.currentCycleSequence,
    required this.cycleSequenceMonotonic,
    required List<String> newlyQuarantinedPeerIds,
    required List<String> clearedQuarantinedPeerIds,
    required this.remediationActionCountDelta,
    required this.receiverClosedTransition,
    required this.loopDigestChanged,
  })  : newlyQuarantinedPeerIds = List<String>.unmodifiable(
          List<String>.of(newlyQuarantinedPeerIds)..sort(),
        ),
        clearedQuarantinedPeerIds = List<String>.unmodifiable(
          List<String>.of(clearedQuarantinedPeerIds)..sort(),
        );

  final bool isBaseline;
  final int? previousCycleSequence;
  final int currentCycleSequence;
  final bool cycleSequenceMonotonic;
  final List<String> newlyQuarantinedPeerIds;
  final List<String> clearedQuarantinedPeerIds;
  final int remediationActionCountDelta;
  final bool receiverClosedTransition;
  final bool loopDigestChanged;

  Map<String, Object?> toJson() => <String, Object?>{
        'isBaseline': isBaseline,
        'previousCycleSequence': previousCycleSequence,
        'currentCycleSequence': currentCycleSequence,
        'cycleSequenceMonotonic': cycleSequenceMonotonic,
        'newlyQuarantinedPeerIds': newlyQuarantinedPeerIds,
        'clearedQuarantinedPeerIds': clearedQuarantinedPeerIds,
        'remediationActionCountDelta': remediationActionCountDelta,
        'receiverClosedTransition': receiverClosedTransition,
        'loopDigestChanged': loopDigestChanged,
      };
}

/// Immutable history record pairing a [ComputeSessionFleetControlLoopSnapshot]
/// with its monotonic [sequenceIndex] and [ComputeSessionFleetCycleDelta].
final class ComputeSessionFleetAuditEntry {
  const ComputeSessionFleetAuditEntry({
    required this.sequenceIndex,
    required this.snapshot,
    required this.delta,
  });

  final int sequenceIndex;
  final ComputeSessionFleetControlLoopSnapshot snapshot;
  final ComputeSessionFleetCycleDelta delta;

  Map<String, Object?> toJson() => <String, Object?>{
        'sequenceIndex': sequenceIndex,
        'sessionId': snapshot.sessionId,
        'cycleSequence': snapshot.cycleSequence,
        'receiverGeneration': snapshot.receiverGeneration,
        'evaluatedAtMs': snapshot.evaluatedAtMs,
        'receiverClosed': snapshot.receiverClosed,
        'quarantinedPeerIds': snapshot.quarantinedPeerIds,
        'remediationActionCount': snapshot.remediationPlan.actions.length,
        'loopDigest': snapshot.loopDigest,
        'delta': delta.toJson(),
      };
}

/// Pure-Dart, Web-safe, bounded FIFO audit trail for
/// [ComputeSessionFleetControlLoopSnapshot] transitions.
///
/// Read-only observer: passively records snapshots via [recordSnapshot] or
/// [attachBridge], never mutates the bridge or control loop, and enforces the
/// three permanent honesty locks (`directRtcAvailable`, `sixPlatformVerified`,
/// `previewExportConsistent` are always `false`).
final class ComputeSessionFleetAuditTrail {
  static const int schemaVersion = 1;
  static const int defaultMaxEntries = 64;
  static const int maxAllowedEntries = 1024;

  ComputeSessionFleetAuditTrail({
    required String sessionId,
    this.maxEntries = defaultMaxEntries,
  }) : sessionId = sessionId.trim() {
    if (this.sessionId.isEmpty) {
      throw ArgumentError.value(sessionId, 'sessionId', 'must not be empty');
    }
    if (maxEntries < 1 || maxEntries > maxAllowedEntries) {
      throw ArgumentError.value(
        maxEntries,
        'maxEntries',
        'must be between 1 and $maxAllowedEntries',
      );
    }
  }

  final String sessionId;
  final int maxEntries;

  final ListQueue<ComputeSessionFleetAuditEntry> _entries =
      ListQueue<ComputeSessionFleetAuditEntry>();
  final StreamController<ComputeSessionFleetAuditEntry> _entryController =
      StreamController<ComputeSessionFleetAuditEntry>.broadcast();

  StreamSubscription<ComputeSessionFleetControlLoopSnapshot>? _bridgeSub;
  ComputeSessionFleetControlLoopSnapshot? _lastRecordedSnapshot;

  bool _isClosed = false;
  int _totalRecordedCount = 0;
  int _evictedCount = 0;
  int _rejectedSessionMismatchCount = 0;
  int _nonMonotonicCycleCount = 0;

  bool get isClosed => _isClosed;
  bool get isBridgeAttached => _bridgeSub != null;
  int get totalRecordedCount => _totalRecordedCount;
  int get evictedCount => _evictedCount;
  int get rejectedSessionMismatchCount => _rejectedSessionMismatchCount;
  int get nonMonotonicCycleCount => _nonMonotonicCycleCount;

  List<ComputeSessionFleetAuditEntry> get entries =>
      List<ComputeSessionFleetAuditEntry>.unmodifiable(_entries);

  ComputeSessionFleetAuditEntry? get latestEntry =>
      _entries.isEmpty ? null : _entries.last;

  Stream<ComputeSessionFleetAuditEntry> get onEntryRecorded =>
      _entryController.stream;

  /// Permanent honesty locks (direct RTC unavailable, Linux-only validation,
  /// preview/export overall inconsistent).
  bool get directRtcAvailable => false;
  bool get sixPlatformVerified => false;
  bool get previewExportConsistent => false;

  /// Canonical 64-char lowercase SHA-256 digest of the retained audit window
  /// and accepted recording counters (matching Batch 36 `loopDigest` algorithm;
  /// excludes `rejectedSessionMismatchCount` so rejected foreign frames never
  /// pollute the session's trail digest).
  String get trailDigest {
    final payload = <String, Object?>{
      'schemaVersion': schemaVersion,
      'sessionId': sessionId,
      'maxEntries': maxEntries,
      'totalRecordedCount': _totalRecordedCount,
      'evictedCount': _evictedCount,
      'nonMonotonicCycleCount': _nonMonotonicCycleCount,
      'directRtcAvailable': directRtcAvailable,
      'sixPlatformVerified': sixPlatformVerified,
      'previewExportConsistent': previewExportConsistent,
      'entries': _entries.map((e) => e.toJson()).toList(growable: false),
    };
    return sha256.convert(utf8.encode(_canonicalJson(payload))).toString();
  }

  /// Records [snapshot] if the trail is open and [snapshot.sessionId] matches
  /// [sessionId]. Returns `null` fail-closed otherwise.
  ComputeSessionFleetAuditEntry? recordSnapshot(
    ComputeSessionFleetControlLoopSnapshot snapshot,
  ) {
    if (_isClosed) {
      return null;
    }
    if (snapshot.sessionId != sessionId) {
      _rejectedSessionMismatchCount += 1;
      return null;
    }

    final prev = _lastRecordedSnapshot;
    final ComputeSessionFleetCycleDelta delta;
    if (prev == null) {
      delta = ComputeSessionFleetCycleDelta(
        isBaseline: true,
        previousCycleSequence: null,
        currentCycleSequence: snapshot.cycleSequence,
        cycleSequenceMonotonic: true,
        newlyQuarantinedPeerIds: const <String>[],
        clearedQuarantinedPeerIds: const <String>[],
        remediationActionCountDelta: 0,
        receiverClosedTransition: false,
        loopDigestChanged: true,
      );
    } else {
      final prevQuarantined = prev.quarantinedPeerIds.toSet();
      final currQuarantined = snapshot.quarantinedPeerIds.toSet();
      final monotonic = snapshot.cycleSequence > prev.cycleSequence;
      if (!monotonic) {
        _nonMonotonicCycleCount += 1;
      }
      delta = ComputeSessionFleetCycleDelta(
        isBaseline: false,
        previousCycleSequence: prev.cycleSequence,
        currentCycleSequence: snapshot.cycleSequence,
        cycleSequenceMonotonic: monotonic,
        newlyQuarantinedPeerIds:
            currQuarantined.difference(prevQuarantined).toList(growable: false),
        clearedQuarantinedPeerIds:
            prevQuarantined.difference(currQuarantined).toList(growable: false),
        remediationActionCountDelta: snapshot.remediationPlan.actions.length -
            prev.remediationPlan.actions.length,
        receiverClosedTransition: !prev.receiverClosed && snapshot.receiverClosed,
        loopDigestChanged: snapshot.loopDigest != prev.loopDigest,
      );
    }

    _totalRecordedCount += 1;
    final entry = ComputeSessionFleetAuditEntry(
      sequenceIndex: _totalRecordedCount,
      snapshot: snapshot,
      delta: delta,
    );
    _lastRecordedSnapshot = snapshot;
    _entries.addLast(entry);
    while (_entries.length > maxEntries) {
      _entries.removeFirst();
      _evictedCount += 1;
    }
    if (!_entryController.isClosed) {
      _entryController.add(entry);
    }
    return entry;
  }

  /// Passively subscribes to [bridge.snapshots] without mutating [bridge].
  ///
  /// When [seedLastSnapshot] is `true` and [bridge.lastSnapshot] is non-null,
  /// seeds it immediately unless the exact `(cycleSequence, loopDigest)` was
  /// already recorded as the latest snapshot.
  void attachBridge(
    ComputeSessionFleetLiveTransportBridge bridge, {
    bool seedLastSnapshot = true,
  }) {
    if (_isClosed) {
      throw StateError('ComputeSessionFleetAuditTrail is closed');
    }
    if (bridge.sessionId != sessionId) {
      throw ArgumentError.value(
        bridge.sessionId,
        'bridge.sessionId',
        'must match trail sessionId ($sessionId)',
      );
    }

    final existingSub = _bridgeSub;
    _bridgeSub = null;
    if (existingSub != null) {
      unawaited(existingSub.cancel());
    }

    if (seedLastSnapshot) {
      final last = bridge.lastSnapshot;
      if (last != null) {
        final prev = _lastRecordedSnapshot;
        final isDuplicate = prev != null &&
            prev.cycleSequence == last.cycleSequence &&
            prev.loopDigest == last.loopDigest;
        if (!isDuplicate) {
          recordSnapshot(last);
        }
      }
    }

    _bridgeSub = bridge.snapshots.listen(recordSnapshot);
  }

  /// Cancels any active bridge subscription (idempotent).
  Future<void> detachBridge() async {
    final sub = _bridgeSub;
    _bridgeSub = null;
    if (sub != null) {
      await sub.cancel();
    }
  }

  /// Closes the trail idempotently: detaches any bridge subscription and closes
  /// [onEntryRecorded]. Read-only getters and [toAuditJson] remain usable.
  Future<void> close() async {
    if (_isClosed) {
      return;
    }
    _isClosed = true;
    await detachBridge();
    if (!_entryController.isClosed) {
      await _entryController.close();
    }
  }

  /// Exports a deterministic audit JSON bundle.
  Map<String, Object?> toAuditJson() => <String, Object?>{
        'schemaVersion': schemaVersion,
        'sessionId': sessionId,
        'maxEntries': maxEntries,
        'totalRecordedCount': _totalRecordedCount,
        'evictedCount': _evictedCount,
        'rejectedSessionMismatchCount': _rejectedSessionMismatchCount,
        'nonMonotonicCycleCount': _nonMonotonicCycleCount,
        'isClosed': _isClosed,
        'trailDigest': trailDigest,
        'directRtcAvailable': directRtcAvailable,
        'sixPlatformVerified': sixPlatformVerified,
        'previewExportConsistent': previewExportConsistent,
        'entries': _entries.map((e) => e.toJson()).toList(growable: false),
      };

  static String _canonicalJson(Object? value) {
    if (value == null || value is bool || value is num || value is String) {
      return jsonEncode(value);
    }
    if (value is List) {
      return '[${value.map(_canonicalJson).join(',')}]';
    }
    if (value is Map) {
      final keys = value.keys.map((k) => k.toString()).toList()..sort();
      final parts = <String>[];
      for (final key in keys) {
        parts.add('${jsonEncode(key)}:${_canonicalJson(value[key])}');
      }
      return '{${parts.join(',')}}';
    }
    return jsonEncode(value.toString());
  }
}
