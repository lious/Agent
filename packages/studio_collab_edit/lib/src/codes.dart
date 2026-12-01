/// Official XD-008 collaboration error and audit codes.
///
/// These complement I-005 admission codes (`REVISION_CONFLICT`,
/// `READSET_STALE`, `FIELD_LOCKED`) and never claim last-writer-wins or
/// CRDT convergence.
library;

const revisionConflict = 'REVISION_CONFLICT';
const readSetStale = 'READSET_STALE';
const fieldLocked = 'FIELD_LOCKED';
const targetOverlap = 'TARGET_OVERLAP';
const rangeOverlap = 'RANGE_OVERLAP';
const workerDirectEditForbidden = 'WORKER_DIRECT_EDIT_FORBIDDEN';
const writerLeaseRequired = 'WRITER_LEASE_REQUIRED';
const writerLeaseHeld = 'WRITER_LEASE_HELD';
const proposalAlreadyApplied = 'PROPOSAL_ALREADY_APPLIED';
const proposalNotFound = 'PROPOSAL_NOT_FOUND';
const idempotencyKeyReused = 'IDEMPOTENCY_KEY_REUSED';
const manualMergeRequired = 'MANUAL_MERGE_REQUIRED';
const lwwForbidden = 'LWW_FORBIDDEN';
const crdtForbidden = 'CRDT_FORBIDDEN';
const conflictUnresolved = 'CONFLICT_UNRESOLVED';
