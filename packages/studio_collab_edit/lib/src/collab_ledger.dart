import 'dart:convert';

import 'package:studio_contracts/studio_contracts.dart';

import 'conflict_resolution.dart';
import 'edit_proposal.dart';
import 'sync_event_log.dart';
import 'writer_lease.dart';

/// Durable collab sidecar state. Does not touch studio_store user_version.
final class CollabLedgerSnapshot {
  CollabLedgerSnapshot({
    required this.namespace,
    required this.projectId,
    required this.proposals,
    required this.audit,
    required this.syncLog,
    this.playEnvelopes = const {},
    this.lease,
    this.persisted = false,
  });

  final String namespace;
  final String projectId;
  final Map<String, Map<String, Object?>> proposals;
  final Map<String, Map<String, Object?>> playEnvelopes;
  final List<Map<String, Object?>> audit;
  final SyncEventLog syncLog;
  final WriterLease? lease;
  final bool persisted;

  Map<String, Object?> toJson() => {
        'schemaVersion': 1,
        'namespace': namespace,
        'projectId': projectId,
        'proposals': proposals,
        'playEnvelopes': playEnvelopes,
        'audit': audit,
        'syncLog': syncLog.toJson(),
        if (lease != null)
          'lease': {
            'leaseId': lease!.leaseId,
            'deviceId': lease!.deviceId,
            'generation': lease!.generation,
          },
        'persisted': persisted,
      };

  static CollabLedgerSnapshot fromJson(Map<String, Object?> json) {
    final log = SyncEventLog();
    if (json['syncLog'] is Map) {
      log.restore(Map<String, Object?>.from(json['syncLog'] as Map));
    }
    final proposals = <String, Map<String, Object?>>{};
    final rawProposals = json['proposals'];
    if (rawProposals is Map) {
      for (final entry in rawProposals.entries) {
        proposals[entry.key as String] =
            Map<String, Object?>.from(entry.value as Map);
      }
    }
    final playEnvelopes = <String, Map<String, Object?>>{};
    final rawPlay = json['playEnvelopes'];
    if (rawPlay is Map) {
      for (final entry in rawPlay.entries) {
        playEnvelopes[entry.key as String] =
            Map<String, Object?>.from(entry.value as Map);
      }
    }
    return CollabLedgerSnapshot(
      namespace: json['namespace'] as String? ?? '',
      projectId: json['projectId'] as String? ?? '',
      proposals: proposals,
      playEnvelopes: playEnvelopes,
      audit: [
        for (final item in (json['audit'] as List? ?? const []))
          Map<String, Object?>.from(item as Map),
      ],
      syncLog: log,
      persisted: json['persisted'] as bool? ?? true,
    );
  }
}

/// In-memory ledger with throttled flush hooks for a sidecar writer.
/// Soft upper bound for retained sync-log events before snapshot truncation.
const int syncLogSoftLimitDefault = 10000;

final class CollabLedger {
  CollabLedger({
    required this.namespace,
    required this.projectId,
    Future<void> Function(CollabLedgerSnapshot snapshot)? onFlush,
    this.flushInterval = const Duration(milliseconds: 100),
    this.flushBatchSize = 8,
    this.syncLogSoftLimit = syncLogSoftLimitDefault,
  }) : _onFlush = onFlush;

  final String namespace;
  final String projectId;
  final Future<void> Function(CollabLedgerSnapshot snapshot)? _onFlush;
  final Duration flushInterval;
  final int flushBatchSize;
  final int syncLogSoftLimit;

  final SyncEventLog syncLog = SyncEventLog();
  final Map<String, Map<String, Object?>> _proposals = {};
  final Map<String, Map<String, Object?>> _playEnvelopes = {};
  final List<Map<String, Object?>> _audit = [];
  WriterLease? lease;
  DateTime? _lastFlush;
  int _pendingWrites = 0;
  bool _dirty = false;

  bool get isPersistedBacking => _onFlush != null;
  bool get hasPendingFlush => _dirty;

  void upsertProposal({
    required EditProposal proposal,
    required ProposalLifecycle lifecycle,
    Map<String, Object?>? classification,
  }) {
    final body = proposal.toJson();
    final encoded = utf8.encode(jsonEncode(body));
    if (encoded.length > proposalBodyMaxBytes) {
      throw const StudioException('PROPOSAL_BODY_TOO_LARGE');
    }
    _proposals[proposal.proposalId] = {
      'proposal': body,
      'lifecycle': lifecycle.name,
      if (classification != null) 'classification': classification,
    };
    _dirty = true;
    _pendingWrites++;
  }

  Map<String, Object?>? proposalBodyById(String proposalId) {
    final row = _proposals[proposalId];
    if (row == null) return null;
    return Map<String, Object?>.from(row['proposal'] as Map);
  }

  void appendAudit(AuditEvent event) {
    // Progress-class heartbeats may be omitted by caller; durable kinds stay.
    _audit.add(event.toJson());
    _dirty = true;
    _pendingWrites++;
  }

  SyncEvent noteProposalAvailable(String proposalId) {
    final event = syncLog.append(
      kind: SyncEventKind.proposalAvailable,
      refs: {'proposalId': proposalId},
    );
    _dirty = true;
    _pendingWrites++;
    return event;
  }

  SyncEvent noteProposalResolved(String proposalId, String strategy) {
    final event = syncLog.append(
      kind: SyncEventKind.proposalResolved,
      refs: {'proposalId': proposalId, 'strategy': strategy},
    );
    _dirty = true;
    _pendingWrites++;
    return event;
  }

  /// Persist a play envelope body for later [playEnvelopeById] / catch-up fetch.
  /// Sidecar only — does not raise studio_store user_version.
  void upsertPlayEnvelope({
    required String playEventId,
    required Map<String, Object?> envelope,
  }) {
    final encoded = utf8.encode(jsonEncode(envelope));
    if (encoded.length > proposalBodyMaxBytes) {
      throw const StudioException('PLAY_ENVELOPE_TOO_LARGE');
    }
    _playEnvelopes[playEventId] = Map<String, Object?>.from(envelope);
    _dirty = true;
    _pendingWrites++;
  }

  Map<String, Object?>? playEnvelopeById(String playEventId) {
    final row = _playEnvelopes[playEventId];
    if (row == null) return null;
    return Map<String, Object?>.from(row);
  }

  /// Append a refs-only play sync event. Body stays in [_playEnvelopes].
  SyncEvent notePlayEvent({
    required String playEventId,
    required String scope,
    Map<String, Object?> refs = const {},
    SyncEventKind kind = SyncEventKind.playEvent,
  }) {
    final event = syncLog.append(
      kind: kind,
      refs: {
        'playEventId': playEventId,
        'scope': scope,
        ...refs,
      },
      visibility: {'scope': scope},
    );
    _dirty = true;
    _pendingWrites++;
    if (syncLog.events.length >= syncLogSoftLimit) {
      final state = snapshot();
      syncLog.truncateWithSnapshot({
        'id': 'snap-${syncLog.events.last.seq}',
        'kind': 'collab-play-history',
        'visibilityGate': {'scope': scope},
        'proposals': {
          for (final e in state.proposals.entries)
            e.key: Map<String, Object?>.from(e.value),
        },
        'playEnvelopes': {
          for (final e in state.playEnvelopes.entries)
            e.key: Map<String, Object?>.from(e.value),
        },
      }, keepFromSeq: syncLog.events.last.seq);
    }
    return event;
  }

  CollabLedgerSnapshot snapshot({bool markPersisted = false}) =>
      CollabLedgerSnapshot(
        namespace: namespace,
        projectId: projectId,
        proposals: {
          for (final e in _proposals.entries)
            e.key: Map<String, Object?>.from(e.value),
        },
        playEnvelopes: {
          for (final e in _playEnvelopes.entries)
            e.key: Map<String, Object?>.from(e.value),
        },
        audit: [for (final a in _audit) Map<String, Object?>.from(a)],
        syncLog: syncLog,
        lease: lease,
        persisted: markPersisted && _onFlush != null,
      );

  Future<void> flushIfNeeded({bool force = false, DateTime? now}) async {
    if (!_dirty || _onFlush == null) return;
    final clock = now ?? DateTime.now().toUtc();
    final due = force ||
        _pendingWrites >= flushBatchSize ||
        _lastFlush == null ||
        clock.difference(_lastFlush!) >= flushInterval;
    if (!due) return;
    await _onFlush!(snapshot(markPersisted: true));
    _dirty = false;
    _pendingWrites = 0;
    _lastFlush = clock;
  }

  void restore(CollabLedgerSnapshot snap) {
    _proposals
      ..clear()
      ..addAll({
        for (final e in snap.proposals.entries)
          e.key: Map<String, Object?>.from(e.value),
      });
    _playEnvelopes
      ..clear()
      ..addAll({
        for (final e in snap.playEnvelopes.entries)
          e.key: Map<String, Object?>.from(e.value),
      });
    _audit
      ..clear()
      ..addAll(snap.audit);
    syncLog.restore(snap.syncLog.toJson());
    lease = snap.lease;
    _dirty = false;
    _pendingWrites = 0;
  }
}
