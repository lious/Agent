import 'package:studio_collab_edit/studio_collab_edit.dart';
import 'package:studio_contracts/studio_contracts.dart';

import 'peer_invite.dart';

/// Host-side sync ops backed by an in-process [CollabLedger] (+ optional passcode).
final class CollabPeerSyncOps {
  CollabPeerSyncOps({
    required this.ledger,
    this.passcodes,
    this.authorizedFingerprints = const {},
  });

  CollabLedger ledger;
  PeerPasscodeIndex? passcodes;
  Set<String> authorizedFingerprints;

  bool authorizeSubscribe(String fingerprint, Map<String, dynamic> body) {
    return authorizedFingerprints.contains(fingerprint);
  }

  Future<Map<String, dynamic>?> handle(
    String fingerprint,
    Map<String, dynamic> body,
  ) async {
    if (!authorizedFingerprints.contains(fingerprint)) {
      throw const StudioException('PEER_NOT_AUTHORIZED');
    }
    final op = body['operation'];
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
      ledger.noteProposalAvailable(proposal.proposalId);
      await ledger.flushIfNeeded(force: true);
      return {
        'accepted': true,
        'proposalId': proposal.proposalId,
      };
    }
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
    return null;
  }
}
