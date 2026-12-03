/// Shared enumerations for cross-device job handoff and journals.
/// Web-safe: this library does not import the dart IO library.
library;

/// Long-running AI inference and render-export jobs that can be
/// checkpointed and handed off across devices in the same session.
enum HandoffJobKind {
  asr,
  portraitMatting,
  audioDenoise,
  translation,
  renderExport,
}

extension HandoffJobKindWire on HandoffJobKind {
  String get wireCode => name;

  static HandoffJobKind fromWire(String code) {
    for (final value in HandoffJobKind.values) {
      if (value.name == code || value.wireCode == code) {
        return value;
      }
    }
    throw FormatException('Unknown HandoffJobKind: $code');
  }
}

/// Lifecycle of one [JobCheckpointSnapshot].
enum HandoffJobStatus {
  queued,
  running,
  paused,
  handoffPending,
  completed,
  failed,
  canceled,
}

extension HandoffJobStatusWire on HandoffJobStatus {
  String get wireCode => name;

  static HandoffJobStatus fromWire(String code) {
    for (final value in HandoffJobStatus.values) {
      if (value.name == code || value.wireCode == code) {
        return value;
      }
    }
    throw FormatException('Unknown HandoffJobStatus: $code');
  }

  bool get isTerminal =>
      this == HandoffJobStatus.completed ||
      this == HandoffJobStatus.failed ||
      this == HandoffJobStatus.canceled;

  bool get isCompleted => this == HandoffJobStatus.completed;
}

/// Lifecycle of one job chunk / stage shard.
enum HandoffChunkStatus {
  pending,
  running,
  completed,
  failed,
  quarantined,
  canceled,
}

extension HandoffChunkStatusWire on HandoffChunkStatus {
  String get wireCode => name;

  static HandoffChunkStatus fromWire(String code) {
    for (final value in HandoffChunkStatus.values) {
      if (value.name == code || value.wireCode == code) {
        return value;
      }
    }
    throw FormatException('Unknown HandoffChunkStatus: $code');
  }
}

/// Journal operation recorded for a job.
enum HandoffJournalOp {
  jobStarted,
  progressReported,
  chunkVerified,
  chunkRejected,
  leaseTransferred,
  waitingForPeer,
  jobPaused,
  jobCompleted,
  jobFailed,
  jobCanceled,
  journalMerged,
}

extension HandoffJournalOpWire on HandoffJournalOp {
  String get wireCode => name;

  static HandoffJournalOp fromWire(String code) {
    for (final value in HandoffJournalOp.values) {
      if (value.name == code || value.wireCode == code) {
        return value;
      }
    }
    throw FormatException('Unknown HandoffJournalOp: $code');
  }
}

/// Deterministic outcome of applying one journal event.
enum HandoffJournalResolution { accepted, ignoredDuplicate, resolvedConflict }

extension HandoffJournalResolutionWire on HandoffJournalResolution {
  String get wireCode => name;

  static HandoffJournalResolution fromWire(String code) {
    for (final value in HandoffJournalResolution.values) {
      if (value.name == code || value.wireCode == code) {
        return value;
      }
    }
    throw FormatException('Unknown HandoffJournalResolution: $code');
  }
}

/// Stable machine codes used by the handoff coordinator.
enum HandoffErrorCode {
  none,
  fencedStaleOwner,
  leaseExpired,
  peerOffline,
  peerHeartbeatTimeout,
  noEligiblePeer,
  sha256Mismatch,
  invalidSha256,
  jobNotFound,
  jobAlreadyTerminal,
  invalidArgument,
  canceled,
  requestConflict,
  chunkNotFound,
}

extension HandoffErrorCodeWire on HandoffErrorCode {
  String get wireCode => switch (this) {
    HandoffErrorCode.none => 'NONE',
    HandoffErrorCode.fencedStaleOwner => 'FENCED_STALE_OWNER',
    HandoffErrorCode.leaseExpired => 'LEASE_EXPIRED',
    HandoffErrorCode.peerOffline => 'PEER_OFFLINE',
    HandoffErrorCode.peerHeartbeatTimeout => 'PEER_HEARTBEAT_TIMEOUT',
    HandoffErrorCode.noEligiblePeer => 'NO_ELIGIBLE_PEER',
    HandoffErrorCode.sha256Mismatch => 'SHA256_MISMATCH',
    HandoffErrorCode.invalidSha256 => 'INVALID_SHA256',
    HandoffErrorCode.jobNotFound => 'JOB_NOT_FOUND',
    HandoffErrorCode.jobAlreadyTerminal => 'JOB_ALREADY_TERMINAL',
    HandoffErrorCode.invalidArgument => 'INVALID_ARGUMENT',
    HandoffErrorCode.canceled => 'CANCELED',
    HandoffErrorCode.requestConflict => 'REQUEST_CONFLICT',
    HandoffErrorCode.chunkNotFound => 'CHUNK_NOT_FOUND',
  };

  static HandoffErrorCode fromWire(String code) {
    for (final value in HandoffErrorCode.values) {
      if (value.wireCode == code || value.name == code) {
        return value;
      }
    }
    throw FormatException('Unknown HandoffErrorCode: $code');
  }
}
