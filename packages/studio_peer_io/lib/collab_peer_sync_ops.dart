import 'package:studio_collab_edit/studio_collab_edit.dart';
import 'package:studio_contracts/studio_contracts.dart';

import 'peer_invite.dart';
import 'peer_sync_channel.dart';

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
    this.syncHub,
    this.playDeliver,
  });

  CollabLedger ledger;
  PeerPasscodeIndex? passcodes;
  Set<String> authorizedFingerprints;
  PeerSyncHub? syncHub;

  /// Optional `play.deliver` applicator (PlayLan / PeerPlayDeliveryHost).
  /// Kept as a callback so peer_io does not depend on studio_play.
  Future<Map<String, dynamic>?> Function(
    String fingerprint,
    Map<String, dynamic> body,
  )? playDeliver;

  bool authorizeSubscribe(String fingerprint, Map<String, dynamic> body) {
    return authorizedFingerprints.contains(fingerprint);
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

    if (!authorizedFingerprints.contains(fingerprint)) {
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
      if (hub != null && result['accepted'] == true && envelope is Map) {
        // Push envelope to other authorized subscribers; each endpoint
        // re-checks grant/person/device filters on receive.
        await hub.publish(
          {
            'type': 'sync.event',
            'kind': 'play.envelope',
            'refs': {
              'sessionId': envelope['sessionId'],
              'seq': envelope['seq'],
            },
            'envelope': Map<String, Object?>.from(envelope),
          },
          allow: (sub) =>
              authorizedFingerprints.contains(sub.fingerprint) &&
              sub.fingerprint != fingerprint,
        );
      }
      return result;
    }
    return null;
  }
}
