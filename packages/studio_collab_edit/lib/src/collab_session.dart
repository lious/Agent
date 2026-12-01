import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';

import 'codes.dart';
import 'collab_intent.dart';
import 'collab_port.dart';
import 'conflict_classifier.dart';
import 'conflict_resolution.dart';
import 'edit_proposal.dart';
import 'logical_clock.dart';
import 'writer_lease.dart';

enum ApplyOutcomeKind { applied, noOpDuplicate, parked, conflicted, refused }

final class ApplyOutcome {
  const ApplyOutcome({
    required this.kind,
    required this.classification,
    this.project,
    this.code,
    this.detail = '',
  });

  final ApplyOutcomeKind kind;
  final ConflictClassification classification;
  final ProjectDocument? project;
  final String? code;
  final String detail;

  bool get applied => kind == ApplyOutcomeKind.applied;
  bool get isNoOp => kind == ApplyOutcomeKind.noOpDuplicate;
}

/// In-memory single-writer collaboration session. Proposals are not stored
/// in SQLite (schema stays at user_version = 9; no `edit_proposals` table).
final class CollabSession {
  CollabSession({
    required this.port,
    required this.localDeviceId,
    ConflictClassifier? classifier,
    WriterLeaseLedger? leases,
  }) : classifier = classifier ?? const ConflictClassifier(),
       leases = leases ?? WriterLeaseLedger(),
       _clock = LogicalClock.zero(localDeviceId) {
    requireId(localDeviceId);
  }

  final CollabProjectPort port;
  final String localDeviceId;
  final ConflictClassifier classifier;
  final WriterLeaseLedger leases;

  LogicalClock _clock;
  LogicalClock get clock => _clock;
  Future<void> _queue = Future<void>.value();

  final _journal = <AppliedWrite>[];
  final _records = <String, ProposalRecord>{};
  final _byIdempotency = <String, EditProposal>{};
  final _appliedKeys = <String>{};
  final _audit = <AuditEvent>[];
  var _proposalSerial = 0;

  ProjectDocument get project => port.current;
  BigInt get revision => port.current.revision;
  List<AuditEvent> get auditTrail => List.unmodifiable(_audit);
  Set<String> get appliedIdempotencyKeys => Set.unmodifiable(_appliedKeys);
  bool get holdsWriterLease => leases.isHeldBy(localDeviceId);
  bool get canUndo => port.canUndo;
  bool get canRedo => port.canRedo;
  bool get manualEditingAvailable => port.manualEditingAvailable;

  List<ProposalRecord> get pendingProposals => [
    for (final record in _records.values)
      if (record.lifecycle == ProposalLifecycle.pending ||
          record.lifecycle == ProposalLifecycle.conflicted)
        record,
  ];

  List<ProposalRecord> get conflicts => [
    for (final record in _records.values)
      if (record.lifecycle == ProposalLifecycle.conflicted) record,
  ];

  WriterLease acquireLease() {
    final lease = leases.acquire(
      deviceId: localDeviceId,
      actorKind: CollabActorKind.editor,
    );
    _audit.add(
      AuditEvent(
        kind: 'lease_acquired',
        detail: 'lease ${lease.leaseId} held by $localDeviceId',
      ),
    );
    return lease;
  }

  void releaseLease() {
    final held = leases.current;
    if (held == null) return;
    leases.release(leaseId: held.leaseId, deviceId: localDeviceId);
    _audit.add(
      AuditEvent(
        kind: 'lease_released',
        detail: 'lease ${held.leaseId} released by $localDeviceId',
      ),
    );
  }

  EditProposal proposalFromIntent({
    required CollabIntent intent,
    required String proposalId,
    required String idempotencyKey,
    CollabActorKind actorKind = CollabActorKind.editor,
    String? actorDeviceId,
    BigInt? baseRevision,
  }) {
    _clock = _clock.tick();
    return EditProposal(
      proposalId: proposalId,
      idempotencyKey: idempotencyKey,
      actorDeviceId: actorDeviceId ?? localDeviceId,
      actorKind: actorKind,
      baseRevision: baseRevision ?? port.current.revision,
      clock: _clock,
      intent: intent,
    );
  }

  String nextProposalId([String prefix = 'prop']) =>
      '$prefix-$localDeviceId-${++_proposalSerial}';

  Future<ApplyOutcome> submitLocal(EditProposal proposal) =>
      _serialized(() => _ingest(proposal, origin: 'local'));

  Future<ApplyOutcome> ingestRemote(EditProposal proposal) =>
      _serialized(() => _ingest(proposal, origin: 'remote'));

  Future<ApplyOutcome> resolve({
    required String proposalId,
    required ResolutionStrategy strategy,
    CollabIntent? manualIntent,
  }) =>
      _serialized(
        () => _resolve(
          proposalId: proposalId,
          strategy: strategy,
          manualIntent: manualIntent,
        ),
      );

  Future<ProjectDocument> undo() => _serialized(() async {
    final next = await port.undo(expectedRevision: port.current.revision);
    _audit.add(
      AuditEvent(
        kind: 'undo',
        detail: 'undo to revision ${next.revision}',
        revision: next.revision,
      ),
    );
    return next;
  });

  Future<ProjectDocument> redo() => _serialized(() async {
    final next = await port.redo(expectedRevision: port.current.revision);
    _audit.add(
      AuditEvent(
        kind: 'redo',
        detail: 'redo to revision ${next.revision}',
        revision: next.revision,
      ),
    );
    return next;
  });

  Future<T> _serialized<T>(Future<T> Function() body) {
    final result = _queue.then((_) => body());
    _queue = result.then((_) {}, onError: (_) {});
    return result;
  }

  Future<ApplyOutcome> _ingest(
    EditProposal proposal, {
    required String origin,
  }) async {
    _clock = _clock.observe(proposal.clock);
    final classification = classifier.classify(
      proposal: proposal,
      current: port.current,
      journal: _journal,
      pending: [
        for (final record in pendingProposals) record.proposal,
      ],
      recordedKeys: _appliedKeys,
      recordedPayloads: _byIdempotency,
      leaseHeldByLocal: holdsWriterLease,
      applyAsWorker: false,
    );

    if (classification.disposition == ProposalDisposition.alreadyApplied) {
      _audit.add(
        AuditEvent(
          kind: 'proposal_noop_duplicate',
          detail: 'duplicate delivery of ${proposal.idempotencyKey}',
          proposalId: proposal.proposalId,
          revision: port.current.revision,
        ),
      );
      return ApplyOutcome(
        kind: ApplyOutcomeKind.noOpDuplicate,
        classification: classification,
        project: port.current,
        code: proposalAlreadyApplied,
        detail: classification.reason,
      );
    }
    if (classification.disposition == ProposalDisposition.refused &&
        classification.code == idempotencyKeyReused) {
      throw const StudioException(idempotencyKeyReused);
    }

    _records[proposal.proposalId] = ProposalRecord(
      proposal: proposal,
      lifecycle: ProposalLifecycle.pending,
      classification: classification,
    );

    if (!holdsWriterLease) {
      _audit.add(
        AuditEvent(
          kind: 'proposal_parked',
          detail: 'parked $origin proposal; writer lease required',
          proposalId: proposal.proposalId,
        ),
      );
      return ApplyOutcome(
        kind: ApplyOutcomeKind.parked,
        classification: classification,
        project: port.current,
        code: writerLeaseRequired,
        detail: classification.reason,
      );
    }
    if (proposal.actorKind == CollabActorKind.worker &&
        origin == 'local' &&
        proposal.actorDeviceId == localDeviceId) {
      // A worker identity on this session still cannot apply directly.
      final refused = const ConflictClassification(
        disposition: ProposalDisposition.refused,
        code: workerDirectEditForbidden,
        reason: 'Workers cannot apply project edits directly',
      );
      _records[proposal.proposalId]!.classification = refused;
      _records[proposal.proposalId]!.lifecycle = ProposalLifecycle.rejected;
      _audit.add(
        AuditEvent(
          kind: 'worker_direct_edit_forbidden',
          detail: 'worker proposal ${proposal.proposalId} was not applied',
          proposalId: proposal.proposalId,
        ),
      );
      return ApplyOutcome(
        kind: ApplyOutcomeKind.refused,
        classification: refused,
        code: workerDirectEditForbidden,
        detail: refused.reason,
      );
    }
    if (classification.isConflict) {
      _records[proposal.proposalId]!.lifecycle = ProposalLifecycle.conflicted;
      _audit.add(
        AuditEvent(
          kind: 'conflict_detected',
          detail: classification.reason,
          proposalId: proposal.proposalId,
          revision: port.current.revision,
        ),
      );
      return ApplyOutcome(
        kind: ApplyOutcomeKind.conflicted,
        classification: classification,
        project: port.current,
        code: classification.code,
        detail: classification.reason,
      );
    }
    return _applyProposal(proposal, origin: origin);
  }

  Future<ApplyOutcome> _applyProposal(
    EditProposal proposal, {
    required String origin,
  }) async {
    final operation = proposal.intent.materialize(port.current);
    final before = port.current.revision;
    final next = await port.edit(
      operation,
      expectedRevision: before,
    );
    if (next.revision != before) {
      _journal.add(
        AppliedWrite(
          revision: next.revision,
          proposalId: proposal.proposalId,
          idempotencyKey: proposal.idempotencyKey,
          writeSet: proposal.writeSet,
        ),
      );
    }
    _appliedKeys.add(proposal.idempotencyKey);
    _byIdempotency[proposal.idempotencyKey] = proposal;
    final record = _records[proposal.proposalId] ??
        ProposalRecord(proposal: proposal, lifecycle: ProposalLifecycle.applied);
    record.lifecycle = ProposalLifecycle.applied;
    _records[proposal.proposalId] = record;
    _audit.add(
      AuditEvent(
        kind: 'proposal_applied',
        detail: 'applied $origin proposal at revision ${next.revision}',
        proposalId: proposal.proposalId,
        revision: next.revision,
      ),
    );
    return ApplyOutcome(
      kind: ApplyOutcomeKind.applied,
      classification: const ConflictClassification(
        disposition: ProposalDisposition.autoMerge,
        reason: 'Applied as a single command-stack transaction',
      ),
      project: next,
    );
  }

  Future<ApplyOutcome> _resolve({
    required String proposalId,
    required ResolutionStrategy strategy,
    CollabIntent? manualIntent,
  }) async {
    final record = _records[proposalId];
    if (record == null) {
      throw const StudioException(proposalNotFound);
    }
    if (!holdsWriterLease) {
      throw const StudioException(writerLeaseRequired);
    }
    final proposal = record.proposal;
    switch (strategy) {
      case ResolutionStrategy.acceptLocal:
        record.lifecycle = ProposalLifecycle.rejected;
        _appliedKeys.add(proposal.idempotencyKey);
        _byIdempotency[proposal.idempotencyKey] = proposal;
        record.resolution = ResolutionRecord(
          strategy: strategy,
          proposalId: proposalId,
          resolvedByDeviceId: localDeviceId,
          resultingRevision: port.current.revision,
          lifecycle: ProposalLifecycle.rejected,
          audit: 'Kept the local document; remote proposal rejected',
        );
        _audit.add(
          AuditEvent(
            kind: 'conflict_resolved',
            detail: 'acceptLocal rejected ${proposal.proposalId}',
            proposalId: proposalId,
            revision: port.current.revision,
          ),
        );
        return ApplyOutcome(
          kind: ApplyOutcomeKind.parked,
          classification:
              record.classification ??
              const ConflictClassification(
                disposition: ProposalDisposition.conflict,
                code: conflictUnresolved,
              ),
          project: port.current,
          detail: 'acceptLocal: remote proposal rejected, local state kept',
        );
      case ResolutionStrategy.acceptRemote:
        final applied = await _applyProposal(proposal, origin: 'acceptRemote');
        record.resolution = ResolutionRecord(
          strategy: strategy,
          proposalId: proposalId,
          resolvedByDeviceId: localDeviceId,
          resultingRevision: port.current.revision,
          lifecycle: ProposalLifecycle.applied,
          audit: 'Accepted the remote proposal as a single transaction',
          mergedOperation: proposal.intent.materialize(port.current),
        );
        _audit.add(
          AuditEvent(
            kind: 'conflict_resolved',
            detail: 'acceptRemote applied ${proposal.proposalId}',
            proposalId: proposalId,
            revision: port.current.revision,
          ),
        );
        return applied;
      case ResolutionStrategy.rebaseProposal:
        _clock = _clock.tick();
        final rebased = proposal.rebased(
          proposalId: nextProposalId('rebased'),
          idempotencyKey: '${proposal.idempotencyKey}-rebased-${_clock.ticks}',
          baseRevision: port.current.revision,
          clock: _clock,
        );
        record.lifecycle = ProposalLifecycle.rebased;
        _appliedKeys.add(proposal.idempotencyKey);
        _byIdempotency[proposal.idempotencyKey] = proposal;
        record.resolution = ResolutionRecord(
          strategy: strategy,
          proposalId: proposalId,
          resolvedByDeviceId: localDeviceId,
          resultingRevision: port.current.revision,
          lifecycle: ProposalLifecycle.rebased,
          audit: 'Rebased onto revision ${port.current.revision} as ${rebased.proposalId}',
        );
        _audit.add(
          AuditEvent(
            kind: 'conflict_resolved',
            detail:
                'rebaseProposal ${proposal.proposalId} -> ${rebased.proposalId}',
            proposalId: proposalId,
            revision: port.current.revision,
          ),
        );
        return _ingest(rebased, origin: 'rebased');
      case ResolutionStrategy.manualMerge:
        if (manualIntent == null) {
          throw const StudioException(manualMergeRequired);
        }
        _clock = _clock.tick();
        final merged = EditProposal(
          proposalId: nextProposalId('merged'),
          idempotencyKey: '${proposal.idempotencyKey}-merged-${_clock.ticks}',
          actorDeviceId: localDeviceId,
          actorKind: CollabActorKind.editor,
          baseRevision: port.current.revision,
          clock: _clock,
          intent: manualIntent,
          parentProposalId: proposal.proposalId,
        );
        record.lifecycle = ProposalLifecycle.rebased;
        _appliedKeys.add(proposal.idempotencyKey);
        _byIdempotency[proposal.idempotencyKey] = proposal;
        final applied = await _applyProposal(merged, origin: 'manualMerge');
        record.resolution = ResolutionRecord(
          strategy: strategy,
          proposalId: proposalId,
          resolvedByDeviceId: localDeviceId,
          resultingRevision: port.current.revision,
          lifecycle: ProposalLifecycle.applied,
          audit: 'Manual merge applied as ${merged.proposalId}',
          mergedOperation: manualIntent.materialize(port.current),
        );
        _audit.add(
          AuditEvent(
            kind: 'conflict_resolved',
            detail: 'manualMerge ${proposal.proposalId} -> ${merged.proposalId}',
            proposalId: proposalId,
            revision: port.current.revision,
          ),
        );
        return applied;
    }
  }
}
