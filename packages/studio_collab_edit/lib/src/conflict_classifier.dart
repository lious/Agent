import 'package:studio_document/studio_document.dart';

import 'codes.dart';
import 'collab_intent.dart';
import 'collab_target.dart';
import 'edit_proposal.dart';

enum ProposalDisposition {
  autoMerge,
  alreadyApplied,
  conflict,
  refused,
}

/// Deterministic classification of one incoming proposal against a journal of
/// writes and any still-open peer proposals. This is not last-writer-wins
/// and not a CRDT: overlapping writes become an explicit conflict.
final class ConflictClassification {
  const ConflictClassification({
    required this.disposition,
    this.code,
    this.overlapping = const [],
    this.reason = '',
  });

  final ProposalDisposition disposition;
  final String? code;
  final List<CollabTarget> overlapping;
  final String reason;

  bool get canAutoMerge => disposition == ProposalDisposition.autoMerge;
  bool get isConflict => disposition == ProposalDisposition.conflict;

  Map<String, Object?> toJson() => {
    'disposition': disposition.name,
    if (code != null) 'code': code,
    'overlapping': [for (final t in overlapping) t.toJson()],
    'reason': reason,
  };
}

final class AppliedWrite {
  const AppliedWrite({
    required this.revision,
    required this.proposalId,
    required this.idempotencyKey,
    required this.writeSet,
  });

  final BigInt revision;
  final String proposalId;
  final String idempotencyKey;
  final List<CollabTarget> writeSet;
}

final class ConflictClassifier {
  const ConflictClassifier();

  ConflictClassification classify({
    required EditProposal proposal,
    required ProjectDocument current,
    required Iterable<AppliedWrite> journal,
    required Iterable<EditProposal> pending,
    required Set<String> recordedKeys,
    required Map<String, EditProposal> recordedPayloads,
    required bool leaseHeldByLocal,
    required bool applyAsWorker,
  }) {
    final prior = recordedPayloads[proposal.idempotencyKey];
    if (prior != null || recordedKeys.contains(proposal.idempotencyKey)) {
      if (prior != null && !_samePayload(prior, proposal)) {
        return const ConflictClassification(
          disposition: ProposalDisposition.refused,
          code: idempotencyKeyReused,
          reason: 'Idempotency key already bound to a different proposal payload',
        );
      }
      return const ConflictClassification(
        disposition: ProposalDisposition.alreadyApplied,
        code: proposalAlreadyApplied,
        reason: 'Duplicate proposal delivery is a no-op',
      );
    }
    if (applyAsWorker || proposal.actorKind == CollabActorKind.worker) {
      // Workers may be classified for display, but a worker cannot be the
      // applying actor. The session refuses apply separately; a worker
      // *proposal* is still classified against the journal.
      if (applyAsWorker) {
        return const ConflictClassification(
          disposition: ProposalDisposition.refused,
          code: workerDirectEditForbidden,
          reason: 'Workers cannot apply project edits directly',
        );
      }
    }
    if (!leaseHeldByLocal) {
      return const ConflictClassification(
        disposition: ProposalDisposition.refused,
        code: writerLeaseRequired,
        reason: 'Single-writer lease is required to apply a proposal',
      );
    }

    final currentRevision = current.revision;
    if (proposal.baseRevision > currentRevision) {
      return ConflictClassification(
        disposition: ProposalDisposition.conflict,
        code: revisionConflict,
        reason:
            'Proposal base revision ${proposal.baseRevision} is ahead of current $currentRevision',
      );
    }

    final against = <({CollabTarget target, String origin})>[
      for (final write in _writesSince(journal, proposal.baseRevision, currentRevision))
        for (final target in write.writeSet) (target: target, origin: write.proposalId),
      for (final open in pending)
        if (open.proposalId != proposal.proposalId &&
            open.idempotencyKey != proposal.idempotencyKey)
          for (final target in open.writeSet)
            (target: target, origin: open.proposalId),
    ];

    if (proposal.baseRevision < currentRevision) {
      final covered = _journalCovers(
        journal,
        fromExclusive: proposal.baseRevision,
        toInclusive: currentRevision,
      );
      if (!covered) {
        return const ConflictClassification(
          disposition: ProposalDisposition.conflict,
          code: readSetStale,
          reason:
              'Intervening revisions are not in the collaboration journal; rebase or resolve explicitly',
        );
      }
    }

    final hits = <CollabTarget>[];
    String? code;
    for (final entry in against) {
      for (final readOrWrite in [...proposal.readSet, ...proposal.writeSet]) {
        if (readOrWrite.overlaps(entry.target)) {
          hits.add(readOrWrite);
          hits.add(entry.target);
          final nextCode = _codeFor(proposal, readOrWrite, entry.target);
          code ??= nextCode;
        }
      }
    }
    if (hits.isNotEmpty) {
      return ConflictClassification(
        disposition: ProposalDisposition.conflict,
        code: code ?? targetOverlap,
        overlapping: _unique(hits),
        reason: 'Overlapping targets require an explicit resolution strategy',
      );
    }
    return const ConflictClassification(
      disposition: ProposalDisposition.autoMerge,
      reason:
          'Non-overlapping write and read sets can be applied in logical-clock order',
    );
  }

  bool _samePayload(EditProposal a, EditProposal b) =>
      a.proposalId == b.proposalId &&
      a.actorDeviceId == b.actorDeviceId &&
      a.baseRevision == b.baseRevision &&
      a.intent.toJson().toString() == b.intent.toJson().toString();

  Iterable<AppliedWrite> _writesSince(
    Iterable<AppliedWrite> journal,
    BigInt base,
    BigInt current,
  ) =>
      journal.where((w) => w.revision > base && w.revision <= current);

  bool _journalCovers(
    Iterable<AppliedWrite> journal, {
    required BigInt fromExclusive,
    required BigInt toInclusive,
  }) {
    if (fromExclusive >= toInclusive) return true;
    final seen = {for (final write in journal) write.revision};
    var cursor = fromExclusive + BigInt.one;
    while (cursor <= toInclusive) {
      if (!seen.contains(cursor)) return false;
      cursor += BigInt.one;
    }
    return true;
  }

  String _codeFor(EditProposal proposal, CollabTarget a, CollabTarget b) {
    if (proposal.intent.isAutomaticWriteback ||
        a.kind == CollabTargetKind.aiWriteback ||
        b.kind == CollabTargetKind.aiWriteback) {
      if (a.kind == CollabTargetKind.caption ||
          b.kind == CollabTargetKind.caption ||
          a.kind == CollabTargetKind.captionsCollection ||
          b.kind == CollabTargetKind.captionsCollection) {
        return fieldLocked;
      }
    }
    return overlapCode(a, b);
  }

  List<CollabTarget> _unique(List<CollabTarget> items) {
    final seen = <String>{};
    final out = <CollabTarget>[];
    for (final item in items) {
      if (seen.add(item.fingerprint)) out.add(item);
    }
    return out;
  }
}
