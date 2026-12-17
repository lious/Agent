import 'package:studio_contracts/studio_contracts.dart';

import 'collab_intent.dart';
import 'collab_target.dart';
import 'logical_clock.dart';

/// Envelope for a single-writer project edit proposal.
///
/// Workers may submit proposals but must not apply them. Reconnect replay is
/// keyed by [idempotencyKey]; a second delivery of the same key is a no-op
/// once the first delivery has been recorded.
final class EditProposal {
  EditProposal({
    required this.proposalId,
    required this.idempotencyKey,
    required this.actorDeviceId,
    required this.actorKind,
    required this.baseRevision,
    required this.clock,
    required this.intent,
    this.parentProposalId,
    DateTime? submittedAt,
  }) : submittedAt = submittedAt ?? DateTime.utc(2026, 1, 1) {
    requireId(proposalId);
    requireId(idempotencyKey);
    requireId(actorDeviceId);
    if (parentProposalId != null) requireId(parentProposalId!);
    if (baseRevision.isNegative) {
      throw const StudioException('INVALID_REVISION');
    }
    if (actorKind == CollabActorKind.worker &&
        intent is ApplyOperationIntent &&
        (intent as ApplyOperationIntent).writeSet.any(
          (t) => t.kind == CollabTargetKind.document,
        )) {
      // Workers may still *propose*; apply is refused later. Envelope is legal.
    }
  }

  final String proposalId;
  final String idempotencyKey;
  final String actorDeviceId;
  final CollabActorKind actorKind;
  final BigInt baseRevision;
  final LogicalClock clock;
  final CollabIntent intent;
  final String? parentProposalId;
  final DateTime submittedAt;

  List<CollabTarget> get writeSet => intent.writeSet;
  List<CollabTarget> get readSet => intent.readSet;

  EditProposal rebased({
    required String proposalId,
    required String idempotencyKey,
    required BigInt baseRevision,
    required LogicalClock clock,
  }) => EditProposal(
    proposalId: proposalId,
    idempotencyKey: idempotencyKey,
    actorDeviceId: actorDeviceId,
    actorKind: actorKind,
    baseRevision: baseRevision,
    clock: clock,
    intent: intent,
    parentProposalId: this.proposalId,
    submittedAt: submittedAt,
  );

  Map<String, Object?> toJson() => {
    'proposalId': proposalId,
    'idempotencyKey': idempotencyKey,
    'actorDeviceId': actorDeviceId,
    'actorKind': actorKind.name,
    'baseRevision': baseRevision.toString(),
    'clock': clock.toJson(),
    'intent': intent.toJson(),
    if (parentProposalId != null) 'parentProposalId': parentProposalId,
    'submittedAt': submittedAt.toIso8601String(),
  };

  static EditProposal fromJson(Map<String, dynamic> json) {
    return EditProposal(
      proposalId: json['proposalId'] as String,
      idempotencyKey: json['idempotencyKey'] as String,
      actorDeviceId: json['actorDeviceId'] as String,
      actorKind: CollabActorKind.values.byName(
        json['actorKind'] as String? ?? 'editor',
      ),
      baseRevision: BigInt.parse(json['baseRevision'] as String? ?? '0'),
      clock: LogicalClock.fromJson(
        Map<String, dynamic>.from(json['clock'] as Map),
      ),
      intent: collabIntentFromJson(
        Map<String, dynamic>.from(json['intent'] as Map),
      ),
      parentProposalId: json['parentProposalId'] as String?,
      submittedAt: json['submittedAt'] is String
          ? DateTime.parse(json['submittedAt'] as String)
          : null,
    );
  }
}
