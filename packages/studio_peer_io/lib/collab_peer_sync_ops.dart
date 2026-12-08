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
  });

  CollabLedger ledger;
  PeerPasscodeIndex? passcodes;
  Set<String> authorizedFingerprints;
  PeerSyncHub? syncHub;

  bool authorizeSubscribe(String fingerprint, Map<String, dynamic> body) {
    return authorizedFingerprints.contains(fingerprint);
  }

  Future<Map<String, dynamic>?> handle(
    String fingerprint,
    Map<String, dynamic> body,
  ) async {
    final op = body['operation'];

    // Public invite retrieval is grant-agnostic but still requires mTLS client
    // cert at the HTTP layer. Flags are not server-verified human confirmation.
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
        // Push refs only to other authorized subscribers — never broadcast to
        // every socket, and skip the pusher (they already have the body).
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
    return null;
  }
}
