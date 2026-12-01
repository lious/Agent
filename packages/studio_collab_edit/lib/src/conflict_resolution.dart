import 'package:studio_document/studio_document.dart';

import 'conflict_classifier.dart';
import 'edit_proposal.dart';

/// Explicit resolution strategies. There is no implicit last-writer-wins and
/// no CRDT automatic convergence.
enum ResolutionStrategy {
  acceptLocal,
  acceptRemote,
  manualMerge,
  rebaseProposal,
}

enum ProposalLifecycle {
  pending,
  applied,
  rejected,
  conflicted,
  rebased,
  noOpDuplicate,
}

final class ResolutionRecord {
  const ResolutionRecord({
    required this.strategy,
    required this.proposalId,
    required this.resolvedByDeviceId,
    required this.resultingRevision,
    required this.lifecycle,
    this.audit = '',
    this.mergedOperation,
  });

  final ResolutionStrategy strategy;
  final String proposalId;
  final String resolvedByDeviceId;
  final BigInt resultingRevision;
  final ProposalLifecycle lifecycle;
  final String audit;
  final EditOperation? mergedOperation;

  Map<String, Object?> toJson() => {
    'strategy': strategy.name,
    'proposalId': proposalId,
    'resolvedByDeviceId': resolvedByDeviceId,
    'resultingRevision': resultingRevision.toString(),
    'lifecycle': lifecycle.name,
    'audit': audit,
    if (mergedOperation != null) 'mergedOperation': mergedOperation!.toJson(),
  };
}

final class AuditEvent {
  const AuditEvent({
    required this.kind,
    required this.detail,
    this.proposalId,
    this.revision,
  });

  final String kind;
  final String detail;
  final String? proposalId;
  final BigInt? revision;

  Map<String, Object?> toJson() => {
    'kind': kind,
    'detail': detail,
    if (proposalId != null) 'proposalId': proposalId,
    if (revision != null) 'revision': revision!.toString(),
  };
}

final class ProposalRecord {
  ProposalRecord({
    required this.proposal,
    required this.lifecycle,
    this.classification,
    this.resolution,
  });

  final EditProposal proposal;
  ProposalLifecycle lifecycle;
  ConflictClassification? classification;
  ResolutionRecord? resolution;

  Map<String, Object?> toJson() => {
    'proposal': proposal.toJson(),
    'lifecycle': lifecycle.name,
    if (resolution != null) 'resolution': resolution!.toJson(),
  };
}
