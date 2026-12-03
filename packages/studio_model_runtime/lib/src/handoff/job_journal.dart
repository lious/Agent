/// Idempotent cross-device job journal with deterministic conflict rules.
/// Web-safe: this library does not import the dart IO library.
library;

import 'dart:convert';

import '../canonical_json.dart';
import 'handoff_enums.dart';
import 'handoff_json.dart';
import 'job_checkpoint.dart';

/// One durable, idempotent journal event for a job.
final class HandoffJournalEvent {
  HandoffJournalEvent({
    required this.eventId,
    required this.jobId,
    required this.version,
    required this.leaseEpoch,
    required this.op,
    required this.emittedByPeerId,
    required DateTime emittedAt,
    required this.snapshot,
    this.chunk,
    this.reasonZh = '',
    this.reasonEn = '',
  }) : emittedAt = emittedAt.toUtc() {
    if (eventId.trim().isEmpty) {
      throw ArgumentError('eventId must not be empty.');
    }
    if (jobId.trim().isEmpty) {
      throw ArgumentError('jobId must not be empty.');
    }
    if (version < 0) {
      throw ArgumentError('version must be non-negative.');
    }
    if (leaseEpoch < 0) {
      throw ArgumentError('leaseEpoch must be non-negative.');
    }
    if (emittedByPeerId.trim().isEmpty) {
      throw ArgumentError('emittedByPeerId must not be empty.');
    }
    if (snapshot.jobId != jobId) {
      throw ArgumentError(
        'Journal event jobId "$jobId" does not match snapshot jobId '
        '"${snapshot.jobId}".',
      );
    }
    if (snapshot.version != version) {
      throw ArgumentError(
        'Journal event version $version does not match snapshot version '
        '${snapshot.version}.',
      );
    }
    if (snapshot.leaseEpoch != leaseEpoch) {
      throw ArgumentError(
        'Journal event leaseEpoch $leaseEpoch does not match snapshot '
        'leaseEpoch ${snapshot.leaseEpoch}.',
      );
    }
  }

  final String eventId;
  final String jobId;
  final int version;
  final int leaseEpoch;
  final HandoffJournalOp op;
  final String emittedByPeerId;
  final DateTime emittedAt;
  final JobCheckpointSnapshot snapshot;
  final HandoffChunkSnapshot? chunk;
  final String reasonZh;
  final String reasonEn;

  Map<String, Object?> toJson() => {
    'chunk': chunk?.toJson(),
    'emittedAt': emittedAt.toUtc().toIso8601String(),
    'emittedByPeerId': emittedByPeerId,
    'eventId': eventId,
    'jobId': jobId,
    'leaseEpoch': leaseEpoch,
    'op': op.wireCode,
    'reasonEn': reasonEn,
    'reasonZh': reasonZh,
    'snapshot': snapshot.toJson(),
    'version': version,
  };

  factory HandoffJournalEvent.fromJson(Map<String, Object?> json) {
    final chunkRaw = readOptionalObject(json, 'chunk');
    return HandoffJournalEvent(
      eventId: readString(json, 'eventId'),
      jobId: readString(json, 'jobId'),
      version: readInt(json, 'version'),
      leaseEpoch: readInt(json, 'leaseEpoch'),
      op: HandoffJournalOpWire.fromWire(readString(json, 'op')),
      emittedByPeerId: readString(json, 'emittedByPeerId'),
      emittedAt: readDateTime(json, 'emittedAt'),
      snapshot: JobCheckpointSnapshot.fromJson(readObject(json, 'snapshot')),
      chunk: chunkRaw == null ? null : HandoffChunkSnapshot.fromJson(chunkRaw),
      reasonZh: readString(json, 'reasonZh', defaultValue: ''),
      reasonEn: readString(json, 'reasonEn', defaultValue: ''),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is HandoffJournalEvent &&
      other.eventId == eventId &&
      other.jobId == jobId &&
      other.version == version &&
      other.leaseEpoch == leaseEpoch &&
      other.op == op &&
      other.emittedByPeerId == emittedByPeerId &&
      other.emittedAt == emittedAt &&
      other.snapshot == snapshot &&
      other.chunk == chunk &&
      other.reasonZh == reasonZh &&
      other.reasonEn == reasonEn;

  @override
  int get hashCode => Object.hash(
    eventId,
    jobId,
    version,
    leaseEpoch,
    op,
    emittedByPeerId,
    emittedAt,
    snapshot,
    chunk,
  );
}

/// Audit record of how one event was reconciled against existing state.
final class HandoffJournalAudit {
  const HandoffJournalAudit({
    required this.eventId,
    required this.jobId,
    required this.resolution,
    required this.applied,
    required this.incomingVersion,
    required this.keptVersion,
    required this.winnerEventId,
    required this.reasonZh,
    required this.reasonEn,
  });

  final String eventId;
  final String jobId;
  final HandoffJournalResolution resolution;
  final bool applied;
  final int incomingVersion;
  final int keptVersion;
  final String winnerEventId;
  final String reasonZh;
  final String reasonEn;

  Map<String, Object?> toJson() => {
    'applied': applied,
    'eventId': eventId,
    'incomingVersion': incomingVersion,
    'jobId': jobId,
    'keptVersion': keptVersion,
    'reasonEn': reasonEn,
    'reasonZh': reasonZh,
    'resolution': resolution.wireCode,
    'winnerEventId': winnerEventId,
  };

  factory HandoffJournalAudit.fromJson(Map<String, Object?> json) {
    return HandoffJournalAudit(
      eventId: readString(json, 'eventId'),
      jobId: readString(json, 'jobId'),
      resolution: HandoffJournalResolutionWire.fromWire(
        readString(json, 'resolution'),
      ),
      applied: readBool(json, 'applied'),
      incomingVersion: readInt(json, 'incomingVersion'),
      keptVersion: readInt(json, 'keptVersion'),
      winnerEventId: readString(json, 'winnerEventId'),
      reasonZh: readString(json, 'reasonZh', defaultValue: ''),
      reasonEn: readString(json, 'reasonEn', defaultValue: ''),
    );
  }
}

/// Result of [CrossDeviceJobJournal.apply] or [CrossDeviceJobJournal.merge].
final class HandoffJournalApplyResult {
  const HandoffJournalApplyResult({
    required this.audit,
    required this.snapshot,
  });

  final HandoffJournalAudit audit;
  final JobCheckpointSnapshot? snapshot;

  HandoffJournalResolution get resolution => audit.resolution;

  bool get applied => audit.applied;
}

class _AppliedJob {
  _AppliedJob({
    required this.snapshot,
    required this.eventId,
    required this.emittedByPeerId,
  });

  JobCheckpointSnapshot snapshot;
  String eventId;
  String emittedByPeerId;
}

/// Durable log of cross-device job mutations.
///
/// Replay is idempotent: a repeated [HandoffJournalEvent.eventId] is
/// recorded as [HandoffJournalResolution.ignoredDuplicate] and never
/// regresses state. Conflicts are resolved deterministically:
/// a higher monotonic version wins; a completed job cannot be rolled
/// back by a lower version or a non-terminal event; already-verified
/// chunks stay verified; equal versions prefer completed status, then
/// a higher lease epoch, then lexicographically greater event id and
/// peer id.
final class CrossDeviceJobJournal {
  CrossDeviceJobJournal();

  final Map<String, HandoffJournalEvent> _events = {};
  final List<String> _eventOrder = [];
  final Map<String, _AppliedJob> _jobs = {};
  final List<HandoffJournalAudit> _audits = [];

  List<HandoffJournalEvent> get events => [
    for (final id in _eventOrder) _events[id]!,
  ];

  List<HandoffJournalAudit> get audits =>
      List<HandoffJournalAudit>.unmodifiable(_audits);

  List<JobCheckpointSnapshot> get snapshots {
    final ids = _jobs.keys.toList()..sort();
    return [for (final id in ids) _jobs[id]!.snapshot];
  }

  JobCheckpointSnapshot? snapshotFor(String jobId) => _jobs[jobId]?.snapshot;

  /// Apply [event] according to the conflict rules. Duplicate ids are
  /// ignored; the current snapshot is never moved backwards.
  HandoffJournalApplyResult apply(HandoffJournalEvent event) {
    final existingEvent = _events[event.eventId];
    if (existingEvent != null) {
      final current = _jobs[event.jobId];
      final audit = HandoffJournalAudit(
        eventId: event.eventId,
        jobId: event.jobId,
        resolution: HandoffJournalResolution.ignoredDuplicate,
        applied: false,
        incomingVersion: event.version,
        keptVersion: current?.snapshot.version ?? event.version,
        winnerEventId: current?.eventId ?? event.eventId,
        reasonZh: '事件「${event.eventId}」已应用过，幂等忽略，不会倒退状态。',
        reasonEn:
            'Event "${event.eventId}" was already applied; the idempotent '
            'replay is ignored and state is not rolled back.',
      );
      _audits.add(audit);
      return HandoffJournalApplyResult(
        audit: audit,
        snapshot: current?.snapshot,
      );
    }

    _events[event.eventId] = event;
    _eventOrder.add(event.eventId);

    final current = _jobs[event.jobId];
    if (current == null) {
      final merged = _stickyMerge(
        base: event.snapshot,
        incoming: event.snapshot,
      );
      _jobs[event.jobId] = _AppliedJob(
        snapshot: merged,
        eventId: event.eventId,
        emittedByPeerId: event.emittedByPeerId,
      );
      final audit = HandoffJournalAudit(
        eventId: event.eventId,
        jobId: event.jobId,
        resolution: HandoffJournalResolution.accepted,
        applied: true,
        incomingVersion: event.version,
        keptVersion: merged.version,
        winnerEventId: event.eventId,
        reasonZh: '首次接受事件「${event.eventId}」，版本 ${event.version}。',
        reasonEn:
            'Accepted event "${event.eventId}" as the first state at version '
            '${event.version}.',
      );
      _audits.add(audit);
      return HandoffJournalApplyResult(audit: audit, snapshot: merged);
    }

    final decision = _resolve(current: current, incoming: event);
    if (decision.applied) {
      final merged =
          _stickyMerge(
            base: current.snapshot,
            incoming: event.snapshot,
          ).copyWith(
            version: event.snapshot.version,
            leaseEpoch: event.snapshot.leaseEpoch,
            ownerPeerId: event.snapshot.ownerPeerId,
            status: _statusAfterMerge(
              current: current.snapshot,
              incoming: event.snapshot,
              incomingWins: true,
            ),
            updatedAt: event.snapshot.updatedAt,
            leaseExpiresAt: event.snapshot.leaseExpiresAt,
            leaseTtlMs: event.snapshot.leaseTtlMs,
            errorCode: event.snapshot.errorCode,
            reasonZh: event.snapshot.reasonZh,
            reasonEn: event.snapshot.reasonEn,
            clearOwner: event.snapshot.ownerPeerId == null,
            clearLeaseExpiry: event.snapshot.leaseExpiresAt == null,
            clearLeaseTtl: event.snapshot.leaseTtlMs == null,
          );
      current.snapshot = merged;
      current.eventId = event.eventId;
      current.emittedByPeerId = event.emittedByPeerId;
      _audits.add(decision);
      return HandoffJournalApplyResult(audit: decision, snapshot: merged);
    }

    _audits.add(decision);
    return HandoffJournalApplyResult(
      audit: decision,
      snapshot: current.snapshot,
    );
  }

  /// Apply every event from [other] (idempotent, deterministic).
  List<HandoffJournalApplyResult> merge(CrossDeviceJobJournal other) {
    return [for (final event in other.events) apply(event)];
  }

  Map<String, Object?> toJson() {
    final jobIds = _jobs.keys.toList()..sort();
    return {
      'audits': [for (final audit in _audits) audit.toJson()],
      'events': [for (final id in _eventOrder) _events[id]!.toJson()],
      'jobs': {
        for (final id in jobIds)
          id: {
            'eventId': _jobs[id]!.eventId,
            'emittedByPeerId': _jobs[id]!.emittedByPeerId,
            'snapshot': _jobs[id]!.snapshot.toJson(),
          },
      },
    };
  }

  String toCanonicalJson() => canonicalJson(toJson());

  factory CrossDeviceJobJournal.fromJson(Map<String, Object?> json) {
    final journal = CrossDeviceJobJournal();
    final eventsRaw = readList(json, 'events');
    for (final item in eventsRaw) {
      if (item is! Map) {
        throw const FormatException('Each journal event must be an object.');
      }
      journal.apply(
        HandoffJournalEvent.fromJson(Map<String, Object?>.from(item)),
      );
    }
    // Audits are reconstructed by replay so the conflict outcomes stay
    // consistent with the event list. A provided audits array is accepted
    // only as a length hint and is otherwise ignored.
    return journal;
  }

  factory CrossDeviceJobJournal.fromCanonicalJson(String source) {
    Object? decoded;
    try {
      decoded = jsonDecode(source);
    } on FormatException catch (error) {
      throw FormatException('Corrupt journal JSON: ${error.message}');
    }
    if (decoded is! Map) {
      throw const FormatException('Journal JSON must be an object.');
    }
    try {
      return CrossDeviceJobJournal.fromJson(Map<String, Object?>.from(decoded));
    } on FormatException catch (error) {
      throw FormatException('Corrupt journal JSON: ${error.message}');
    } on ArgumentError catch (error) {
      throw FormatException('Corrupt journal JSON: $error');
    }
  }
}

HandoffJournalAudit _resolve({
  required _AppliedJob current,
  required HandoffJournalEvent incoming,
}) {
  final currentSnap = current.snapshot;
  final incomingSnap = incoming.snapshot;

  if (incoming.version > currentSnap.version) {
    if (currentSnap.isCompleted && !incomingSnap.isCompleted) {
      return HandoffJournalAudit(
        eventId: incoming.eventId,
        jobId: incoming.jobId,
        resolution: HandoffJournalResolution.resolvedConflict,
        applied: false,
        incomingVersion: incoming.version,
        keptVersion: currentSnap.version,
        winnerEventId: current.eventId,
        reasonZh:
            '任务已处于已完成态，拒绝用更高版本 ${incoming.version} 的非完成态事件「${incoming.eventId}」回退。',
        reasonEn:
            'The job is already completed; a higher-version non-completed '
            'event "${incoming.eventId}" cannot roll it back.',
      );
    }
    return HandoffJournalAudit(
      eventId: incoming.eventId,
      jobId: incoming.jobId,
      resolution: incomingSnap.isCompleted && !currentSnap.isCompleted
          ? HandoffJournalResolution.resolvedConflict
          : HandoffJournalResolution.accepted,
      applied: true,
      incomingVersion: incoming.version,
      keptVersion: incoming.version,
      winnerEventId: incoming.eventId,
      reasonZh: currentSnap.isCompleted
          ? '在已完成态上接受更高版本 ${incoming.version} 的完成态更新，已校验分片保持完成。'
          : '接受更高单调版本 ${incoming.version}（事件「${incoming.eventId}」）。',
      reasonEn: currentSnap.isCompleted
          ? 'Accepted a higher-version completed update; verified chunks stay complete.'
          : 'Accepted the higher monotonic version ${incoming.version} '
                '(event "${incoming.eventId}").',
    );
  }

  if (incoming.version < currentSnap.version) {
    return HandoffJournalAudit(
      eventId: incoming.eventId,
      jobId: incoming.jobId,
      resolution: HandoffJournalResolution.resolvedConflict,
      applied: false,
      incomingVersion: incoming.version,
      keptVersion: currentSnap.version,
      winnerEventId: current.eventId,
      reasonZh:
          '已保留更高单调版本 ${currentSnap.version}，忽略较低版本 ${incoming.version} 的事件「${incoming.eventId}」，不会倒退状态。',
      reasonEn:
          'Kept the higher monotonic version ${currentSnap.version} and '
          'ignored lower-version event "${incoming.eventId}"; state is not '
          'rolled back.',
    );
  }

  // Same version: completed > higher leaseEpoch > eventId > peerId.
  final incomingRank = _tieRank(
    snapshot: incomingSnap,
    eventId: incoming.eventId,
    peerId: incoming.emittedByPeerId,
  );
  final currentRank = _tieRank(
    snapshot: currentSnap,
    eventId: current.eventId,
    peerId: current.emittedByPeerId,
  );
  final incomingWins = _compareRank(incomingRank, currentRank) > 0;
  if (currentSnap.isCompleted && !incomingSnap.isCompleted) {
    return HandoffJournalAudit(
      eventId: incoming.eventId,
      jobId: incoming.jobId,
      resolution: HandoffJournalResolution.resolvedConflict,
      applied: false,
      incomingVersion: incoming.version,
      keptVersion: currentSnap.version,
      winnerEventId: current.eventId,
      reasonZh: '同版本冲突中已完成态优先，忽略非终态事件「${incoming.eventId}」。',
      reasonEn:
          'Completed state wins the same-version conflict; non-terminal '
          'event "${incoming.eventId}" is ignored.',
    );
  }
  if (incomingWins) {
    return HandoffJournalAudit(
      eventId: incoming.eventId,
      jobId: incoming.jobId,
      resolution: HandoffJournalResolution.resolvedConflict,
      applied: true,
      incomingVersion: incoming.version,
      keptVersion: incoming.version,
      winnerEventId: incoming.eventId,
      reasonZh: '同版本冲突已按已完成态 / 更高租约代次 / 事件与节点序，接受事件「${incoming.eventId}」。',
      reasonEn:
          'Same-version conflict resolved by completed status, higher lease '
          'epoch, then event/peer order; accepted event "${incoming.eventId}".',
    );
  }
  return HandoffJournalAudit(
    eventId: incoming.eventId,
    jobId: incoming.jobId,
    resolution: HandoffJournalResolution.resolvedConflict,
    applied: false,
    incomingVersion: incoming.version,
    keptVersion: currentSnap.version,
    winnerEventId: current.eventId,
    reasonZh: '同版本冲突已按已完成态 / 更高租约代次 / 事件与节点序，保留事件「${current.eventId}」。',
    reasonEn:
        'Same-version conflict resolved by completed status, higher lease '
        'epoch, then event/peer order; kept event "${current.eventId}".',
  );
}

List<String> _tieRank({
  required JobCheckpointSnapshot snapshot,
  required String eventId,
  required String peerId,
}) {
  return [
    snapshot.isCompleted ? '1' : '0',
    snapshot.leaseEpoch.toString().padLeft(16, '0'),
    eventId,
    peerId,
  ];
}

int _compareRank(List<String> a, List<String> b) {
  for (var i = 0; i < a.length; i++) {
    final cmp = a[i].compareTo(b[i]);
    if (cmp != 0) return cmp;
  }
  return 0;
}

JobCheckpointSnapshot _stickyMerge({
  required JobCheckpointSnapshot base,
  required JobCheckpointSnapshot incoming,
}) {
  final byId = {for (final chunk in base.chunks) chunk.chunkId: chunk};
  final merged = <HandoffChunkSnapshot>[];
  final seen = <String>{};
  for (final chunk in incoming.chunks) {
    seen.add(chunk.chunkId);
    final previous = byId[chunk.chunkId];
    if (previous != null &&
        previous.isVerifiedComplete &&
        !chunk.isVerifiedComplete) {
      merged.add(previous);
    } else {
      merged.add(chunk);
    }
  }
  for (final chunk in base.chunks) {
    if (!seen.contains(chunk.chunkId) && chunk.isVerifiedComplete) {
      merged.add(chunk);
    }
  }
  return incoming.copyWith(chunks: merged);
}

HandoffJobStatus _statusAfterMerge({
  required JobCheckpointSnapshot current,
  required JobCheckpointSnapshot incoming,
  required bool incomingWins,
}) {
  if (current.isCompleted) return HandoffJobStatus.completed;
  return incomingWins ? incoming.status : current.status;
}
