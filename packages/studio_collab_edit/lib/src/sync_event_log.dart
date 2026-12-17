import 'dart:convert';

import 'package:studio_contracts/studio_contracts.dart';

/// Push / catch-up frame size ceiling from the reviewed design.
const int syncFrameMaxBytes = 64 * 1024;

/// Proposal body ceiling when fetched by id (not for push frames).
const int proposalBodyMaxBytes = 256 * 1024;

/// Soft merge rate for durable sync writes.
const int syncPersistMaxEventsPerSecond = 50;

enum SyncEventKind {
  proposalAvailable,
  proposalResolved,
  leaseChanged,
  playEvent,
  playSnapshotHint,
  keepalive,
}

/// One durable sync event. Proposal bodies are never inlined here.
final class SyncEvent {
  SyncEvent({
    required this.seq,
    required this.kind,
    required this.refs,
    this.visibility = const {},
    DateTime? at,
  }) : at = at ?? DateTime.now().toUtc() {
    if (seq < 1) throw const StudioException('SYNC_SEQ_INVALID');
  }

  final int seq;
  final SyncEventKind kind;
  final Map<String, Object?> refs;
  final Map<String, Object?> visibility;
  final DateTime at;

  Map<String, Object?> toJson() => {
        'seq': seq,
        'kind': kind.name,
        'refs': refs,
        'visibility': visibility,
        'at': at.toIso8601String(),
      };

  static SyncEvent fromJson(Map<String, Object?> json) => SyncEvent(
        seq: json['seq'] as int,
        kind: SyncEventKind.values.byName(json['kind'] as String),
        refs: Map<String, Object?>.from(json['refs'] as Map? ?? const {}),
        visibility:
            Map<String, Object?>.from(json['visibility'] as Map? ?? const {}),
        at: DateTime.parse(json['at'] as String),
      );

  /// Wire frame for push or catch-up pages. Never embeds proposal body.
  Map<String, Object?> toWireFrame() {
    final frame = <String, Object?>{
      'type': 'sync.event',
      'seq': seq,
      'kind': kind.name,
      'refs': refs,
      'at': at.toIso8601String(),
    };
    final encoded = utf8.encode(jsonEncode(frame));
    if (encoded.length > syncFrameMaxBytes) {
      throw const StudioException('SYNC_FRAME_TOO_LARGE');
    }
    return frame;
  }
}

final class CatchUpPage {
  const CatchUpPage({
    required this.events,
    required this.nextSinceSeq,
    required this.complete,
    this.snapshotRef,
  });

  final List<Map<String, Object?>> events;
  final int? nextSinceSeq;
  final bool complete;
  final Map<String, Object?>? snapshotRef;

  Map<String, Object?> toJson() => {
        'type': 'sync.catchUp.page',
        'events': events,
        'complete': complete,
        if (nextSinceSeq != null) 'nextSinceSeq': nextSinceSeq,
        if (snapshotRef != null) 'snapshotRef': snapshotRef,
      };
}

/// Append-only sync log with paged catch-up that never exceeds [syncFrameMaxBytes].
final class SyncEventLog {
  SyncEventLog({this.retainedAfterSnapshot = true});

  final bool retainedAfterSnapshot;
  final List<SyncEvent> _events = [];
  Map<String, Object?>? _snapshot;
  int _nextSeq = 1;
  int _lowestSeq = 1;

  int get nextSeq => _nextSeq;
  int get lowestSeq => _lowestSeq;
  List<SyncEvent> get events => List.unmodifiable(_events);

  SyncEvent append({
    required SyncEventKind kind,
    required Map<String, Object?> refs,
    Map<String, Object?> visibility = const {},
    DateTime? at,
  }) {
    final event = SyncEvent(
      seq: _nextSeq++,
      kind: kind,
      refs: Map<String, Object?>.from(refs),
      visibility: Map<String, Object?>.from(visibility),
      at: at,
    );
    // Validate frame size before accepting.
    event.toWireFrame();
    _events.add(event);
    return event;
  }

  /// Truncate old events behind a snapshot. Progress-only loss is allowed.
  void truncateWithSnapshot(Map<String, Object?> snapshot, {int keepFromSeq = 0}) {
    _snapshot = Map<String, Object?>.from(snapshot);
    if (keepFromSeq <= 0) {
      _events.clear();
      _lowestSeq = _nextSeq;
      return;
    }
    _events.removeWhere((e) => e.seq < keepFromSeq);
    _lowestSeq = _events.isEmpty ? _nextSeq : _events.first.seq;
  }

  /// Return the currently retained truncated snapshot when [snapshotId] matches.
  Map<String, Object?>? snapshotById(String snapshotId) {
    final snap = _snapshot;
    if (snap == null) return null;
    final id = '${snap['id'] ?? 'snapshot'}';
    if (id != snapshotId) return null;
    return Map<String, Object?>.from(snap);
  }

  CatchUpPage catchUp({
    required int sinceSeq,
    required bool Function(SyncEvent event) visibleToRequester,
  }) {
    if (sinceSeq < 0) throw const StudioException('SYNC_SEQ_INVALID');
    if (sinceSeq + 1 < _lowestSeq) {
      return _snapshotPage(visibleToRequester);
    }
    final pending = [
      for (final event in _events)
        if (event.seq > sinceSeq && visibleToRequester(event)) event,
    ];
    final pageEvents = <Map<String, Object?>>[];
    for (var i = 0; i < pending.length; i++) {
      final frame = pending[i].toWireFrame();
      final trialEvents = [...pageEvents, frame];
      final trialComplete = i + 1 >= pending.length;
      final trial = CatchUpPage(
        events: trialEvents,
        nextSinceSeq: trialComplete ? null : pending[i].seq,
        complete: trialComplete,
      );
      final encoded = utf8.encode(jsonEncode(trial.toJson()));
      if (encoded.length > syncFrameMaxBytes) {
        if (pageEvents.isEmpty) {
          // Single refs-only event still too large: emit reference stub.
          final ref = {
            'type': 'sync.event.ref',
            'seq': pending[i].seq,
            'kind': pending[i].kind.name,
            'refs': pending[i].refs,
          };
          final more = i + 1 < pending.length;
          return CatchUpPage(
            events: [ref],
            nextSinceSeq: more ? pending[i].seq : null,
            complete: !more,
          );
        }
        // Emit what already fits; continue from last included seq.
        return CatchUpPage(
          events: pageEvents,
          nextSinceSeq: pageEvents.last['seq'] as int,
          complete: false,
        );
      }
      pageEvents.add(frame);
    }
    return CatchUpPage(
      events: pageEvents,
      nextSinceSeq: null,
      complete: true,
    );
  }

  CatchUpPage _snapshotPage(bool Function(SyncEvent event) visibleToRequester) {
    final snap = _snapshot;
    if (snap == null) {
      throw const StudioException('SYNC_HISTORY_TRUNCATED');
    }
    // Re-check visibility for snapshot content.
    if (snap['visibilityGate'] is Map &&
        !visibleToRequester(
          SyncEvent(
            seq: _lowestSeq,
            kind: SyncEventKind.playSnapshotHint,
            refs: const {'snapshot': true},
            visibility: Map<String, Object?>.from(snap['visibilityGate'] as Map),
          ),
        )) {
      throw const StudioException('SYNC_NOT_AUTHORIZED');
    }
    final inline = <String, Object?>{
      'type': 'sync.snapshot',
      'snapshot': snap,
      'retainedFromSeq': _lowestSeq,
    };
    final encoded = utf8.encode(jsonEncode({
      'type': 'sync.catchUp.page',
      'events': [inline],
      'complete': true,
    }));
    if (encoded.length <= syncFrameMaxBytes) {
      return CatchUpPage(events: [inline], nextSinceSeq: null, complete: true);
    }
    final ref = <String, Object?>{
      'type': 'sync.snapshot.ref',
      'snapshotId': snap['id'] ?? 'snapshot',
      'retainedFromSeq': _lowestSeq,
    };
    return CatchUpPage(
      events: const [],
      nextSinceSeq: null,
      complete: true,
      snapshotRef: ref,
    );
  }

  Map<String, Object?> toJson() => {
        'nextSeq': _nextSeq,
        'lowestSeq': _lowestSeq,
        'events': [for (final e in _events) e.toJson()],
        if (_snapshot != null) 'snapshot': _snapshot,
      };

  void restore(Map<String, Object?> json) {
    _events.clear();
    _nextSeq = json['nextSeq'] as int? ?? 1;
    _lowestSeq = json['lowestSeq'] as int? ?? 1;
    _snapshot = json['snapshot'] is Map
        ? Map<String, Object?>.from(json['snapshot'] as Map)
        : null;
    for (final raw in (json['events'] as List? ?? const [])) {
      _events.add(SyncEvent.fromJson(Map<String, Object?>.from(raw as Map)));
    }
  }
}
