import 'dart:convert';

import 'package:studio_collab_edit/studio_collab_edit.dart';
import 'package:studio_contracts/studio_contracts.dart';

import 'peer_invite.dart';
import 'peer_sync_channel.dart';

/// Whether a play envelope kind is a request-scoped snapshot reply.
///
/// Snapshot replies stay on the POST response for the requester. Broadcasting
/// them would leak a filtered view (or a hint about who asked) to others.
bool playEnvelopeIsSnapshotReply(Map envelope) {
  return envelope['kind'] == 'snapshot';
}

/// Public play scopes may reach authorized subscribers even when the
/// fingerprint is not mapped to a play person/device. Confidential scopes must
/// not.
bool playSubscriberMaySeeScope({
  required String scope,
  required Set<String>? mappedScopes,
}) {
  final normalized = scope.isEmpty ? 'public' : scope;
  if (normalized == 'public') return true;
  if (mappedScopes == null) return false;
  return mappedScopes.contains(normalized);
}

/// Stable id for a delivered play envelope (fetch-by-ref / catch-up).
String playEventIdForEnvelope(Map envelope) {
  final sessionId = envelope['sessionId'] ?? 'session';
  final seq = envelope['seq'] ?? 0;
  final sender = envelope['senderDeviceId'] ?? 'sender';
  return 'play-$sessionId-$sender-$seq';
}

/// Build a play push frame that never exceeds [syncFrameMaxBytes].
///
/// Small envelopes may inline as `play.envelope`. Oversized bodies become
/// refs-only `play.event` (or `play.snapshot.hint`) carrying [playEventId] so
/// the subscriber can `play.get` the body after grant/visibility recheck.
Map<String, Object?> buildPlayPushFrame(
  Map envelope, {
  required String playEventId,
  int? syncSeq,
}) {
  final scope = envelope['scope'] as String? ?? 'public';
  final refs = <String, Object?>{
    'playEventId': playEventId,
    'sessionId': envelope['sessionId'],
    'seq': envelope['seq'],
    'scope': scope,
    if (envelope['kind'] != null) 'envelopeKind': envelope['kind'],
  };
  final full = <String, Object?>{
    'type': 'sync.event',
    'kind': 'play.envelope',
    if (syncSeq != null) 'seq': syncSeq,
    'refs': refs,
    'envelope': Map<String, Object?>.from(envelope),
  };
  final encoded = utf8.encode('${jsonEncode(full)}\n');
  if (encoded.length <= syncFrameMaxBytes) return full;
  final hintKind = playEnvelopeIsSnapshotReply(envelope)
      ? 'play.snapshot.hint'
      : 'play.event';
  return {
    'type': 'sync.event',
    'kind': hintKind,
    if (syncSeq != null) 'seq': syncSeq,
    'refs': {
      ...refs,
      'oversized': true,
    },
  };
}

/// Host-side sync ops backed by an in-process [CollabLedger] (+ optional passcode).
///
/// Passcode lookup flags (`hostAddressAlreadyKnown`, `peerCertificateConfirmed`)
/// are **client-asserted protocol gates**. The TLS server only proves the caller
/// presented a client certificate; it cannot verify a human compared fingerprints.
/// The joining UI must refuse to set those flags (and refuse to send lookup)
/// until the user has independently confirmed the full fingerprint locally.
///
/// Play confidential push requires [playScopesByFingerprint] entries. The app
/// only fills those when a play-session device already exists for the paired
/// peer deviceId; it does not invent person/device/grant bindings from pairing
/// alone. Unmapped subscribers still receive public play events only.
final class CollabPeerSyncOps {
  CollabPeerSyncOps({
    required this.ledger,
    this.passcodes,
    this.authorizedFingerprints = const {},
    this.localHostFingerprint,
    this.syncHub,
    this.playDeliver,
    this.playScopesByFingerprint = const {},
  });

  CollabLedger ledger;
  PeerPasscodeIndex? passcodes;
  Set<String> authorizedFingerprints;

  /// In-process host identity. May apply `play.deliver` locally and push to
  /// subscribers without being a remote mTLS client. Never used for
  /// [authorizeSubscribe] — a remote peer still needs to be in
  /// [authorizedFingerprints].
  String? localHostFingerprint;
  PeerSyncHub? syncHub;

  /// Optional `play.deliver` applicator (PlayLan / PeerPlayDeliveryHost).
  /// Kept as a callback so peer_io does not depend on studio_play.
  Future<Map<String, dynamic>?> Function(
    String fingerprint,
    Map<String, dynamic> body,
  )? playDeliver;

  /// Fingerprint → allowed play scopes. Missing entry means unmapped: public
  /// events may still push; confidential scopes must not.
  Map<String, Set<String>> playScopesByFingerprint;

  final Map<String, _SnapshotTransfer> _snapshotTransfers = {};
  int _snapshotTransferSeq = 0;

  bool authorizeSubscribe(String fingerprint, Map<String, dynamic> body) {
    return authorizedFingerprints.contains(fingerprint);
  }

  bool _mayHandle(String fingerprint) {
    if (authorizedFingerprints.contains(fingerprint)) return true;
    final host = localHostFingerprint;
    return host != null && host == fingerprint;
  }

  Set<String>? _mappedScopes(String fingerprint) {
    if (!playScopesByFingerprint.containsKey(fingerprint)) return null;
    return playScopesByFingerprint[fingerprint];
  }

  bool _mayPushPlayTo(String fingerprint, String scope) {
    if (!authorizedFingerprints.contains(fingerprint) &&
        fingerprint != localHostFingerprint) {
      return false;
    }
    // Host always sees its own events for local bookkeeping fetches.
    if (fingerprint == localHostFingerprint) return true;
    if (!authorizedFingerprints.contains(fingerprint)) return false;
    return playSubscriberMaySeeScope(
      scope: scope,
      mappedScopes: _mappedScopes(fingerprint),
    );
  }

  bool _eventVisibleTo(String fingerprint, SyncEvent event) {
    if (event.kind == SyncEventKind.playEvent ||
        event.kind == SyncEventKind.playSnapshotHint) {
      final scope = event.visibility['scope'] as String? ??
          event.refs['scope'] as String? ??
          'public';
      return _mayPushPlayTo(fingerprint, scope);
    }
    return authorizedFingerprints.contains(fingerprint) ||
        fingerprint == localHostFingerprint;
  }

  Future<Map<String, dynamic>?> handle(
    String fingerprint,
    Map<String, dynamic> body,
  ) async {
    final op = body['operation'];

    if (op == 'passcode.lookup') {
      final index = passcodes;
      if (index == null) throw const StudioException('PEER_PASSCODE_UNKNOWN');
      final code = body['passcode'];
      if (code is! String) throw const StudioException('PEER_SCHEMA');
      final invite = index.lookup(
        passcode: code,
        nowMs: DateTime.now().toUtc().millisecondsSinceEpoch,
        hostAddressAlreadyKnown: body['hostAddressAlreadyKnown'] == true,
        peerCertificateConfirmed: body['peerCertificateConfirmed'] == true,
      );
      return {'invite': invite.toJson()};
    }

    if (!_mayHandle(fingerprint)) {
      final snapId = body['snapshotId'];
      if (snapId is String && snapId.isNotEmpty) {
        _dropSnapshotTransfers(fingerprint, snapId);
      } else {
        _dropSnapshotTransfers(fingerprint);
      }
      throw const StudioException('PEER_NOT_AUTHORIZED');
    }
    if (op == 'sync.catchUp') {
      final since = body['sinceSeq'];
      final sinceSeq = since is int ? since : int.tryParse('$since') ?? 0;
      final page = ledger.syncLog.catchUp(
        sinceSeq: sinceSeq,
        visibleToRequester: (event) => _eventVisibleTo(fingerprint, event),
      );
      final events = <Map<String, Object?>>[];
      Map<String, Object?>? snapshotRef = page.snapshotRef == null
          ? null
          : Map<String, Object?>.from(page.snapshotRef!);
      for (final event in page.events) {
        if (event['type'] == 'sync.snapshot') {
          final raw = event['snapshot'];
          if (raw is! Map) continue;
          final filtered = filteredTruncatedSnapshot(
            fingerprint,
            Map<String, Object?>.from(raw),
          );
          final inline = <String, Object?>{
            'type': 'sync.snapshot',
            'snapshot': filtered,
            'retainedFromSeq': event['retainedFromSeq'],
          };
          final trial = {
            'type': 'sync.catchUp.page',
            'events': [inline],
            'complete': true,
          };
          if (utf8.encode(jsonEncode(trial)).length > syncFrameMaxBytes) {
            snapshotRef = {
              'type': 'sync.snapshot.ref',
              'snapshotId': filtered['id'] ?? 'snapshot',
              'retainedFromSeq': event['retainedFromSeq'],
            };
            continue;
          }
          events.add(inline);
        } else {
          events.add(Map<String, Object?>.from(event));
        }
      }
      return {
        'type': 'sync.catchUp.page',
        'events': events,
        'complete': page.complete,
        if (page.nextSinceSeq != null) 'nextSinceSeq': page.nextSinceSeq,
        if (snapshotRef != null) 'snapshotRef': snapshotRef,
      };
    }
    if (op == 'proposal.get') {
      final id = body['proposalId'];
      if (id is! String) throw const StudioException('PEER_SCHEMA');
      final proposal = ledger.proposalBodyById(id);
      if (proposal == null) {
        throw const StudioException('PROPOSAL_NOT_FOUND');
      }
      return {'proposal': proposal};
    }
    if (op == 'play.get') {
      final id = body['playEventId'];
      if (id is! String) throw const StudioException('PEER_SCHEMA');
      final envelope = ledger.playEnvelopeById(id);
      if (envelope == null) {
        throw const StudioException('PLAY_EVENT_NOT_FOUND');
      }
      final scope = envelope['scope'] as String? ?? 'public';
      if (!_mayPushPlayTo(fingerprint, scope)) {
        throw const StudioException('PLAY_SCOPE_DENIED');
      }
      return {'envelope': envelope};
    }
    if (op == 'proposal.push') {
      final raw = body['proposal'];
      if (raw is! Map) throw const StudioException('PEER_SCHEMA');
      final proposal = EditProposal.fromJson(Map<String, dynamic>.from(raw));
      ledger.upsertProposal(
        proposal: proposal,
        lifecycle: ProposalLifecycle.pending,
      );
      final event = ledger.noteProposalAvailable(proposal.proposalId);
      await ledger.flushIfNeeded(force: true);
      final hub = syncHub;
      if (hub != null) {
        await hub.publish(
          {
            'type': 'sync.event',
            'seq': event.seq,
            'kind': 'proposalAvailable',
            'refs': {'proposalId': proposal.proposalId},
          },
          allow: (sub) =>
              authorizedFingerprints.contains(sub.fingerprint) &&
              sub.fingerprint != fingerprint,
        );
      }
      return {
        'accepted': true,
        'proposalId': proposal.proposalId,
        'seq': event.seq,
      };
    }
    if (op == 'play.deliver') {
      final deliver = playDeliver;
      if (deliver == null) {
        throw const StudioException('PLAY_DELIVERY_NOT_ATTACHED');
      }
      final result = await deliver(fingerprint, body);
      if (result == null) return null;
      final hub = syncHub;
      final envelopeRaw = result['envelope'] ?? body['envelope'];
      if (result['accepted'] == true &&
          envelopeRaw is Map &&
          !playEnvelopeIsSnapshotReply(envelopeRaw)) {
        final envelope = Map<String, Object?>.from(envelopeRaw);
        final scope = envelope['scope'] as String? ?? 'public';
        final playEventId = playEventIdForEnvelope(envelope);
        ledger.upsertPlayEnvelope(
          playEventId: playEventId,
          envelope: envelope,
        );
        final event = ledger.notePlayEvent(
          playEventId: playEventId,
          scope: scope,
          refs: {
            'sessionId': envelope['sessionId'],
            'envelopeSeq': envelope['seq'],
            if (envelope['kind'] != null) 'envelopeKind': envelope['kind'],
          },
        );
        await ledger.flushIfNeeded(force: true);
        if (hub != null) {
          final frame = buildPlayPushFrame(
            envelope,
            playEventId: playEventId,
            syncSeq: event.seq,
          );
          await hub.publish(
            frame,
            allow: (sub) =>
                sub.fingerprint != fingerprint &&
                _mayPushPlayTo(sub.fingerprint, scope),
          );
        }
        return {
          ...Map<String, dynamic>.from(result),
          'playEventId': playEventId,
          'seq': event.seq,
        };
      }
      return result;
    }
    if (op == 'snapshot.get') {
      final id = body['snapshotId'];
      if (id is! String || id.isEmpty) {
        throw const StudioException('PEER_SCHEMA');
      }
      final snap = ledger.syncLog.snapshotById(id);
      if (snap == null) {
        _dropSnapshotTransfers(fingerprint, id);
        throw const StudioException('SYNC_SNAPSHOT_NOT_FOUND');
      }
      final gate = snap['visibilityGate'];
      if (gate is Map) {
        final visible = _eventVisibleTo(
          fingerprint,
          SyncEvent(
            seq: ledger.syncLog.lowestSeq,
            kind: SyncEventKind.playSnapshotHint,
            refs: const {'snapshot': true},
            visibility: Map<String, Object?>.from(gate),
          ),
        );
        if (!visible) {
          _dropSnapshotTransfers(fingerprint, id);
          throw const StudioException('SYNC_NOT_AUTHORIZED');
        }
      }
      final rawIndex = body['chunkIndex'];
      final chunkIndex =
          rawIndex is int ? rawIndex : int.tryParse('$rawIndex') ?? 0;
      final requestedTransfer = body['transferId'];
      late final String transferId;
      late final List<int> bytes;
      if (requestedTransfer == null) {
        final visibleSnap = filteredTruncatedSnapshot(fingerprint, snap);
        bytes = utf8.encode(jsonEncode(visibleSnap));
        _dropSnapshotTransfers(fingerprint, id);
        transferId = _nextSnapshotTransferId();
        _snapshotTransfers[transferId] = _SnapshotTransfer(
          fingerprint: fingerprint,
          snapshotId: id,
          bytes: bytes,
        );
      } else if (requestedTransfer is String && requestedTransfer.isNotEmpty) {
        final saved = _snapshotTransfers[requestedTransfer];
        if (saved == null ||
            saved.fingerprint != fingerprint ||
            saved.snapshotId != id) {
          throw const StudioException('SYNC_SNAPSHOT_TRANSFER_MISMATCH');
        }
        final current =
            utf8.encode(jsonEncode(filteredTruncatedSnapshot(fingerprint, snap)));
        if (!_sameBytes(current, saved.bytes)) {
          _snapshotTransfers.remove(requestedTransfer);
          throw const StudioException('SYNC_SNAPSHOT_CHANGED');
        }
        transferId = requestedTransfer;
        bytes = saved.bytes;
      } else {
        throw const StudioException('PEER_SCHEMA');
      }
      const rawChunk = 32 * 1024;
      final chunkCount =
          bytes.isEmpty ? 1 : (bytes.length + rawChunk - 1) ~/ rawChunk;
      if (chunkIndex < 0 || chunkIndex >= chunkCount) {
        throw const StudioException('SYNC_SNAPSHOT_CHUNK_RANGE');
      }
      final start = chunkIndex * rawChunk;
      final end =
          start + rawChunk < bytes.length ? start + rawChunk : bytes.length;
      return {
        'type': 'sync.snapshot.chunk',
        'snapshotId': id,
        'chunkIndex': chunkIndex,
        'chunkCount': chunkCount,
        'transferId': transferId,
        'base64': base64.encode(bytes.sublist(start, end)),
      };
    }
    return null;
  }

  /// Filter a truncated snapshot for [fingerprint] without mutating storage.
  Map<String, Object?> filteredTruncatedSnapshot(
    String fingerprint,
    Map<String, Object?> snap,
  ) {
    final proposals = snap['proposals'];
    final play = snap['playEnvelopes'];
    final filteredPlay = <String, Object?>{};
    if (play is Map) {
      for (final entry in play.entries) {
        final envelope = entry.value;
        if (envelope is! Map) continue;
        final scope = envelope['scope'] as String? ?? 'public';
        if (_mayPushPlayTo(fingerprint, scope)) {
          filteredPlay['${entry.key}'] = Map<String, Object?>.from(envelope);
        }
      }
    }
    final visibleProposals = <String, Object?>{};
    if (proposals is Map &&
        (authorizedFingerprints.contains(fingerprint) ||
            fingerprint == localHostFingerprint)) {
      for (final e in proposals.entries) {
        if (e.value is Map) {
          visibleProposals['${e.key}'] =
              Map<String, Object?>.from(e.value as Map);
        }
      }
    }
    return {
      'id': snap['id'],
      'kind': snap['kind'],
      'proposals': visibleProposals,
      'playEnvelopes': filteredPlay,
    };
  }

  String _nextSnapshotTransferId() => 'xfer-${++_snapshotTransferSeq}';

  void _dropSnapshotTransfers(String fingerprint, [String? snapshotId]) {
    _snapshotTransfers.removeWhere((_, saved) {
      if (saved.fingerprint != fingerprint) return false;
      if (snapshotId == null) return true;
      return saved.snapshotId == snapshotId;
    });
  }

  bool _sameBytes(List<int> a, List<int> b) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

final class _SnapshotTransfer {
  _SnapshotTransfer({
    required this.fingerprint,
    required this.snapshotId,
    required this.bytes,
  });

  final String fingerprint;
  final String snapshotId;
  final List<int> bytes;
}
