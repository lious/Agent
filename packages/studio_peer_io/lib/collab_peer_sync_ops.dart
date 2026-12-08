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

/// Build a play push frame that never exceeds [syncFrameMaxBytes].
///
/// Full envelopes go out as `play.envelope`. Oversized bodies become refs-only
/// `play.event` (or `play.snapshot.hint` for snapshot-shaped refs). There is
/// still no play fetch-by-ref / sync-log catch-up for these events; the host
/// simply must not emit an oversized frame.
Map<String, Object?> buildPlayPushFrame(Map envelope) {
  final refs = <String, Object?>{
    'sessionId': envelope['sessionId'],
    'seq': envelope['seq'],
    if (envelope['kind'] != null) 'envelopeKind': envelope['kind'],
    if (envelope['scope'] != null) 'scope': envelope['scope'],
  };
  final full = <String, Object?>{
    'type': 'sync.event',
    'kind': 'play.envelope',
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

  bool authorizeSubscribe(String fingerprint, Map<String, dynamic> body) {
    return authorizedFingerprints.contains(fingerprint);
  }

  bool _mayHandle(String fingerprint) {
    if (authorizedFingerprints.contains(fingerprint)) return true;
    final host = localHostFingerprint;
    return host != null && host == fingerprint;
  }

  bool _mayPushPlayTo(String fingerprint, String scope) {
    if (!authorizedFingerprints.contains(fingerprint)) return false;
    return playSubscriberMaySeeScope(
      scope: scope,
      mappedScopes: playScopesByFingerprint.containsKey(fingerprint)
          ? playScopesByFingerprint[fingerprint]
          : null,
    );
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
      throw const StudioException('PEER_NOT_AUTHORIZED');
    }
    if (op == 'sync.catchUp') {
      final since = body['sinceSeq'];
      final sinceSeq = since is int ? since : int.tryParse('$since') ?? 0;
      final page = ledger.syncLog.catchUp(
        sinceSeq: sinceSeq,
        visibleToRequester: (_) => true,
      );
      return {
        'type': 'sync.catchUp.page',
        'events': page.events,
        'complete': page.complete,
        if (page.nextSinceSeq != null) 'nextSinceSeq': page.nextSinceSeq,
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
      final envelope = result['envelope'] ?? body['envelope'];
      if (hub != null &&
          result['accepted'] == true &&
          envelope is Map &&
          !playEnvelopeIsSnapshotReply(envelope)) {
        // Push to other authorized subscribers allowed to see this scope.
        // Snapshot replies stay on the POST response only.
        final scope = envelope['scope'] as String? ?? 'public';
        final frame = buildPlayPushFrame(Map<String, Object?>.from(envelope));
        await hub.publish(
          frame,
          allow: (sub) =>
              sub.fingerprint != fingerprint &&
              _mayPushPlayTo(sub.fingerprint, scope),
        );
      }
      return result;
    }
    return null;
  }
}
