/// Same-session peer-to-local compute failover and session recovery runner
/// over [ComputeLiveEventEmitter] and [ComputeScheduleLiveBridge].
///
/// Direct RTC candidates remain unavailable under hosted network policy
/// (`directRtcAvailable == false` invariant) and are never retried or bypassed.
/// Policy violations (`DIRECT_RTC_POLICY_DISABLED`) and invalid arguments
/// (`INVALID_ARGUMENT`) always fail closed without silent local fallback.
library;

import 'dart:async';
import 'dart:io';

import 'package:studio_store/studio_store.dart';

import 'compute_session.dart';
import 'studio_peer_io.dart';

/// Immutable ranked peer candidate for multi-peer same-session failover.
final class ComputePeerFailoverCandidate {
  const ComputePeerFailoverCandidate({
    required this.peerId,
    required this.client,
    required this.invite,
    this.operationId,
  });

  final String peerId;
  final PeerTlsClient client;
  final Map<String, dynamic> invite;
  final String? operationId;
}

/// Immutable per-peer attempt record emitted in deterministic dispatch order.
final class ComputePeerFailoverAttempt {
  const ComputePeerFailoverAttempt({
    required this.peerId,
    required this.operationId,
    required this.succeeded,
    this.failureCode,
    this.failureMessage,
  });

  final String peerId;
  final String operationId;
  final bool succeeded;
  final String? failureCode;
  final String? failureMessage;

  Map<String, Object?> toJson() => <String, Object?>{
    'peerId': peerId,
    'operationId': operationId,
    'succeeded': succeeded,
    'failureCode': failureCode,
    'failureMessage': failureMessage,
  };
}

/// Immutable chunk input for same-session multi-chunk compute batch scheduling.
final class ComputeBatchChunkInput {
  const ComputeBatchChunkInput({
    required this.chunkId,
    required this.nodeId,
    this.operationIdOverride,
  });

  final String chunkId;
  final String nodeId;
  final String? operationIdOverride;
}

/// Immutable per-chunk execution and failover outcome in a multi-chunk batch.
final class ComputeChunkFailoverOutcome {
  const ComputeChunkFailoverOutcome({
    required this.chunkIndex,
    required this.chunkId,
    required this.nodeId,
    required this.succeeded,
    this.outcome,
    this.errorCode,
    this.errorMessage,
    this.skippedOfflinePeerIds = const <String>[],
  });

  final int chunkIndex;
  final String chunkId;
  final String nodeId;
  final bool succeeded;
  final ComputeFailoverOutcome? outcome;
  final String? errorCode;
  final String? errorMessage;
  final List<String> skippedOfflinePeerIds;

  Map<String, Object?> toJson() => <String, Object?>{
    'chunkIndex': chunkIndex,
    'chunkId': chunkId,
    'nodeId': nodeId,
    'succeeded': succeeded,
    'outcome': outcome?.toJson(),
    'errorCode': errorCode,
    'errorMessage': errorMessage,
    'skippedOfflinePeerIds': skippedOfflinePeerIds,
  };
}

/// Immutable aggregate audit summary of a same-session multi-chunk batch
/// scheduled across multiple peers with offline-peer skipping and failover.
final class ComputeBatchFailoverOutcome {
  const ComputeBatchFailoverOutcome({
    required this.batchOperationId,
    required this.allSucceeded,
    required this.totalChunks,
    required this.succeededChunkCount,
    required this.failedChunkCount,
    required this.remoteChunkCount,
    required this.localFallbackChunkCount,
    required this.peerDistribution,
    required this.offlinePeerIds,
    required this.chunkOutcomes,
    required this.snapshot,
    this.abortedErrorCode,
    this.abortedErrorMessage,
  }) : directRtcAvailable = false;

  final String batchOperationId;
  final bool allSucceeded;
  final int totalChunks;
  final int succeededChunkCount;
  final int failedChunkCount;
  final int remoteChunkCount;
  final int localFallbackChunkCount;
  final Map<String, int> peerDistribution;
  final List<String> offlinePeerIds;
  final List<ComputeChunkFailoverOutcome> chunkOutcomes;
  final ComputeLiveScheduleSnapshot snapshot;
  final String? abortedErrorCode;
  final String? abortedErrorMessage;

  /// Always `false`: direct RTC candidates remain unavailable under hosted policy.
  final bool directRtcAvailable;

  Map<String, Object?> toJson() => <String, Object?>{
    'batchOperationId': batchOperationId,
    'allSucceeded': allSucceeded,
    'totalChunks': totalChunks,
    'succeededChunkCount': succeededChunkCount,
    'failedChunkCount': failedChunkCount,
    'remoteChunkCount': remoteChunkCount,
    'localFallbackChunkCount': localFallbackChunkCount,
    'peerDistribution': peerDistribution,
    'offlinePeerIds': offlinePeerIds,
    'chunkOutcomes': [for (final c in chunkOutcomes) c.toJson()],
    'abortedErrorCode': abortedErrorCode,
    'abortedErrorMessage': abortedErrorMessage,
    'directRtcAvailable': directRtcAvailable,
    'snapshot': snapshot.toJson(),
  };
}

/// Immutable outcome of a same-session peer compute dispatch with optional
/// automatic local fallback.
final class ComputeFailoverOutcome {
  const ComputeFailoverOutcome({
    required this.nodeId,
    required this.digest,
    required this.executedOnPeer,
    required this.fellBackToLocal,
    required this.snapshot,
    this.attemptedPeerId,
    this.succeededPeerId,
    this.peerFailureCode,
    this.peerFailureMessage,
    this.attempts = const <ComputePeerFailoverAttempt>[],
  });

  final String nodeId;
  final String digest;
  final bool executedOnPeer;
  final bool fellBackToLocal;
  final String? attemptedPeerId;
  final String? succeededPeerId;
  final String? peerFailureCode;
  final String? peerFailureMessage;
  final List<ComputePeerFailoverAttempt> attempts;
  final ComputeLiveScheduleSnapshot snapshot;

  Map<String, Object?> toJson() => <String, Object?>{
    'nodeId': nodeId,
    'digest': digest,
    'executedOnPeer': executedOnPeer,
    'fellBackToLocal': fellBackToLocal,
    'attemptedPeerId': attemptedPeerId,
    'succeededPeerId': succeededPeerId,
    'peerFailureCode': peerFailureCode,
    'peerFailureMessage': peerFailureMessage,
    'attempts': attempts.map((a) => a.toJson()).toList(growable: false),
    'directRtcAvailable': false,
    'snapshot': snapshot.toJson(),
  };
}

/// Composes [ComputeLiveEventEmitter] to provide same-session peer transport
/// failover to local execution and crash-recovery rebinding onto `liveEvents`.

/// Weighted peer candidate for [ComputeLiveFailoverRunner.runResumableWeightedBatch].
final class ComputeWeightedPeerCandidate {
  const ComputeWeightedPeerCandidate({
    required this.candidate,
    this.weight = 1,
  });

  final ComputePeerFailoverCandidate candidate;
  final int weight;
}

/// Zero-wall-clock synchronous cancellation token for multi-chunk batch compute.
final class ComputeBatchCancellationToken {
  bool _cancelled = false;
  String? _reason;

  bool get isCancelled => _cancelled;
  String? get reason => _reason;

  void cancel({String? reason}) {
    if (_cancelled) {
      return;
    }
    _cancelled = true;
    final trimmed = reason?.trim();
    _reason = (trimmed != null && trimmed.isNotEmpty) ? trimmed : null;
  }
}

/// Deterministic checkpoint capturing completed chunks and offline peers for resume.
final class ComputeBatchCheckpoint {
  const ComputeBatchCheckpoint({
    required this.batchOperationId,
    required this.completedChunkIds,
    required this.completedPeerByChunkId,
    this.completedNodeByChunkId = const <String, String>{},
    required this.offlinePeerIds,
  });

  static const int schemaVersion = 1;

  final String batchOperationId;
  final List<String> completedChunkIds;
  final Map<String, String> completedPeerByChunkId;
  final Map<String, String> completedNodeByChunkId;
  final List<String> offlinePeerIds;

  Map<String, Object?> toJson() => <String, Object?>{
    'schemaVersion': schemaVersion,
    'batchOperationId': batchOperationId,
    'completedChunkIds': List<String>.from(completedChunkIds),
    'completedPeerByChunkId': Map<String, String>.from(completedPeerByChunkId),
    if (completedNodeByChunkId.isNotEmpty)
      'completedNodeByChunkId': Map<String, String>.from(
        completedNodeByChunkId,
      ),
    'offlinePeerIds': List<String>.from(offlinePeerIds),
  };

  /// Fail-closed parser: returns `null` on any unsupported schema version,
  /// missing field, or invalid element type.
  static ComputeBatchCheckpoint? tryFromJson(Map<String, Object?> json) {
    final version = json['schemaVersion'];
    if (version is! int || version != schemaVersion) {
      return null;
    }
    final rawBatchOpId = json['batchOperationId'];
    if (rawBatchOpId is! String || rawBatchOpId.trim().isEmpty) {
      return null;
    }
    final rawCompleted = json['completedChunkIds'];
    if (rawCompleted is! List) {
      return null;
    }
    final completedIds = <String>[];
    final seenCompleted = <String>{};
    for (final item in rawCompleted) {
      if (item is! String || item.trim().isEmpty) {
        return null;
      }
      final trimmed = item.trim();
      if (seenCompleted.add(trimmed)) {
        completedIds.add(trimmed);
      }
    }
    final rawPeerMap = json['completedPeerByChunkId'];
    if (rawPeerMap is! Map) {
      return null;
    }
    final peerByChunk = <String, String>{};
    for (final entry in rawPeerMap.entries) {
      if (entry.key is! String || entry.value is! String) {
        return null;
      }
      final k = (entry.key as String).trim();
      final v = (entry.value as String).trim();
      if (k.isEmpty || v.isEmpty) {
        return null;
      }
      peerByChunk[k] = v;
    }
    final rawOffline = json['offlinePeerIds'];
    if (rawOffline is! List) {
      return null;
    }
    final offlineIds = <String>[];
    final seenOffline = <String>{};
    for (final item in rawOffline) {
      if (item is! String || item.trim().isEmpty) {
        return null;
      }
      final trimmed = item.trim();
      if (seenOffline.add(trimmed)) {
        offlineIds.add(trimmed);
      }
    }
    final nodeByChunk = <String, String>{};
    final rawNodeMap = json['completedNodeByChunkId'];
    if (rawNodeMap != null) {
      if (rawNodeMap is! Map) {
        return null;
      }
      for (final entry in rawNodeMap.entries) {
        if (entry.key is! String || entry.value is! String) {
          return null;
        }
        final k = (entry.key as String).trim();
        final v = (entry.value as String).trim();
        if (k.isEmpty || v.isEmpty) {
          return null;
        }
        nodeByChunk[k] = v;
      }
    }
    return ComputeBatchCheckpoint(
      batchOperationId: rawBatchOpId.trim(),
      completedChunkIds: List<String>.unmodifiable(completedIds),
      completedPeerByChunkId: Map<String, String>.unmodifiable(peerByChunk),
      completedNodeByChunkId: Map<String, String>.unmodifiable(nodeByChunk),
      offlinePeerIds: List<String>.unmodifiable(offlineIds),
    );
  }
}

/// Aggregated result of [ComputeLiveFailoverRunner.runResumableWeightedBatch].
final class ComputeResumableBatchOutcome {
  const ComputeResumableBatchOutcome({
    required this.batchOperationId,
    required this.allSucceeded,
    required this.cancelled,
    required this.totalChunks,
    required this.succeededChunkCount,
    required this.failedChunkCount,
    required this.remoteChunkCount,
    required this.localFallbackChunkCount,
    required this.resumedSkippedChunkCount,
    required this.cancelledChunkCount,
    required this.peerDistribution,
    required this.offlinePeerIds,
    required this.chunkOutcomes,
    required this.checkpoint,
    required this.snapshot,
    this.cancellationReason,
    this.abortedErrorCode,
    this.abortedErrorMessage,
  });

  final String batchOperationId;
  final bool allSucceeded;
  final bool cancelled;
  final String? cancellationReason;
  final int totalChunks;
  final int succeededChunkCount;
  final int failedChunkCount;
  final int remoteChunkCount;
  final int localFallbackChunkCount;
  final int resumedSkippedChunkCount;
  final int cancelledChunkCount;
  final Map<String, int> peerDistribution;
  final List<String> offlinePeerIds;
  final List<ComputeChunkFailoverOutcome> chunkOutcomes;
  final ComputeBatchCheckpoint checkpoint;
  final ComputeLiveScheduleSnapshot snapshot;
  final String? abortedErrorCode;
  final String? abortedErrorMessage;
}

/// Deterministic logical-tick circuit breaker state for a compute peer (Slice X40).
enum ComputePeerCircuitState { closed, open, halfOpen }

/// Zero-wall-clock, logical-tick circuit breaker for peer compute dispatch (Slice X40).
///
/// Tracks consecutive failures per peer and transitions deterministically:
/// `closed -> open -> halfOpen -> closed` based solely on [advanceTick] calls.
class ComputePeerCircuitBreaker {
  ComputePeerCircuitBreaker({
    this.failureThreshold = 1,
    this.cooldownDispatches = 2,
  }) {
    if (failureThreshold < 1) {
      throw const StudioException(
        'INVALID_ARGUMENT',
        'failureThreshold must be >= 1.',
      );
    }
    if (cooldownDispatches < 1) {
      throw const StudioException(
        'INVALID_ARGUMENT',
        'cooldownDispatches must be >= 1.',
      );
    }
  }

  final int failureThreshold;
  final int cooldownDispatches;

  int _currentTick = 0;
  final Map<String, int> _consecutiveFailures = <String, int>{};
  final Map<String, int> _openedAtTick = <String, int>{};
  final Map<String, int> _epochs = <String, int>{};
  final Set<String> _halfOpenProbesInFlight = <String>{};
  final List<String> _knownPeers = <String>[];
  final Set<String> _knownPeerSet = <String>{};
  final List<String> _recoveredPeers = <String>[];
  final Set<String> _recoveredPeerSet = <String>{};

  void _trackPeer(String peerId) {
    if (_knownPeerSet.add(peerId)) {
      _knownPeers.add(peerId);
    }
  }

  /// Monotonic circuit generation for [peerId]; increments each time the
  /// circuit opens so stale in-flight outcomes cannot overwrite a newer state.
  int epochFor(String peerId) => _epochs[peerId] ?? 0;

  /// Current deterministic state for [peerId].
  ComputePeerCircuitState stateFor(String peerId) {
    final openedAt = _openedAtTick[peerId];
    if (openedAt == null) {
      return ComputePeerCircuitState.closed;
    }
    if (_currentTick - openedAt >= cooldownDispatches) {
      return ComputePeerCircuitState.halfOpen;
    }
    return ComputePeerCircuitState.open;
  }

  /// Whether [peerId] may currently receive a dispatch (`closed`, or
  /// `halfOpen` with no concurrent probe already in flight).
  bool isDispatchable(String peerId) {
    final state = stateFor(peerId);
    if (state == ComputePeerCircuitState.open) {
      return false;
    }
    if (state == ComputePeerCircuitState.halfOpen) {
      return !_halfOpenProbesInFlight.contains(peerId);
    }
    return true;
  }

  /// Atomically reserves a dispatch token (returning the peer's current epoch)
  /// or `null` if the peer is `open` or already has a `halfOpen` probe in flight.
  int? tryAcquireDispatch(String peerId) {
    _trackPeer(peerId);
    final state = stateFor(peerId);
    if (state == ComputePeerCircuitState.open) {
      return null;
    }
    if (state == ComputePeerCircuitState.halfOpen) {
      if (!_halfOpenProbesInFlight.add(peerId)) {
        return null;
      }
    }
    return epochFor(peerId);
  }

  /// Releases an unconsumed `halfOpen` probe reservation for [peerId].
  void releaseDispatch(String peerId) {
    _halfOpenProbesInFlight.remove(peerId);
  }

  /// Advances the logical dispatch clock by one step.
  void advanceTick() {
    _currentTick++;
  }

  /// Records a successful remote execution on [peerId].
  ///
  /// When [expectedEpoch] is provided and does not match the peer's current
  /// epoch, the stale result is ignored so an older in-flight success cannot
  /// reopen/close a circuit that has since transitioned to `open`.
  void recordSuccess(String peerId, {int? expectedEpoch}) {
    _trackPeer(peerId);
    if (expectedEpoch != null && expectedEpoch != epochFor(peerId)) {
      return;
    }
    final state = stateFor(peerId);
    if (state == ComputePeerCircuitState.open) {
      return;
    }
    final wasHalfOpen = state == ComputePeerCircuitState.halfOpen;
    _halfOpenProbesInFlight.remove(peerId);
    _consecutiveFailures.remove(peerId);
    _openedAtTick.remove(peerId);
    if (wasHalfOpen && _recoveredPeerSet.add(peerId)) {
      _recoveredPeers.add(peerId);
    }
  }

  /// Records a failed remote execution attempt on [peerId].
  ///
  /// Stale failures whose [expectedEpoch] no longer matches are ignored.
  void recordFailure(String peerId, {int? expectedEpoch}) {
    _trackPeer(peerId);
    if (expectedEpoch != null && expectedEpoch != epochFor(peerId)) {
      return;
    }
    final wasHalfOpen = stateFor(peerId) == ComputePeerCircuitState.halfOpen;
    _halfOpenProbesInFlight.remove(peerId);
    final nextFailures = (_consecutiveFailures[peerId] ?? 0) + 1;
    _consecutiveFailures[peerId] = nextFailures;
    if (wasHalfOpen || nextFailures >= failureThreshold) {
      _openedAtTick[peerId] = _currentTick;
      _epochs[peerId] = epochFor(peerId) + 1;
    }
  }

  /// Peers whose circuits are currently [ComputePeerCircuitState.open].
  List<String> get openPeerIds => List<String>.unmodifiable(
    _knownPeers.where((p) => stateFor(p) == ComputePeerCircuitState.open),
  );

  /// Peers that successfully recovered from [ComputePeerCircuitState.halfOpen]
  /// back to [ComputePeerCircuitState.closed].
  List<String> get recoveredPeerIds =>
      List<String>.unmodifiable(_recoveredPeers);

  /// Deterministic audit snapshot mapping each peerId to its state name.
  Map<String, String> snapshotStates({
    Iterable<String> includePeers = const <String>[],
  }) {
    final result = <String, String>{};
    for (final peerId in _knownPeers) {
      result[peerId] = stateFor(peerId).name;
    }
    for (final peerId in includePeers) {
      result.putIfAbsent(peerId, () => stateFor(peerId).name);
    }
    return Map<String, String>.unmodifiable(result);
  }
}

/// Outcome of a bounded-concurrency weighted compute batch with circuit breaker
/// tracking (Slice X40).
class ComputeConcurrentBatchOutcome {
  const ComputeConcurrentBatchOutcome({
    required this.batchOperationId,
    required this.allSucceeded,
    required this.cancelled,
    this.cancellationReason,
    required this.maxConcurrency,
    required this.peakInFlight,
    required this.totalChunks,
    required this.succeededChunkCount,
    required this.failedChunkCount,
    required this.remoteChunkCount,
    required this.localFallbackChunkCount,
    required this.resumedSkippedChunkCount,
    required this.cancelledChunkCount,
    required this.peerDistribution,
    required this.offlinePeerIds,
    required this.recoveredPeerIds,
    required this.circuitStates,
    required this.chunkOutcomes,
    required this.checkpoint,
    required this.snapshot,
    this.abortedErrorCode,
    this.abortedErrorMessage,
  });

  final String batchOperationId;
  final bool allSucceeded;
  final bool cancelled;
  final String? cancellationReason;
  final int maxConcurrency;
  final int peakInFlight;
  final int totalChunks;
  final int succeededChunkCount;
  final int failedChunkCount;
  final int remoteChunkCount;
  final int localFallbackChunkCount;
  final int resumedSkippedChunkCount;
  final int cancelledChunkCount;
  final Map<String, int> peerDistribution;
  final List<String> offlinePeerIds;
  final List<String> recoveredPeerIds;
  final Map<String, String> circuitStates;
  final List<ComputeChunkFailoverOutcome> chunkOutcomes;
  final ComputeBatchCheckpoint checkpoint;
  final ComputeLiveScheduleSnapshot snapshot;
  final String? abortedErrorCode;
  final String? abortedErrorMessage;
}


/// Immutable capability and compliance profile for a peer in same-session
/// heterogeneous compute routing (Slice X41).
final class ComputePeerCapabilityProfile {
  const ComputePeerCapabilityProfile({
    required this.peerId,
    required this.capabilities,
    this.gplBlocked = false,
    this.directRtcAvailable = false,
  });

  final String peerId;
  final Set<String> capabilities;
  final bool gplBlocked;
  final bool directRtcAvailable;

  Map<String, Object?> toJson() => <String, Object?>{
    'peerId': peerId,
    'capabilities': capabilities.toList()..sort(),
    'gplBlocked': gplBlocked,
    'directRtcAvailable': directRtcAvailable,
  };
}

/// Chunk input paired with hardware/runtime capabilities required for peer dispatch.
final class ComputeCapabilityChunkInput {
  const ComputeCapabilityChunkInput({
    required this.chunk,
    this.requiredCapabilities = const <String>{},
  });

  final ComputeBatchChunkInput chunk;
  final Set<String> requiredCapabilities;
}

/// Zero-wall-clock monotonic progress telemetry snapshot for a capability-aware
/// concurrent compute batch (Slice X41).
final class ComputeBatchProgressSnapshot {
  const ComputeBatchProgressSnapshot({
    required this.batchOperationId,
    required this.sequence,
    required this.totalChunks,
    required this.completedChunks,
    required this.failedChunks,
    required this.inFlightChunks,
    required this.remoteChunks,
    required this.localFallbackChunks,
    required this.resumedSkippedChunks,
    required this.cancelledChunks,
    required this.circuitStates,
    this.directRtcAvailable = false,
  });

  final String batchOperationId;
  final int sequence;
  final int totalChunks;
  final int completedChunks;
  final int failedChunks;
  final int inFlightChunks;
  final int remoteChunks;
  final int localFallbackChunks;
  final int resumedSkippedChunks;
  final int cancelledChunks;
  final Map<String, String> circuitStates;
  final bool directRtcAvailable;

  Map<String, Object?> toJson() {
    final sortedKeys = circuitStates.keys.toList()..sort();
    return <String, Object?>{
      'batchOperationId': batchOperationId,
      'sequence': sequence,
      'totalChunks': totalChunks,
      'completedChunks': completedChunks,
      'failedChunks': failedChunks,
      'inFlightChunks': inFlightChunks,
      'remoteChunks': remoteChunks,
      'localFallbackChunks': localFallbackChunks,
      'resumedSkippedChunks': resumedSkippedChunks,
      'cancelledChunks': cancelledChunks,
      'circuitStates': <String, String>{
        for (final k in sortedKeys) k: circuitStates[k]!,
      },
      'directRtcAvailable': directRtcAvailable,
    };
  }
}

/// Immutable outcome of a capability-aware concurrent compute batch with
/// per-chunk capability filter audit and zero-wall-clock progress telemetry.
final class ComputeCapabilityBatchOutcome {
  const ComputeCapabilityBatchOutcome({
    required this.batchOperationId,
    required this.allSucceeded,
    required this.cancelled,
    required this.maxConcurrency,
    required this.peakInFlight,
    required this.totalChunks,
    required this.succeededChunkCount,
    required this.failedChunkCount,
    required this.remoteChunkCount,
    required this.localFallbackChunkCount,
    required this.resumedSkippedChunkCount,
    required this.cancelledChunkCount,
    required this.peerDistribution,
    required this.offlinePeerIds,
    required this.recoveredPeerIds,
    required this.circuitStates,
    required this.chunkOutcomes,
    required this.checkpoint,
    required this.capabilityFilteredByChunkId,
    required this.progressSnapshots,
    required this.snapshot,
    this.cancellationReason,
    this.directRtcAvailable = false,
  });

  final String batchOperationId;
  final bool allSucceeded;
  final bool cancelled;
  final String? cancellationReason;
  final int maxConcurrency;
  final int peakInFlight;
  final int totalChunks;
  final int succeededChunkCount;
  final int failedChunkCount;
  final int remoteChunkCount;
  final int localFallbackChunkCount;
  final int resumedSkippedChunkCount;
  final int cancelledChunkCount;
  final Map<String, int> peerDistribution;
  final List<String> offlinePeerIds;
  final List<String> recoveredPeerIds;
  final Map<String, String> circuitStates;
  final List<ComputeChunkFailoverOutcome> chunkOutcomes;
  final ComputeBatchCheckpoint checkpoint;
  final Map<String, List<String>> capabilityFilteredByChunkId;
  final List<ComputeBatchProgressSnapshot> progressSnapshots;
  final ComputeLiveScheduleSnapshot snapshot;
  final bool directRtcAvailable;

  Map<String, Object?> toJson() => <String, Object?>{
    'batchOperationId': batchOperationId,
    'allSucceeded': allSucceeded,
    'cancelled': cancelled,
    'cancellationReason': cancellationReason,
    'maxConcurrency': maxConcurrency,
    'peakInFlight': peakInFlight,
    'totalChunks': totalChunks,
    'succeededChunkCount': succeededChunkCount,
    'failedChunkCount': failedChunkCount,
    'remoteChunkCount': remoteChunkCount,
    'localFallbackChunkCount': localFallbackChunkCount,
    'resumedSkippedChunkCount': resumedSkippedChunkCount,
    'cancelledChunkCount': cancelledChunkCount,
    'peerDistribution': peerDistribution,
    'offlinePeerIds': offlinePeerIds,
    'recoveredPeerIds': recoveredPeerIds,
    'circuitStates': circuitStates,
    'chunkOutcomes': [for (final c in chunkOutcomes) c.toJson()],
    'checkpoint': checkpoint.toJson(),
    'capabilityFilteredByChunkId': capabilityFilteredByChunkId,
    'progressSnapshots': [for (final p in progressSnapshots) p.toJson()],
    'directRtcAvailable': directRtcAvailable,
    'snapshot': snapshot.toJson(),
  };
}

final class ComputeLiveFailoverRunner {
  const ComputeLiveFailoverRunner(this.emitter);

  final ComputeLiveEventEmitter emitter;

  /// Attempts to execute [nodeId] on a loopback/LAN mTLS peer via [emitter].
  ///
  /// When [allowLocalFallback] is true and a recoverable peer transport/runtime
  /// failure occurs, marks [peerId] offline (when provided), executes [nodeId]
  /// locally in the same session, and emits updated live snapshots.
  ///
  /// Policy violations (`DIRECT_RTC_POLICY_DISABLED`) and invalid arguments
  /// (`INVALID_ARGUMENT`) always fail closed and are rethrown unchanged.
  Future<ComputeFailoverOutcome> runPeerDigestWithLocalFallback(
    PeerTlsClient client,
    Map<String, dynamic> invite,
    String nodeId, {
    required String operationId,
    String? peerId,
    bool allowLocalFallback = true,
  }) async {
    final trimmedNodeId = nodeId.trim();
    final trimmedOperationId = operationId.trim();
    if (trimmedNodeId.isEmpty || trimmedOperationId.isEmpty) {
      throw const StudioException(
        'INVALID_ARGUMENT',
        'nodeId and operationId must be non-empty.',
      );
    }
    final normalizedPeerId = peerId?.trim();
    final effectivePeerId =
        (normalizedPeerId == null || normalizedPeerId.isEmpty)
        ? null
        : normalizedPeerId;

    try {
      final result = await emitter.runPeerDigestAndEmit(
        client,
        invite,
        trimmedNodeId,
        operationId: trimmedOperationId,
        peerId: effectivePeerId,
      );
      final digest = _extractDigest(result);
      return ComputeFailoverOutcome(
        nodeId: trimmedNodeId,
        digest: digest,
        executedOnPeer: true,
        fellBackToLocal: false,
        attemptedPeerId: effectivePeerId,
        succeededPeerId: effectivePeerId,
        snapshot: emitter.bridge.snapshot,
      );
    } catch (error) {
      if (!allowLocalFallback || !_isRecoverablePeerTransportFailure(error)) {
        rethrow;
      }
      if (effectivePeerId != null) {
        emitter.markPeerOfflineAndEmit(effectivePeerId);
      }
      final localDigest = await emitter.runLocalNodeAndEmit(trimmedNodeId);
      return ComputeFailoverOutcome(
        nodeId: trimmedNodeId,
        digest: localDigest,
        executedOnPeer: false,
        fellBackToLocal: true,
        attemptedPeerId: effectivePeerId,
        peerFailureCode: _classifyFailureCode(error),
        peerFailureMessage: error.toString(),
        snapshot: emitter.bridge.snapshot,
      );
    }
  }

  /// Attempts to execute [nodeId] across caller-ranked [candidates] in order,
  /// marking each peer offline on recoverable transport/runtime failure before
  /// failing over to the next peer, and recording an ordered audit trail.
  ///
  /// Policy violations (`DIRECT_RTC_POLICY_DISABLED`) and invalid arguments
  /// (`INVALID_ARGUMENT`) always fail closed immediately without trying
  /// secondary peers or falling back to local execution.
  Future<ComputeFailoverOutcome> runMultiPeerDigestWithFailover(
    List<ComputePeerFailoverCandidate> candidates,
    String nodeId, {
    required String operationId,
    bool allowLocalFallback = true,
  }) async {
    final trimmedNodeId = nodeId.trim();
    final trimmedOperationId = operationId.trim();
    if (trimmedNodeId.isEmpty ||
        trimmedOperationId.isEmpty ||
        candidates.isEmpty) {
      throw const StudioException(
        'INVALID_ARGUMENT',
        'candidates, nodeId, and operationId must be non-empty.',
      );
    }

    final seenPeerIds = <String>{};
    final normalizedCandidates =
        <({String peerId, String operationId, ComputePeerFailoverCandidate raw})>[];
    for (var i = 0; i < candidates.length; i++) {
      final candidate = candidates[i];
      final peerId = candidate.peerId.trim();
      if (peerId.isEmpty) {
        throw const StudioException(
          'INVALID_ARGUMENT',
          'Each failover candidate must have a non-empty peerId.',
        );
      }
      if (!seenPeerIds.add(peerId)) {
        throw StudioException(
          'INVALID_ARGUMENT',
          'Duplicate failover candidate peerId: $peerId',
        );
      }
      final rawOpId = candidate.operationId;
      final String resolvedOpId;
      if (rawOpId != null) {
        final trimmed = rawOpId.trim();
        if (trimmed.isEmpty) {
          throw const StudioException(
            'INVALID_ARGUMENT',
            'Candidate operationId override must be non-empty when provided.',
          );
        }
        resolvedOpId = trimmed;
      } else {
        resolvedOpId = '$trimmedOperationId-attempt-${i + 1}';
      }
      normalizedCandidates.add((
        peerId: peerId,
        operationId: resolvedOpId,
        raw: candidate,
      ));
    }

    final attempts = <ComputePeerFailoverAttempt>[];
    Object? lastRecoverableError;
    StackTrace? lastRecoverableStack;
    String? lastAttemptedPeerId;
    String? lastFailureCode;
    String? lastFailureMessage;

    for (final entry in normalizedCandidates) {
      if (entry.raw.invite['directRtcAvailable'] == true) {
        throw const StudioException(
          'DIRECT_RTC_POLICY_DISABLED',
          'Direct RTC candidates are unavailable under hosted network policy.',
        );
      }

      lastAttemptedPeerId = entry.peerId;
      try {
        final result = await emitter.runPeerDigestAndEmit(
          entry.raw.client,
          entry.raw.invite,
          trimmedNodeId,
          operationId: entry.operationId,
          peerId: entry.peerId,
        );
        final digest = _extractDigest(result);
        attempts.add(
          ComputePeerFailoverAttempt(
            peerId: entry.peerId,
            operationId: entry.operationId,
            succeeded: true,
          ),
        );
        return ComputeFailoverOutcome(
          nodeId: trimmedNodeId,
          digest: digest,
          executedOnPeer: true,
          fellBackToLocal: false,
          attemptedPeerId: entry.peerId,
          succeededPeerId: entry.peerId,
          attempts: List<ComputePeerFailoverAttempt>.unmodifiable(attempts),
          snapshot: emitter.bridge.snapshot,
        );
      } catch (error, stackTrace) {
        if (!_isRecoverablePeerTransportFailure(error)) {
          rethrow;
        }
        emitter.markPeerOfflineAndEmit(entry.peerId);
        final failureCode = _classifyFailureCode(error);
        final failureMessage = error.toString();
        attempts.add(
          ComputePeerFailoverAttempt(
            peerId: entry.peerId,
            operationId: entry.operationId,
            succeeded: false,
            failureCode: failureCode,
            failureMessage: failureMessage,
          ),
        );
        lastRecoverableError = error;
        lastRecoverableStack = stackTrace;
        lastFailureCode = failureCode;
        lastFailureMessage = failureMessage;
      }
    }

    if (!allowLocalFallback) {
      Error.throwWithStackTrace(lastRecoverableError!, lastRecoverableStack!);
    }

    final localDigest = await emitter.runLocalNodeAndEmit(trimmedNodeId);
    return ComputeFailoverOutcome(
      nodeId: trimmedNodeId,
      digest: localDigest,
      executedOnPeer: false,
      fellBackToLocal: true,
      attemptedPeerId: lastAttemptedPeerId,
      succeededPeerId: null,
      peerFailureCode: lastFailureCode,
      peerFailureMessage: lastFailureMessage,
      attempts: List<ComputePeerFailoverAttempt>.unmodifiable(attempts),
      snapshot: emitter.bridge.snapshot,
    );
  }

  /// Schedules a same-session multi-chunk compute batch across [candidates]
  /// using deterministic round-robin rotation (`chunkIndex % healthy.length`),
  /// automatically skipping peers marked offline by earlier chunks, failing
  /// over per chunk via [runMultiPeerDigestWithFailover], and falling back to
  /// local execution when [allowLocalFallback] is `true`.
  ///
  /// Pre-dispatch validation (`INVALID_ARGUMENT`) and hosted direct-RTC policy
  /// checks (`DIRECT_RTC_POLICY_DISABLED`) fail closed before dispatching any
  /// chunk and return an immutable [ComputeBatchFailoverOutcome] with
  /// `abortedErrorCode` set and `directRtcAvailable == false`.
  Future<ComputeBatchFailoverOutcome> runMultiChunkBatchWithFailover({
    required List<ComputeBatchChunkInput> chunks,
    required List<ComputePeerFailoverCandidate> candidates,
    required String batchOperationId,
    bool allowLocalFallback = true,
    bool stopOnChunkFailure = false,
  }) async {
    final trimmedBatchOpId = batchOperationId.trim();

    ComputeBatchFailoverOutcome aborted(String code, String message) {
      return ComputeBatchFailoverOutcome(
        batchOperationId: trimmedBatchOpId,
        allSucceeded: false,
        totalChunks: chunks.length,
        succeededChunkCount: 0,
        failedChunkCount: chunks.length,
        remoteChunkCount: 0,
        localFallbackChunkCount: 0,
        peerDistribution: const <String, int>{},
        offlinePeerIds: const <String>[],
        chunkOutcomes: const <ComputeChunkFailoverOutcome>[],
        snapshot: emitter.bridge.snapshot,
        abortedErrorCode: code,
        abortedErrorMessage: message,
      );
    }

    if (trimmedBatchOpId.isEmpty || chunks.isEmpty || candidates.isEmpty) {
      return aborted(
        'INVALID_ARGUMENT',
        'batchOperationId, chunks, and candidates must be non-empty.',
      );
    }

    final seenChunkIds = <String>{};
    final normalizedChunks =
        <({String chunkId, String nodeId, String operationId})>[];
    for (var i = 0; i < chunks.length; i++) {
      final chunk = chunks[i];
      final chunkId = chunk.chunkId.trim();
      final nodeId = chunk.nodeId.trim();
      if (chunkId.isEmpty || nodeId.isEmpty) {
        return aborted(
          'INVALID_ARGUMENT',
          'Each batch chunk must have non-empty chunkId and nodeId.',
        );
      }
      if (!seenChunkIds.add(chunkId)) {
        return aborted(
          'INVALID_ARGUMENT',
          'Duplicate batch chunkId: $chunkId',
        );
      }
      final rawOp = chunk.operationIdOverride;
      final String chunkOpId;
      if (rawOp != null) {
        final trimmed = rawOp.trim();
        if (trimmed.isEmpty) {
          return aborted(
            'INVALID_ARGUMENT',
            'Chunk operationIdOverride must be non-empty when provided.',
          );
        }
        chunkOpId = trimmed;
      } else {
        chunkOpId = '$trimmedBatchOpId-chunk-${i + 1}';
      }
      normalizedChunks.add((
        chunkId: chunkId,
        nodeId: nodeId,
        operationId: chunkOpId,
      ));
    }

    final seenPeerIds = <String>{};
    final normalizedCandidates =
        <({String peerId, ComputePeerFailoverCandidate raw})>[];
    for (final candidate in candidates) {
      final peerId = candidate.peerId.trim();
      if (peerId.isEmpty) {
        return aborted(
          'INVALID_ARGUMENT',
          'Each failover candidate must have a non-empty peerId.',
        );
      }
      if (!seenPeerIds.add(peerId)) {
        return aborted(
          'INVALID_ARGUMENT',
          'Duplicate failover candidate peerId: $peerId',
        );
      }
      final rawOp = candidate.operationId;
      if (rawOp != null && rawOp.trim().isEmpty) {
        return aborted(
          'INVALID_ARGUMENT',
          'Candidate operationId override must be non-empty when provided.',
        );
      }
      if (candidate.invite['directRtcAvailable'] == true) {
        return aborted(
          'DIRECT_RTC_POLICY_DISABLED',
          'Direct RTC candidates are unavailable under hosted network policy.',
        );
      }
      normalizedCandidates.add((peerId: peerId, raw: candidate));
    }

    final offlinePeers = <String>[];
    void recordOffline(String peerId) {
      if (!offlinePeers.contains(peerId)) {
        offlinePeers.add(peerId);
      }
    }

    final peerDistribution = <String, int>{};
    final chunkOutcomes = <ComputeChunkFailoverOutcome>[];
    var succeededChunkCount = 0;
    var failedChunkCount = 0;
    var remoteChunkCount = 0;
    var localFallbackChunkCount = 0;

    for (var i = 0; i < normalizedChunks.length; i++) {
      final chunk = normalizedChunks[i];
      final skippedForChunk = List<String>.unmodifiable(offlinePeers);
      final healthy = <({String peerId, ComputePeerFailoverCandidate raw})>[
        for (final entry in normalizedCandidates)
          if (!offlinePeers.contains(entry.peerId)) entry,
      ];

      if (healthy.isEmpty) {
        if (allowLocalFallback) {
          final localDigest = await emitter.runLocalNodeAndEmit(chunk.nodeId);
          final localOutcome = ComputeFailoverOutcome(
            nodeId: chunk.nodeId,
            digest: localDigest,
            executedOnPeer: false,
            fellBackToLocal: true,
            attemptedPeerId: null,
            succeededPeerId: null,
            peerFailureCode: 'ALL_PEERS_OFFLINE',
            peerFailureMessage:
                'All candidate peers were previously marked offline in this batch.',
            attempts: const <ComputePeerFailoverAttempt>[],
            snapshot: emitter.bridge.snapshot,
          );
          succeededChunkCount++;
          localFallbackChunkCount++;
          chunkOutcomes.add(
            ComputeChunkFailoverOutcome(
              chunkIndex: i,
              chunkId: chunk.chunkId,
              nodeId: chunk.nodeId,
              succeeded: true,
              outcome: localOutcome,
              skippedOfflinePeerIds: skippedForChunk,
            ),
          );
          continue;
        }
        failedChunkCount++;
        chunkOutcomes.add(
          ComputeChunkFailoverOutcome(
            chunkIndex: i,
            chunkId: chunk.chunkId,
            nodeId: chunk.nodeId,
            succeeded: false,
            errorCode: 'ALL_PEERS_OFFLINE',
            errorMessage:
                'All candidate peers are offline and allowLocalFallback is false.',
            skippedOfflinePeerIds: skippedForChunk,
          ),
        );
        if (stopOnChunkFailure) {
          break;
        }
        continue;
      }

      final start = i % healthy.length;
      final rotated = <ComputePeerFailoverCandidate>[
        for (var j = 0; j < healthy.length; j++)
          ComputePeerFailoverCandidate(
            peerId: healthy[(start + j) % healthy.length].peerId,
            client: healthy[(start + j) % healthy.length].raw.client,
            invite: healthy[(start + j) % healthy.length].raw.invite,
          ),
      ];

      try {
        final outcome = await runMultiPeerDigestWithFailover(
          rotated,
          chunk.nodeId,
          operationId: chunk.operationId,
          allowLocalFallback: allowLocalFallback,
        );
        for (final attempt in outcome.attempts) {
          if (!attempt.succeeded) {
            recordOffline(attempt.peerId);
          }
        }
        succeededChunkCount++;
        if (outcome.executedOnPeer && outcome.succeededPeerId != null) {
          remoteChunkCount++;
          final winner = outcome.succeededPeerId!;
          peerDistribution[winner] = (peerDistribution[winner] ?? 0) + 1;
        } else if (outcome.fellBackToLocal) {
          localFallbackChunkCount++;
        }
        chunkOutcomes.add(
          ComputeChunkFailoverOutcome(
            chunkIndex: i,
            chunkId: chunk.chunkId,
            nodeId: chunk.nodeId,
            succeeded: true,
            outcome: outcome,
            skippedOfflinePeerIds: skippedForChunk,
          ),
        );
      } catch (error) {
        for (final entry in rotated) {
          recordOffline(entry.peerId);
        }
        failedChunkCount++;
        chunkOutcomes.add(
          ComputeChunkFailoverOutcome(
            chunkIndex: i,
            chunkId: chunk.chunkId,
            nodeId: chunk.nodeId,
            succeeded: false,
            errorCode: _classifyFailureCode(error),
            errorMessage: error.toString(),
            skippedOfflinePeerIds: skippedForChunk,
          ),
        );
        if (stopOnChunkFailure) {
          break;
        }
      }
    }

    return ComputeBatchFailoverOutcome(
      batchOperationId: trimmedBatchOpId,
      allSucceeded:
          failedChunkCount == 0 && succeededChunkCount == normalizedChunks.length,
      totalChunks: normalizedChunks.length,
      succeededChunkCount: succeededChunkCount,
      failedChunkCount: failedChunkCount,
      remoteChunkCount: remoteChunkCount,
      localFallbackChunkCount: localFallbackChunkCount,
      peerDistribution: Map<String, int>.unmodifiable(peerDistribution),
      offlinePeerIds: List<String>.unmodifiable(offlinePeers),
      chunkOutcomes: List<ComputeChunkFailoverOutcome>.unmodifiable(chunkOutcomes),
      snapshot: emitter.bridge.snapshot,
    );
  }



  /// Pure deterministic Smooth Weighted Round-Robin sequence planner.
  /// Returns the ordered peerId chosen for each of [chunkCount] chunks.
  static List<String> planSmoothWeightedOrder(
    List<({String peerId, int weight})> peers,
    int chunkCount,
  ) {
    if (peers.isEmpty || chunkCount <= 0) {
      return const <String>[];
    }
    final current = <String, int>{for (final p in peers) p.peerId: 0};
    var totalWeight = 0;
    for (final p in peers) {
      if (p.weight < 1) {
        throw const StudioException('INVALID_ARGUMENT');
      }
      totalWeight += p.weight;
    }
    final order = <String>[];
    for (var i = 0; i < chunkCount; i++) {
      for (final p in peers) {
        current[p.peerId] = (current[p.peerId] ?? 0) + p.weight;
      }
      var best = peers.first;
      var bestWeight = current[best.peerId]!;
      for (var j = 1; j < peers.length; j++) {
        final cand = peers[j];
        final cw = current[cand.peerId]!;
        if (cw > bestWeight) {
          bestWeight = cw;
          best = cand;
        }
      }
      current[best.peerId] = bestWeight - totalWeight;
      order.add(best.peerId);
    }
    return List<String>.unmodifiable(order);
  }

  /// Dispatches [chunks] across [weightedCandidates] using deterministic
  /// Smooth Weighted Round-Robin, supporting checkpoint resume via [resumeFrom]
  /// and graceful mid-batch cancellation via [cancellationToken].
  ///
  /// Pre-dispatch validation (`INVALID_ARGUMENT`), checkpoint batch mismatch
  /// (`CHECKPOINT_MISMATCH`), and direct-RTC policy violations
  /// (`DIRECT_RTC_POLICY_DISABLED`) fail closed with zero peer calls.
  Future<ComputeResumableBatchOutcome> runResumableWeightedBatch(
    List<ComputeWeightedPeerCandidate> weightedCandidates,
    List<ComputeBatchChunkInput> chunks, {
    required String batchOperationId,
    ComputeBatchCheckpoint? resumeFrom,
    ComputeBatchCancellationToken? cancellationToken,
    List<Map<String, Object?>> peerCapabilityAdvertisements = const [],
    bool allowLocalFallback = true,
    bool stopOnChunkFailure = false,
    void Function(ComputeChunkFailoverOutcome chunkOutcome)? onChunkCompleted,
  }) async {
    final trimmedBatchOpId = batchOperationId.trim();

    ComputeResumableBatchOutcome aborted(String code, String message) {
      final failedOutcomes = <ComputeChunkFailoverOutcome>[
        for (var i = 0; i < chunks.length; i++)
          ComputeChunkFailoverOutcome(
            chunkIndex: i,
            chunkId: chunks[i].chunkId.trim(),
            nodeId: chunks[i].nodeId.trim(),
            succeeded: false,
            errorCode: code,
            errorMessage: message,
            skippedOfflinePeerIds: const <String>[],
          ),
      ];
      return ComputeResumableBatchOutcome(
        batchOperationId: trimmedBatchOpId,
        allSucceeded: false,
        cancelled: false,
        totalChunks: chunks.length,
        succeededChunkCount: 0,
        failedChunkCount: chunks.length,
        remoteChunkCount: 0,
        localFallbackChunkCount: 0,
        resumedSkippedChunkCount: 0,
        cancelledChunkCount: 0,
        peerDistribution: const <String, int>{},
        offlinePeerIds: const <String>[],
        chunkOutcomes: List<ComputeChunkFailoverOutcome>.unmodifiable(
          failedOutcomes,
        ),
        checkpoint: ComputeBatchCheckpoint(
          batchOperationId: trimmedBatchOpId,
          completedChunkIds: const <String>[],
          completedPeerByChunkId: const <String, String>{},
          offlinePeerIds: const <String>[],
        ),
        snapshot: emitter.bridge.snapshot,
        abortedErrorCode: code,
        abortedErrorMessage: message,
      );
    }

    if (emitter.bridge.snapshot.directRtcAvailable) {
      return aborted(
        'DIRECT_RTC_POLICY_DISABLED',
        'Direct RTC candidates are disabled by hosted network policy.',
      );
    }
    for (final adv in peerCapabilityAdvertisements) {
      if (adv['directRtcAvailable'] == true) {
        return aborted(
          'DIRECT_RTC_POLICY_DISABLED',
          'Forged directRtcAvailable=true advertisement rejected by policy.',
        );
      }
    }
    if (trimmedBatchOpId.isEmpty) {
      return aborted('INVALID_ARGUMENT', 'batchOperationId must be non-empty.');
    }
    if (chunks.isEmpty) {
      return aborted('INVALID_ARGUMENT', 'chunks must be non-empty.');
    }
    if (weightedCandidates.isEmpty) {
      return aborted(
        'INVALID_ARGUMENT',
        'weightedCandidates must be non-empty.',
      );
    }
    if (resumeFrom != null &&
        resumeFrom.batchOperationId.trim() != trimmedBatchOpId) {
      return aborted(
        'CHECKPOINT_MISMATCH',
        'Checkpoint batchOperationId (${resumeFrom.batchOperationId}) does not '
            'match requested batchOperationId ($trimmedBatchOpId).',
      );
    }

    final seenChunkIds = <String>{};
    final normalizedChunks =
        <({String chunkId, String nodeId, String operationId})>[];
    for (var i = 0; i < chunks.length; i++) {
      final chunk = chunks[i];
      final chunkId = chunk.chunkId.trim();
      final nodeId = chunk.nodeId.trim();
      if (chunkId.isEmpty || nodeId.isEmpty) {
        return aborted(
          'INVALID_ARGUMENT',
          'Each batch chunk must have non-empty chunkId and nodeId.',
        );
      }
      if (!seenChunkIds.add(chunkId)) {
        return aborted('INVALID_ARGUMENT', 'Duplicate chunkId: $chunkId');
      }
      final rawOp = chunk.operationIdOverride;
      final String chunkOpId;
      if (rawOp != null) {
        final trimmed = rawOp.trim();
        if (trimmed.isEmpty) {
          return aborted(
            'INVALID_ARGUMENT',
            'Chunk operationId override must be non-empty when provided.',
          );
        }
        chunkOpId = trimmed;
      } else {
        chunkOpId = '$trimmedBatchOpId-chunk-${i + 1}';
      }
      normalizedChunks.add((
        chunkId: chunkId,
        nodeId: nodeId,
        operationId: chunkOpId,
      ));
    }

    final seenPeerIds = <String>{};
    final normalizedPeers =
        <({String peerId, ComputePeerFailoverCandidate raw, int weight})>[];
    for (final entry in weightedCandidates) {
      final peerId = entry.candidate.peerId.trim();
      if (peerId.isEmpty) {
        return aborted(
          'INVALID_ARGUMENT',
          'Each weighted candidate must have a non-empty peerId.',
        );
      }
      if (!seenPeerIds.add(peerId)) {
        return aborted(
          'INVALID_ARGUMENT',
          'Duplicate weighted candidate peerId: $peerId',
        );
      }
      if (entry.weight < 1) {
        return aborted(
          'INVALID_ARGUMENT',
          'Candidate weight for $peerId must be >= 1.',
        );
      }
      normalizedPeers.add((
        peerId: peerId,
        raw: entry.candidate,
        weight: entry.weight,
      ));
    }

    final currentWeights = <String, int>{
      for (final peer in normalizedPeers) peer.peerId: 0,
    };
    final offlinePeers = <String>[];
    final offlinePeerSet = <String>{};
    void recordOffline(String peerId) {
      if (offlinePeerSet.add(peerId)) {
        offlinePeers.add(peerId);
      }
    }

    final completedChunkIds = <String>[];
    final completedChunkSet = <String>{};
    final completedPeerByChunkId = <String, String>{};
    if (resumeFrom != null) {
      for (final cid in resumeFrom.completedChunkIds) {
        if (completedChunkSet.add(cid)) {
          completedChunkIds.add(cid);
          final recordedPeer = resumeFrom.completedPeerByChunkId[cid];
          if (recordedPeer != null && recordedPeer.isNotEmpty) {
            completedPeerByChunkId[cid] = recordedPeer;
          }
        }
      }
    }

    final peerDistribution = <String, int>{};
    final chunkOutcomes = <ComputeChunkFailoverOutcome>[];
    var succeededChunkCount = 0;
    var failedChunkCount = 0;
    var remoteChunkCount = 0;
    var localFallbackChunkCount = 0;
    var resumedSkippedChunkCount = 0;
    var cancelledChunkCount = 0;
    var batchCancelled = false;

    for (var i = 0; i < normalizedChunks.length; i++) {
      final chunk = normalizedChunks[i];

      if (completedChunkSet.contains(chunk.chunkId)) {
        resumedSkippedChunkCount++;
        succeededChunkCount++;
        final resumedOutcome = ComputeChunkFailoverOutcome(
          chunkIndex: i,
          chunkId: chunk.chunkId,
          nodeId: chunk.nodeId,
          succeeded: true,
          skippedOfflinePeerIds: List<String>.unmodifiable(offlinePeers),
        );
        chunkOutcomes.add(resumedOutcome);
        onChunkCompleted?.call(resumedOutcome);
        continue;
      }

      if (cancellationToken?.isCancelled ?? false) {
        batchCancelled = true;
        cancelledChunkCount++;
        final cancelledOutcome = ComputeChunkFailoverOutcome(
          chunkIndex: i,
          chunkId: chunk.chunkId,
          nodeId: chunk.nodeId,
          succeeded: false,
          errorCode: 'BATCH_CANCELLED',
          errorMessage:
              cancellationToken?.reason ?? 'Batch compute was cancelled.',
          skippedOfflinePeerIds: List<String>.unmodifiable(offlinePeers),
        );
        chunkOutcomes.add(cancelledOutcome);
        continue;
      }

      final healthy = normalizedPeers
          .where((p) => !offlinePeerSet.contains(p.peerId))
          .toList(growable: false);
      final skippedForChunk = List<String>.unmodifiable(offlinePeers);

      if (healthy.isEmpty) {
        if (allowLocalFallback) {
          final localDigest = await emitter.runLocalNodeAndEmit(chunk.nodeId);
          final localOutcome = ComputeFailoverOutcome(
            nodeId: chunk.nodeId,
            digest: localDigest,
            executedOnPeer: false,
            fellBackToLocal: true,
            attemptedPeerId: null,
            succeededPeerId: null,
            peerFailureCode: 'ALL_PEERS_OFFLINE',
            peerFailureMessage:
                'All candidate peers were previously marked offline.',
            attempts: const <ComputePeerFailoverAttempt>[],
            snapshot: emitter.bridge.snapshot,
          );
          succeededChunkCount++;
          localFallbackChunkCount++;
          if (completedChunkSet.add(chunk.chunkId)) {
            completedChunkIds.add(chunk.chunkId);
          }
          completedPeerByChunkId[chunk.chunkId] = 'local';
          final outcome = ComputeChunkFailoverOutcome(
            chunkIndex: i,
            chunkId: chunk.chunkId,
            nodeId: chunk.nodeId,
            succeeded: true,
            outcome: localOutcome,
            skippedOfflinePeerIds: skippedForChunk,
          );
          chunkOutcomes.add(outcome);
          onChunkCompleted?.call(outcome);
          continue;
        }
        failedChunkCount++;
        final outcome = ComputeChunkFailoverOutcome(
          chunkIndex: i,
          chunkId: chunk.chunkId,
          nodeId: chunk.nodeId,
          succeeded: false,
          errorCode: 'ALL_PEERS_OFFLINE',
          errorMessage:
              'All candidate peers are offline and allowLocalFallback is false.',
          skippedOfflinePeerIds: skippedForChunk,
        );
        chunkOutcomes.add(outcome);
        onChunkCompleted?.call(outcome);
        if (stopOnChunkFailure) {
          break;
        }
        continue;
      }

      // Deterministic Smooth Weighted Round-Robin selection among healthy peers.
      var totalWeight = 0;
      for (final p in healthy) {
        totalWeight += p.weight;
        currentWeights[p.peerId] = (currentWeights[p.peerId] ?? 0) + p.weight;
      }
      var primary = healthy.first;
      var bestWeight = currentWeights[primary.peerId]!;
      for (var j = 1; j < healthy.length; j++) {
        final candidate = healthy[j];
        final cw = currentWeights[candidate.peerId]!;
        if (cw > bestWeight) {
          bestWeight = cw;
          primary = candidate;
        }
      }
      currentWeights[primary.peerId] = bestWeight - totalWeight;

      final backups = healthy
          .where((p) => p.peerId != primary.peerId)
          .toList(growable: true)
        ..sort((a, b) => b.weight.compareTo(a.weight));
      final orderedCandidates = <ComputePeerFailoverCandidate>[
        ComputePeerFailoverCandidate(
          peerId: primary.peerId,
          client: primary.raw.client,
          invite: primary.raw.invite,
        ),
        for (final backup in backups)
          ComputePeerFailoverCandidate(
            peerId: backup.peerId,
            client: backup.raw.client,
            invite: backup.raw.invite,
          ),
      ];

      try {
        final result = await runMultiPeerDigestWithFailover(
          orderedCandidates,
          chunk.nodeId,
          operationId: chunk.operationId,
          allowLocalFallback: allowLocalFallback,
        );
        for (final attempt in result.attempts) {
          if (!attempt.succeeded) {
            recordOffline(attempt.peerId);
          }
        }
        succeededChunkCount++;
        if (completedChunkSet.add(chunk.chunkId)) {
          completedChunkIds.add(chunk.chunkId);
        }
        if (result.executedOnPeer && result.succeededPeerId != null) {
          remoteChunkCount++;
          final winner = result.succeededPeerId!;
          peerDistribution[winner] = (peerDistribution[winner] ?? 0) + 1;
          completedPeerByChunkId[chunk.chunkId] = winner;
        } else if (result.fellBackToLocal) {
          localFallbackChunkCount++;
          completedPeerByChunkId[chunk.chunkId] = 'local';
        }
        final chunkOutcome = ComputeChunkFailoverOutcome(
          chunkIndex: i,
          chunkId: chunk.chunkId,
          nodeId: chunk.nodeId,
          succeeded: true,
          outcome: result,
          skippedOfflinePeerIds: skippedForChunk,
        );
        chunkOutcomes.add(chunkOutcome);
        onChunkCompleted?.call(chunkOutcome);
      } catch (error) {
        for (final entry in orderedCandidates) {
          recordOffline(entry.peerId);
        }
        failedChunkCount++;
        final chunkOutcome = ComputeChunkFailoverOutcome(
          chunkIndex: i,
          chunkId: chunk.chunkId,
          nodeId: chunk.nodeId,
          succeeded: false,
          errorCode: _classifyFailureCode(error),
          errorMessage: error.toString(),
          skippedOfflinePeerIds: skippedForChunk,
        );
        chunkOutcomes.add(chunkOutcome);
        onChunkCompleted?.call(chunkOutcome);
        if (stopOnChunkFailure) {
          break;
        }
      }
    }

    return ComputeResumableBatchOutcome(
      batchOperationId: trimmedBatchOpId,
      allSucceeded:
          !batchCancelled &&
          failedChunkCount == 0 &&
          cancelledChunkCount == 0 &&
          succeededChunkCount == normalizedChunks.length,
      cancelled: batchCancelled,
      cancellationReason: batchCancelled ? cancellationToken?.reason : null,
      totalChunks: normalizedChunks.length,
      succeededChunkCount: succeededChunkCount,
      failedChunkCount: failedChunkCount,
      remoteChunkCount: remoteChunkCount,
      localFallbackChunkCount: localFallbackChunkCount,
      resumedSkippedChunkCount: resumedSkippedChunkCount,
      cancelledChunkCount: cancelledChunkCount,
      peerDistribution: Map<String, int>.unmodifiable(peerDistribution),
      offlinePeerIds: List<String>.unmodifiable(offlinePeers),
      chunkOutcomes: List<ComputeChunkFailoverOutcome>.unmodifiable(
        chunkOutcomes,
      ),
      checkpoint: ComputeBatchCheckpoint(
        batchOperationId: trimmedBatchOpId,
        completedChunkIds: List<String>.unmodifiable(completedChunkIds),
        completedPeerByChunkId: Map<String, String>.unmodifiable(
          completedPeerByChunkId,
        ),
        offlinePeerIds: List<String>.unmodifiable(offlinePeers),
      ),
      snapshot: emitter.bridge.snapshot,
    );
  }


  /// Dispatches [chunks] across [weightedCandidates] with bounded concurrency
  /// ([maxConcurrency]) and a deterministic logical-tick [circuitBreaker],
  /// returning [ComputeConcurrentBatchOutcome.chunkOutcomes] strictly ordered
  /// by input `chunkIndex` (Slice X40).
  Future<ComputeConcurrentBatchOutcome> runConcurrentWeightedBatch(
    List<ComputeWeightedPeerCandidate> weightedCandidates,
    List<ComputeBatchChunkInput> chunks, {
    required String batchOperationId,
    int maxConcurrency = 2,
    ComputePeerCircuitBreaker? circuitBreaker,
    ComputeBatchCheckpoint? resumeFrom,
    ComputeBatchCancellationToken? cancellationToken,
    List<Map<String, Object?>> peerCapabilityAdvertisements = const [],
    bool allowLocalFallback = true,
    bool stopOnChunkFailure = false,
    void Function(ComputeChunkFailoverOutcome chunkOutcome)? onChunkCompleted,
  }) async {
    final trimmedBatchOpId = batchOperationId.trim();
    final breaker = circuitBreaker ?? ComputePeerCircuitBreaker();

    ComputeConcurrentBatchOutcome aborted(String code, String message) {
      final failedOutcomes = <ComputeChunkFailoverOutcome>[
        for (var i = 0; i < chunks.length; i++)
          ComputeChunkFailoverOutcome(
            chunkIndex: i,
            chunkId: chunks[i].chunkId.trim(),
            nodeId: chunks[i].nodeId.trim(),
            succeeded: false,
            errorCode: code,
            errorMessage: message,
            skippedOfflinePeerIds: const <String>[],
          ),
      ];
      return ComputeConcurrentBatchOutcome(
        batchOperationId: trimmedBatchOpId,
        allSucceeded: false,
        cancelled: false,
        maxConcurrency: maxConcurrency,
        peakInFlight: 0,
        totalChunks: chunks.length,
        succeededChunkCount: 0,
        failedChunkCount: chunks.length,
        remoteChunkCount: 0,
        localFallbackChunkCount: 0,
        resumedSkippedChunkCount: 0,
        cancelledChunkCount: 0,
        peerDistribution: const <String, int>{},
        offlinePeerIds: const <String>[],
        recoveredPeerIds: breaker.recoveredPeerIds,
        circuitStates: breaker.snapshotStates(),
        chunkOutcomes: List<ComputeChunkFailoverOutcome>.unmodifiable(
          failedOutcomes,
        ),
        checkpoint: ComputeBatchCheckpoint(
          batchOperationId: trimmedBatchOpId,
          completedChunkIds: const <String>[],
          completedPeerByChunkId: const <String, String>{},
          offlinePeerIds: const <String>[],
        ),
        snapshot: emitter.bridge.snapshot,
        abortedErrorCode: code,
        abortedErrorMessage: message,
      );
    }

    if (emitter.bridge.snapshot.directRtcAvailable) {
      return aborted(
        'DIRECT_RTC_POLICY_DISABLED',
        'Direct RTC candidates are disabled by hosted network policy.',
      );
    }
    for (final adv in peerCapabilityAdvertisements) {
      if (adv['directRtcAvailable'] == true) {
        return aborted(
          'DIRECT_RTC_POLICY_DISABLED',
          'Forged directRtcAvailable=true advertisement rejected by policy.',
        );
      }
    }
    if (maxConcurrency < 1) {
      return aborted('INVALID_ARGUMENT', 'maxConcurrency must be >= 1.');
    }
    if (trimmedBatchOpId.isEmpty) {
      return aborted('INVALID_ARGUMENT', 'batchOperationId must be non-empty.');
    }
    if (weightedCandidates.isEmpty) {
      return aborted(
        'INVALID_ARGUMENT',
        'weightedCandidates must be non-empty.',
      );
    }
    if (chunks.isEmpty) {
      return aborted('INVALID_ARGUMENT', 'chunks must be non-empty.');
    }

    final normalizedPeers =
        <({String peerId, ComputePeerFailoverCandidate raw, int weight})>[];
    final seenPeerIds = <String>{};
    for (final entry in weightedCandidates) {
      final peerId = entry.candidate.peerId.trim();
      if (peerId.isEmpty) {
        return aborted(
          'INVALID_ARGUMENT',
          'Every candidate must have a non-empty peerId.',
        );
      }
      if (!seenPeerIds.add(peerId)) {
        return aborted(
          'INVALID_ARGUMENT',
          'Duplicate candidate peerId: $peerId.',
        );
      }
      if (entry.weight < 1) {
        return aborted(
          'INVALID_ARGUMENT',
          'Weight for peer $peerId must be >= 1.',
        );
      }
      final rawCandOpId = entry.candidate.operationId;
      if (rawCandOpId != null && rawCandOpId.trim().isEmpty) {
        return aborted(
          'INVALID_ARGUMENT',
          'Candidate operationId must be non-empty when provided.',
        );
      }
      if (entry.candidate.invite['directRtcAvailable'] == true) {
        return aborted(
          'DIRECT_RTC_POLICY_DISABLED',
          'Direct RTC candidates are unavailable under hosted network policy.',
        );
      }
      normalizedPeers.add((
        peerId: peerId,
        raw: entry.candidate,
        weight: entry.weight,
      ));
    }

    final normalizedChunks =
        <({String chunkId, String nodeId, String operationId})>[];
    final seenChunkIds = <String>{};
    for (var i = 0; i < chunks.length; i++) {
      final cid = chunks[i].chunkId.trim();
      final nid = chunks[i].nodeId.trim();
      if (cid.isEmpty || nid.isEmpty) {
        return aborted(
          'INVALID_ARGUMENT',
          'Chunk at index $i must have non-empty chunkId and nodeId.',
        );
      }
      if (!seenChunkIds.add(cid)) {
        return aborted('INVALID_ARGUMENT', 'Duplicate chunkId: $cid.');
      }
      final rawOpOverride = chunks[i].operationIdOverride;
      if (rawOpOverride != null && rawOpOverride.trim().isEmpty) {
        return aborted(
          'INVALID_ARGUMENT',
          'Chunk operationIdOverride must be non-empty when provided.',
        );
      }
      final opId = rawOpOverride != null
          ? rawOpOverride.trim()
          : '$trimmedBatchOpId:$cid';
      normalizedChunks.add((chunkId: cid, nodeId: nid, operationId: opId));
    }

    if (resumeFrom != null) {
      if (resumeFrom.batchOperationId.trim() != trimmedBatchOpId) {
        return aborted(
          'CHECKPOINT_MISMATCH',
          'Checkpoint batchOperationId (${resumeFrom.batchOperationId}) does not '
          'match requested batchOperationId ($trimmedBatchOpId).',
        );
      }
      for (final chunk in normalizedChunks) {
        final recordedNode = resumeFrom.completedNodeByChunkId[chunk.chunkId];
        if (recordedNode != null && recordedNode != chunk.nodeId) {
          return aborted(
            'CHECKPOINT_MISMATCH',
            'Checkpoint nodeId ($recordedNode) for chunk ${chunk.chunkId} '
            'does not match requested nodeId (${chunk.nodeId}).',
          );
        }
      }
    }

    for (final adv in peerCapabilityAdvertisements) {
      try {
        emitter.bridge.ingestPeerCapabilityAdvertisement(adv);
      } catch (error) {
        return aborted(_classifyFailureCode(error), error.toString());
      }
    }

    final currentWeights = <String, int>{
      for (final peer in normalizedPeers) peer.peerId: 0,
    };
    final offlinePeers = <String>[];
    final offlinePeerSet = <String>{};
    void recordOffline(String peerId) {
      if (offlinePeerSet.add(peerId)) {
        offlinePeers.add(peerId);
      }
    }

    final completedChunkIds = <String>[];
    final completedChunkSet = <String>{};
    final completedPeerByChunkId = <String, String>{};
    final completedNodeByChunkId = <String, String>{};
    if (resumeFrom != null) {
      for (final cid in resumeFrom.completedChunkIds) {
        if (completedChunkSet.add(cid)) {
          completedChunkIds.add(cid);
          final recordedPeer = resumeFrom.completedPeerByChunkId[cid];
          if (recordedPeer != null && recordedPeer.isNotEmpty) {
            completedPeerByChunkId[cid] = recordedPeer;
          }
          final recordedNode = resumeFrom.completedNodeByChunkId[cid];
          if (recordedNode != null && recordedNode.isNotEmpty) {
            completedNodeByChunkId[cid] = recordedNode;
          }
        }
      }
    }

    final peerDistribution = <String, int>{};
    final orderedOutcomes = List<ComputeChunkFailoverOutcome?>.filled(
      normalizedChunks.length,
      null,
    );
    var succeededChunkCount = 0;
    var failedChunkCount = 0;
    var remoteChunkCount = 0;
    var localFallbackChunkCount = 0;
    var resumedSkippedChunkCount = 0;
    var cancelledChunkCount = 0;
    var batchCancelled = false;
    var stopTriggered = false;
    var inFlight = 0;
    var peakInFlight = 0;
    var nextIndex = 0;

    Future<void> runWorker() async {
      while (true) {
        if (stopTriggered) {
          return;
        }
        if (nextIndex >= normalizedChunks.length) {
          return;
        }
        final i = nextIndex++;
        final chunk = normalizedChunks[i];

        if (completedChunkSet.contains(chunk.chunkId)) {
          resumedSkippedChunkCount++;
          succeededChunkCount++;
          final resumedOutcome = ComputeChunkFailoverOutcome(
            chunkIndex: i,
            chunkId: chunk.chunkId,
            nodeId: chunk.nodeId,
            succeeded: true,
            skippedOfflinePeerIds: breaker.openPeerIds,
          );
          orderedOutcomes[i] = resumedOutcome;
          onChunkCompleted?.call(resumedOutcome);
          continue;
        }

        if (cancellationToken?.isCancelled ?? false) {
          batchCancelled = true;
          cancelledChunkCount++;
          final cancelledOutcome = ComputeChunkFailoverOutcome(
            chunkIndex: i,
            chunkId: chunk.chunkId,
            nodeId: chunk.nodeId,
            succeeded: false,
            errorCode: 'BATCH_CANCELLED',
            errorMessage:
                cancellationToken?.reason ?? 'Batch compute was cancelled.',
            skippedOfflinePeerIds: breaker.openPeerIds,
          );
          orderedOutcomes[i] = cancelledOutcome;
          continue;
        }

        inFlight++;
        if (inFlight > peakInFlight) {
          peakInFlight = inFlight;
        }
        try {
          breaker.advanceTick();
          final skippedForChunk = breaker.openPeerIds;
          final acquiredEpochs = <String, int>{};
          final dispatchable =
              <({String peerId, ComputePeerFailoverCandidate raw, int weight})>[];
          for (final p in normalizedPeers) {
            final epoch = breaker.tryAcquireDispatch(p.peerId);
            if (epoch != null) {
              acquiredEpochs[p.peerId] = epoch;
              dispatchable.add(p);
            }
          }

          if (dispatchable.isEmpty) {
            if (allowLocalFallback) {
              final localDigest = await emitter.runLocalNodeAndEmit(
                chunk.nodeId,
              );
              final localOutcome = ComputeFailoverOutcome(
                nodeId: chunk.nodeId,
                digest: localDigest,
                executedOnPeer: false,
                fellBackToLocal: true,
                attemptedPeerId: null,
                succeededPeerId: null,
                peerFailureCode: 'ALL_PEERS_OFFLINE',
                peerFailureMessage:
                    'All candidate peer circuits are currently open.',
                attempts: const <ComputePeerFailoverAttempt>[],
                snapshot: emitter.bridge.snapshot,
              );
              succeededChunkCount++;
              localFallbackChunkCount++;
              if (completedChunkSet.add(chunk.chunkId)) {
                completedChunkIds.add(chunk.chunkId);
              }
              completedPeerByChunkId[chunk.chunkId] = 'local';
              completedNodeByChunkId[chunk.chunkId] = chunk.nodeId;
              final outcome = ComputeChunkFailoverOutcome(
                chunkIndex: i,
                chunkId: chunk.chunkId,
                nodeId: chunk.nodeId,
                succeeded: true,
                outcome: localOutcome,
                skippedOfflinePeerIds: skippedForChunk,
              );
              orderedOutcomes[i] = outcome;
              onChunkCompleted?.call(outcome);
              continue;
            }
            failedChunkCount++;
            final outcome = ComputeChunkFailoverOutcome(
              chunkIndex: i,
              chunkId: chunk.chunkId,
              nodeId: chunk.nodeId,
              succeeded: false,
              errorCode: 'ALL_PEERS_OFFLINE',
              errorMessage:
                  'All candidate peer circuits are open and allowLocalFallback is false.',
              skippedOfflinePeerIds: skippedForChunk,
            );
            orderedOutcomes[i] = outcome;
            onChunkCompleted?.call(outcome);
            if (stopOnChunkFailure) {
              stopTriggered = true;
            }
            continue;
          }

          var totalWeight = 0;
          for (final p in dispatchable) {
            totalWeight += p.weight;
            currentWeights[p.peerId] =
                (currentWeights[p.peerId] ?? 0) + p.weight;
          }
          var primary = dispatchable.first;
          var bestWeight = currentWeights[primary.peerId]!;
          for (var j = 1; j < dispatchable.length; j++) {
            final candidate = dispatchable[j];
            final cw = currentWeights[candidate.peerId]!;
            if (cw > bestWeight) {
              bestWeight = cw;
              primary = candidate;
            }
          }
          currentWeights[primary.peerId] = bestWeight - totalWeight;

          final backups = dispatchable
              .where((p) => p.peerId != primary.peerId)
              .toList(growable: true)
            ..sort((a, b) => b.weight.compareTo(a.weight));
          final orderedCandidates = <ComputePeerFailoverCandidate>[
            ComputePeerFailoverCandidate(
              peerId: primary.peerId,
              client: primary.raw.client,
              invite: primary.raw.invite,
            ),
            for (final backup in backups)
              ComputePeerFailoverCandidate(
                peerId: backup.peerId,
                client: backup.raw.client,
                invite: backup.raw.invite,
              ),
          ];

          try {
            final result = await runMultiPeerDigestWithFailover(
              orderedCandidates,
              chunk.nodeId,
              operationId: chunk.operationId,
              allowLocalFallback: allowLocalFallback,
            );
            final attemptedPeerIds = <String>{};
            for (final attempt in result.attempts) {
              attemptedPeerIds.add(attempt.peerId);
              final expectedEpoch = acquiredEpochs[attempt.peerId];
              if (attempt.succeeded) {
                breaker.recordSuccess(
                  attempt.peerId,
                  expectedEpoch: expectedEpoch,
                );
              } else {
                breaker.recordFailure(
                  attempt.peerId,
                  expectedEpoch: expectedEpoch,
                );
                recordOffline(attempt.peerId);
              }
            }
            for (final peerId in acquiredEpochs.keys) {
              if (!attemptedPeerIds.contains(peerId)) {
                breaker.releaseDispatch(peerId);
              }
            }
            succeededChunkCount++;
            if (completedChunkSet.add(chunk.chunkId)) {
              completedChunkIds.add(chunk.chunkId);
            }
            completedNodeByChunkId[chunk.chunkId] = chunk.nodeId;
            if (result.executedOnPeer && result.succeededPeerId != null) {
              remoteChunkCount++;
              final winner = result.succeededPeerId!;
              peerDistribution[winner] = (peerDistribution[winner] ?? 0) + 1;
              completedPeerByChunkId[chunk.chunkId] = winner;
            } else if (result.fellBackToLocal) {
              localFallbackChunkCount++;
              completedPeerByChunkId[chunk.chunkId] = 'local';
            }
            final chunkOutcome = ComputeChunkFailoverOutcome(
              chunkIndex: i,
              chunkId: chunk.chunkId,
              nodeId: chunk.nodeId,
              succeeded: true,
              outcome: result,
              skippedOfflinePeerIds: skippedForChunk,
            );
            orderedOutcomes[i] = chunkOutcome;
            onChunkCompleted?.call(chunkOutcome);
          } catch (error) {
            for (final entry in orderedCandidates) {
              breaker.recordFailure(
                entry.peerId,
                expectedEpoch: acquiredEpochs[entry.peerId],
              );
              recordOffline(entry.peerId);
            }
            for (final peerId in acquiredEpochs.keys) {
              breaker.releaseDispatch(peerId);
            }
            failedChunkCount++;
            final chunkOutcome = ComputeChunkFailoverOutcome(
              chunkIndex: i,
              chunkId: chunk.chunkId,
              nodeId: chunk.nodeId,
              succeeded: false,
              errorCode: _classifyFailureCode(error),
              errorMessage: error.toString(),
              skippedOfflinePeerIds: skippedForChunk,
            );
            orderedOutcomes[i] = chunkOutcome;
            onChunkCompleted?.call(chunkOutcome);
            if (stopOnChunkFailure) {
              stopTriggered = true;
            }
          }
        } finally {
          inFlight--;
        }
      }
    }

    final workerCount = maxConcurrency < normalizedChunks.length
        ? maxConcurrency
        : normalizedChunks.length;
    await Future.wait(<Future<void>>[
      for (var w = 0; w < workerCount; w++) runWorker(),
    ]);

    final finalOutcomes = orderedOutcomes.whereType<ComputeChunkFailoverOutcome>().toList(growable: false);
    final peerIds = normalizedPeers.map((p) => p.peerId);

    return ComputeConcurrentBatchOutcome(
      batchOperationId: trimmedBatchOpId,
      allSucceeded:
          !batchCancelled &&
          failedChunkCount == 0 &&
          cancelledChunkCount == 0 &&
          succeededChunkCount == normalizedChunks.length,
      cancelled: batchCancelled,
      cancellationReason: batchCancelled ? cancellationToken?.reason : null,
      maxConcurrency: maxConcurrency,
      peakInFlight: peakInFlight,
      totalChunks: normalizedChunks.length,
      succeededChunkCount: succeededChunkCount,
      failedChunkCount: failedChunkCount,
      remoteChunkCount: remoteChunkCount,
      localFallbackChunkCount: localFallbackChunkCount,
      resumedSkippedChunkCount: resumedSkippedChunkCount,
      cancelledChunkCount: cancelledChunkCount,
      peerDistribution: Map<String, int>.unmodifiable(peerDistribution),
      offlinePeerIds: List<String>.unmodifiable(offlinePeers),
      recoveredPeerIds: breaker.recoveredPeerIds,
      circuitStates: breaker.snapshotStates(includePeers: peerIds),
      chunkOutcomes: List<ComputeChunkFailoverOutcome>.unmodifiable(
        finalOutcomes,
      ),
      checkpoint: ComputeBatchCheckpoint(
        batchOperationId: trimmedBatchOpId,
        completedChunkIds: List<String>.unmodifiable(completedChunkIds),
        completedPeerByChunkId: Map<String, String>.unmodifiable(
          completedPeerByChunkId,
        ),
        completedNodeByChunkId: Map<String, String>.unmodifiable(
          completedNodeByChunkId,
        ),
        offlinePeerIds: List<String>.unmodifiable(offlinePeers),
      ),
      snapshot: emitter.bridge.snapshot,
    );
  }


  /// Schedules a capability-aware bounded-concurrency batch across heterogeneous
  /// weighted peers with zero-wall-clock monotonic progress telemetry (Slice X41).
  ///
  /// Pre-dispatch policy and argument guards throw [StudioException] fail-closed
  /// before any network call or local fallback executes.
  Future<ComputeCapabilityBatchOutcome> runCapabilityAwareConcurrentBatch(
    List<ComputeWeightedPeerCandidate> peers,
    List<ComputeCapabilityChunkInput> chunks, {
    required List<ComputePeerCapabilityProfile> capabilityProfiles,
    required String batchOperationId,
    int maxConcurrency = 2,
    bool allowLocalFallback = true,
    bool stopOnChunkFailure = false,
    ComputePeerCircuitBreaker? circuitBreaker,
    ComputeBatchCancellationToken? cancellationToken,
    ComputeBatchCheckpoint? resumeFrom,
    List<Map<String, Object?>> peerCapabilityAdvertisements = const [],
    void Function(ComputeChunkFailoverOutcome outcome)? onChunkCompleted,
    void Function(ComputeBatchProgressSnapshot snapshot)? onProgress,
  }) async {
    final trimmedBatchOpId = batchOperationId.trim();
    if (trimmedBatchOpId.isEmpty ||
        peers.isEmpty ||
        chunks.isEmpty ||
        maxConcurrency < 1) {
      throw const StudioException(
        'INVALID_ARGUMENT',
        'batchOperationId, peers, chunks must be non-empty and maxConcurrency >= 1.',
      );
    }

    if (emitter.bridge.snapshot.directRtcAvailable) {
      throw const StudioException(
        'DIRECT_RTC_POLICY_DISABLED',
        'Direct RTC candidates are unavailable under hosted network policy.',
      );
    }

    for (final adv in peerCapabilityAdvertisements) {
      emitter.bridge.ingestPeerCapabilityAdvertisement(adv);
    }

    final profileByPeerId = <String, ComputePeerCapabilityProfile>{};
    for (final profile in capabilityProfiles) {
      final pid = profile.peerId.trim();
      if (pid.isEmpty) {
        throw const StudioException(
          'INVALID_ARGUMENT',
          'Each capability profile must have a non-empty peerId.',
        );
      }
      if (profile.directRtcAvailable) {
        throw const StudioException(
          'DIRECT_RTC_POLICY_DISABLED',
          'Direct RTC candidates are unavailable under hosted network policy.',
        );
      }
      if (profileByPeerId.containsKey(pid)) {
        throw StudioException(
          'INVALID_ARGUMENT',
          'Duplicate capability profile peerId: $pid.',
        );
      }
      profileByPeerId[pid] = profile;
    }

    final seenPeerIds = <String>{};
    final normalizedPeers =
        <({String peerId, ComputePeerFailoverCandidate raw, int weight})>[];
    for (final entry in peers) {
      final peerId = entry.candidate.peerId.trim();
      if (peerId.isEmpty || entry.weight < 1) {
        throw const StudioException(
          'INVALID_ARGUMENT',
          'Each weighted peer must have a non-empty peerId and weight >= 1.',
        );
      }
      if (!seenPeerIds.add(peerId)) {
        throw StudioException(
          'INVALID_ARGUMENT',
          'Duplicate weighted peerId: $peerId.',
        );
      }
      if (entry.candidate.invite['directRtcAvailable'] == true) {
        throw const StudioException(
          'DIRECT_RTC_POLICY_DISABLED',
          'Direct RTC candidates are unavailable under hosted network policy.',
        );
      }
      normalizedPeers.add((
        peerId: peerId,
        raw: entry.candidate,
        weight: entry.weight,
      ));
    }

    final normalizedChunks = <({
      String chunkId,
      String nodeId,
      String operationId,
      Set<String> requiredCapabilities,
    })>[];
    final seenChunkIds = <String>{};
    for (var i = 0; i < chunks.length; i++) {
      final c = chunks[i].chunk;
      final cid = c.chunkId.trim();
      final nid = c.nodeId.trim();
      if (cid.isEmpty || nid.isEmpty) {
        throw StudioException(
          'INVALID_ARGUMENT',
          'Chunk at index $i must have non-empty chunkId and nodeId.',
        );
      }
      if (!seenChunkIds.add(cid)) {
        throw StudioException('INVALID_ARGUMENT', 'Duplicate chunkId: $cid.');
      }
      final rawOpOverride = c.operationIdOverride;
      if (rawOpOverride != null && rawOpOverride.trim().isEmpty) {
        throw const StudioException(
          'INVALID_ARGUMENT',
          'Chunk operationIdOverride must be non-empty when provided.',
        );
      }
      final opId = rawOpOverride != null
          ? rawOpOverride.trim()
          : '$trimmedBatchOpId:$cid';
      final reqCaps = chunks[i].requiredCapabilities
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toSet();
      normalizedChunks.add((
        chunkId: cid,
        nodeId: nid,
        operationId: opId,
        requiredCapabilities: reqCaps,
      ));
    }

    if (resumeFrom != null) {
      if (resumeFrom.batchOperationId.trim() != trimmedBatchOpId) {
        throw StudioException(
          'CHECKPOINT_MISMATCH',
          'Checkpoint batchOperationId (${resumeFrom.batchOperationId}) does not '
          'match requested batchOperationId ($trimmedBatchOpId).',
        );
      }
      for (final chunk in normalizedChunks) {
        final recordedNode = resumeFrom.completedNodeByChunkId[chunk.chunkId];
        if (recordedNode != null && recordedNode != chunk.nodeId) {
          throw StudioException(
            'CHECKPOINT_MISMATCH',
            'Checkpoint nodeId ($recordedNode) for chunk ${chunk.chunkId} '
            'does not match requested nodeId (${chunk.nodeId}).',
          );
        }
      }
    }

    final breaker = circuitBreaker ?? ComputePeerCircuitBreaker();
    final peerIds = normalizedPeers.map((p) => p.peerId).toList(growable: false);
    final currentWeights = <String, int>{
      for (final peer in normalizedPeers) peer.peerId: 0,
    };
    final offlinePeers = <String>[];
    final offlinePeerSet = <String>{};
    void recordOffline(String peerId) {
      if (offlinePeerSet.add(peerId)) {
        offlinePeers.add(peerId);
      }
    }

    final completedChunkIds = <String>[];
    final completedChunkSet = <String>{};
    final completedPeerByChunkId = <String, String>{};
    final completedNodeByChunkId = <String, String>{};
    if (resumeFrom != null) {
      for (final cid in resumeFrom.completedChunkIds) {
        if (completedChunkSet.add(cid)) {
          completedChunkIds.add(cid);
          final recordedPeer = resumeFrom.completedPeerByChunkId[cid];
          if (recordedPeer != null && recordedPeer.isNotEmpty) {
            completedPeerByChunkId[cid] = recordedPeer;
          }
          final recordedNode = resumeFrom.completedNodeByChunkId[cid];
          if (recordedNode != null && recordedNode.isNotEmpty) {
            completedNodeByChunkId[cid] = recordedNode;
          }
        }
      }
    }

    final peerDistribution = <String, int>{};
    final capabilityFilteredByChunkId = <String, List<String>>{};
    final progressSnapshots = <ComputeBatchProgressSnapshot>[];
    final orderedOutcomes = List<ComputeChunkFailoverOutcome?>.filled(
      normalizedChunks.length,
      null,
    );
    var succeededChunkCount = 0;
    var failedChunkCount = 0;
    var remoteChunkCount = 0;
    var localFallbackChunkCount = 0;
    var resumedSkippedChunkCount = 0;
    var cancelledChunkCount = 0;
    var batchCancelled = false;
    var stopTriggered = false;
    var inFlight = 0;
    var peakInFlight = 0;
    var nextIndex = 0;
    var telemetrySequence = 0;

    void emitProgress() {
      telemetrySequence++;
      final rawStates = breaker.snapshotStates(includePeers: peerIds);
      final snap = ComputeBatchProgressSnapshot(
        batchOperationId: trimmedBatchOpId,
        sequence: telemetrySequence,
        totalChunks: normalizedChunks.length,
        completedChunks: succeededChunkCount,
        failedChunks: failedChunkCount,
        inFlightChunks: inFlight,
        remoteChunks: remoteChunkCount,
        localFallbackChunks: localFallbackChunkCount,
        resumedSkippedChunks: resumedSkippedChunkCount,
        cancelledChunks: cancelledChunkCount,
        circuitStates: Map<String, String>.unmodifiable(rawStates),
        directRtcAvailable: false,
      );
      progressSnapshots.add(snap);
      onProgress?.call(snap);
    }

    Future<void> runWorker() async {
      while (true) {
        if (stopTriggered || nextIndex >= normalizedChunks.length) {
          return;
        }
        final i = nextIndex++;
        final chunk = normalizedChunks[i];

        if (completedChunkSet.contains(chunk.chunkId)) {
          capabilityFilteredByChunkId[chunk.chunkId] = const <String>[];
          resumedSkippedChunkCount++;
          succeededChunkCount++;
          final resumedOutcome = ComputeChunkFailoverOutcome(
            chunkIndex: i,
            chunkId: chunk.chunkId,
            nodeId: chunk.nodeId,
            succeeded: true,
            skippedOfflinePeerIds: breaker.openPeerIds,
          );
          orderedOutcomes[i] = resumedOutcome;
          onChunkCompleted?.call(resumedOutcome);
          emitProgress();
          continue;
        }

        if (cancellationToken?.isCancelled ?? false) {
          capabilityFilteredByChunkId[chunk.chunkId] = const <String>[];
          batchCancelled = true;
          cancelledChunkCount++;
          final cancelledOutcome = ComputeChunkFailoverOutcome(
            chunkIndex: i,
            chunkId: chunk.chunkId,
            nodeId: chunk.nodeId,
            succeeded: false,
            errorCode: 'BATCH_CANCELLED',
            errorMessage:
                cancellationToken?.reason ?? 'Batch compute was cancelled.',
            skippedOfflinePeerIds: breaker.openPeerIds,
          );
          orderedOutcomes[i] = cancelledOutcome;
          onChunkCompleted?.call(cancelledOutcome);
          emitProgress();
          continue;
        }

        inFlight++;
        if (inFlight > peakInFlight) {
          peakInFlight = inFlight;
        }
        emitProgress();

        try {
          breaker.advanceTick();

          final capablePeers =
              <({String peerId, ComputePeerFailoverCandidate raw, int weight})>[];
          final filteredPeerIds = <String>[];
          for (final p in normalizedPeers) {
            final profile = profileByPeerId[p.peerId];
            final gplBlocked = profile?.gplBlocked ?? false;
            final peerCaps = profile?.capabilities ?? const <String>{};
            final matchesCaps =
                chunk.requiredCapabilities.isEmpty ||
                peerCaps.containsAll(chunk.requiredCapabilities);
            if (gplBlocked || !matchesCaps) {
              filteredPeerIds.add(p.peerId);
            } else {
              capablePeers.add(p);
            }
          }
          capabilityFilteredByChunkId[chunk.chunkId] = List<String>.unmodifiable(
            filteredPeerIds,
          );

          final dispatchable =
              <({String peerId, ComputePeerFailoverCandidate raw, int weight})>[];
          final skippedForChunk = <String>[];
          final acquiredEpochs = <String, int>{};
          for (final p in capablePeers) {
            final epoch = breaker.tryAcquireDispatch(p.peerId);
            if (epoch != null) {
              dispatchable.add(p);
              acquiredEpochs[p.peerId] = epoch;
            } else {
              skippedForChunk.add(p.peerId);
            }
          }

          if (dispatchable.isEmpty) {
            final noCapable = capablePeers.isEmpty;
            final reasonCode = noCapable
                ? 'NO_CAPABLE_PEER'
                : 'ALL_PEERS_CIRCUIT_OPEN';
            final reasonMessage = noCapable
                ? 'No compliant peer satisfies required capabilities for chunk ${chunk.chunkId}.'
                : 'All capable peers have open circuit breakers for chunk ${chunk.chunkId}.';
            if (allowLocalFallback) {
              final localDigest = await emitter.runLocalNodeAndEmit(chunk.nodeId);
              succeededChunkCount++;
              localFallbackChunkCount++;
              if (completedChunkSet.add(chunk.chunkId)) {
                completedChunkIds.add(chunk.chunkId);
              }
              completedPeerByChunkId[chunk.chunkId] = 'local';
              completedNodeByChunkId[chunk.chunkId] = chunk.nodeId;
              final localOutcome = ComputeChunkFailoverOutcome(
                chunkIndex: i,
                chunkId: chunk.chunkId,
                nodeId: chunk.nodeId,
                succeeded: true,
                outcome: ComputeFailoverOutcome(
                  nodeId: chunk.nodeId,
                  digest: localDigest,
                  executedOnPeer: false,
                  fellBackToLocal: true,
                  peerFailureCode: reasonCode,
                  peerFailureMessage: reasonMessage,
                  snapshot: emitter.bridge.snapshot,
                ),
                skippedOfflinePeerIds: skippedForChunk,
              );
              orderedOutcomes[i] = localOutcome;
              onChunkCompleted?.call(localOutcome);
            } else {
              failedChunkCount++;
              final failOutcome = ComputeChunkFailoverOutcome(
                chunkIndex: i,
                chunkId: chunk.chunkId,
                nodeId: chunk.nodeId,
                succeeded: false,
                errorCode: reasonCode,
                errorMessage: reasonMessage,
                skippedOfflinePeerIds: skippedForChunk,
              );
              orderedOutcomes[i] = failOutcome;
              onChunkCompleted?.call(failOutcome);
              if (stopOnChunkFailure) {
                stopTriggered = true;
              }
            }
            continue;
          }

          var totalWeight = 0;
          for (final p in dispatchable) {
            totalWeight += p.weight;
            currentWeights[p.peerId] =
                (currentWeights[p.peerId] ?? 0) + p.weight;
          }
          var primary = dispatchable.first;
          var bestWeight = currentWeights[primary.peerId]!;
          for (var j = 1; j < dispatchable.length; j++) {
            final candidate = dispatchable[j];
            final cw = currentWeights[candidate.peerId]!;
            if (cw > bestWeight) {
              bestWeight = cw;
              primary = candidate;
            }
          }
          currentWeights[primary.peerId] = bestWeight - totalWeight;

          final backups = dispatchable
              .where((p) => p.peerId != primary.peerId)
              .toList(growable: true)
            ..sort((a, b) => b.weight.compareTo(a.weight));
          final orderedCandidates = <ComputePeerFailoverCandidate>[
            ComputePeerFailoverCandidate(
              peerId: primary.peerId,
              client: primary.raw.client,
              invite: primary.raw.invite,
            ),
            for (final backup in backups)
              ComputePeerFailoverCandidate(
                peerId: backup.peerId,
                client: backup.raw.client,
                invite: backup.raw.invite,
              ),
          ];

          try {
            final result = await runMultiPeerDigestWithFailover(
              orderedCandidates,
              chunk.nodeId,
              operationId: chunk.operationId,
              allowLocalFallback: allowLocalFallback,
            );
            final attemptedPeerIds = <String>{};
            for (final attempt in result.attempts) {
              attemptedPeerIds.add(attempt.peerId);
              final expectedEpoch = acquiredEpochs[attempt.peerId];
              if (attempt.succeeded) {
                breaker.recordSuccess(
                  attempt.peerId,
                  expectedEpoch: expectedEpoch,
                );
              } else {
                breaker.recordFailure(
                  attempt.peerId,
                  expectedEpoch: expectedEpoch,
                );
                recordOffline(attempt.peerId);
              }
            }
            for (final peerId in acquiredEpochs.keys) {
              if (!attemptedPeerIds.contains(peerId)) {
                breaker.releaseDispatch(peerId);
              }
            }
            succeededChunkCount++;
            if (completedChunkSet.add(chunk.chunkId)) {
              completedChunkIds.add(chunk.chunkId);
            }
            completedNodeByChunkId[chunk.chunkId] = chunk.nodeId;
            if (result.executedOnPeer && result.succeededPeerId != null) {
              remoteChunkCount++;
              final winner = result.succeededPeerId!;
              peerDistribution[winner] = (peerDistribution[winner] ?? 0) + 1;
              completedPeerByChunkId[chunk.chunkId] = winner;
            } else if (result.fellBackToLocal) {
              localFallbackChunkCount++;
              completedPeerByChunkId[chunk.chunkId] = 'local';
            }
            final chunkOutcome = ComputeChunkFailoverOutcome(
              chunkIndex: i,
              chunkId: chunk.chunkId,
              nodeId: chunk.nodeId,
              succeeded: true,
              outcome: result,
              skippedOfflinePeerIds: skippedForChunk,
            );
            orderedOutcomes[i] = chunkOutcome;
            onChunkCompleted?.call(chunkOutcome);
          } catch (error) {
            for (final entry in orderedCandidates) {
              breaker.recordFailure(
                entry.peerId,
                expectedEpoch: acquiredEpochs[entry.peerId],
              );
              recordOffline(entry.peerId);
            }
            for (final peerId in acquiredEpochs.keys) {
              breaker.releaseDispatch(peerId);
            }
            failedChunkCount++;
            final chunkOutcome = ComputeChunkFailoverOutcome(
              chunkIndex: i,
              chunkId: chunk.chunkId,
              nodeId: chunk.nodeId,
              succeeded: false,
              errorCode: _classifyFailureCode(error),
              errorMessage: error.toString(),
              skippedOfflinePeerIds: skippedForChunk,
            );
            orderedOutcomes[i] = chunkOutcome;
            onChunkCompleted?.call(chunkOutcome);
            if (stopOnChunkFailure) {
              stopTriggered = true;
            }
          }
        } finally {
          inFlight--;
          emitProgress();
        }
      }
    }

    final workerCount = maxConcurrency < normalizedChunks.length
        ? maxConcurrency
        : normalizedChunks.length;
    await Future.wait(<Future<void>>[
      for (var w = 0; w < workerCount; w++) runWorker(),
    ]);

    final finalOutcomes = orderedOutcomes
        .whereType<ComputeChunkFailoverOutcome>()
        .toList(growable: false);

    return ComputeCapabilityBatchOutcome(
      batchOperationId: trimmedBatchOpId,
      allSucceeded:
          !batchCancelled &&
          failedChunkCount == 0 &&
          cancelledChunkCount == 0 &&
          succeededChunkCount == normalizedChunks.length,
      cancelled: batchCancelled,
      cancellationReason: batchCancelled ? cancellationToken?.reason : null,
      maxConcurrency: maxConcurrency,
      peakInFlight: peakInFlight,
      totalChunks: normalizedChunks.length,
      succeededChunkCount: succeededChunkCount,
      failedChunkCount: failedChunkCount,
      remoteChunkCount: remoteChunkCount,
      localFallbackChunkCount: localFallbackChunkCount,
      resumedSkippedChunkCount: resumedSkippedChunkCount,
      cancelledChunkCount: cancelledChunkCount,
      peerDistribution: Map<String, int>.unmodifiable(peerDistribution),
      offlinePeerIds: List<String>.unmodifiable(offlinePeers),
      recoveredPeerIds: breaker.recoveredPeerIds,
      circuitStates: breaker.snapshotStates(includePeers: peerIds),
      chunkOutcomes: List<ComputeChunkFailoverOutcome>.unmodifiable(
        finalOutcomes,
      ),
      checkpoint: ComputeBatchCheckpoint(
        batchOperationId: trimmedBatchOpId,
        completedChunkIds: List<String>.unmodifiable(completedChunkIds),
        completedPeerByChunkId: Map<String, String>.unmodifiable(
          completedPeerByChunkId,
        ),
        completedNodeByChunkId: Map<String, String>.unmodifiable(
          completedNodeByChunkId,
        ),
        offlinePeerIds: List<String>.unmodifiable(offlinePeers),
      ),
      capabilityFilteredByChunkId: Map<String, List<String>>.unmodifiable(
        capabilityFilteredByChunkId,
      ),
      progressSnapshots: List<ComputeBatchProgressSnapshot>.unmodifiable(
        progressSnapshots,
      ),
      snapshot: emitter.bridge.snapshot,
    );
  }

  /// Recovers a persisted [ComputeSessionCoordinator] from [repository],
  /// rebinds it to a fresh [ComputeScheduleLiveBridge] and
  /// [ComputeLiveEventEmitter], validates any [peerCapabilityAdvertisements],
  /// and emits the recovered snapshot.
  ///
  /// If any advertisement violates policy (for example forged
  /// `directRtcAvailable: true`), closes the recovered coordinator/emitter
  /// before rethrowing fail-closed.
  static Future<ComputeLiveFailoverRunner> recoverSession(
    DocumentRepository repository,
    String projectId, {
    required String sessionId,
    required String planHash,
    required String ownerFingerprint,
    void Function(ComputeLiveScheduleSnapshot snapshot)? onSnapshot,
    List<Map<String, Object?>> peerCapabilityAdvertisements = const [],
  }) async {
    final recovered = ComputeSessionCoordinator.recover(
      repository,
      projectId,
      sessionId: sessionId,
      planHash: planHash,
      ownerFingerprint: ownerFingerprint,
    );
    final bridge = ComputeScheduleLiveBridge(recovered, onSnapshot: onSnapshot);
    final emitter = ComputeLiveEventEmitter(bridge);
    try {
      for (final adv in peerCapabilityAdvertisements) {
        bridge.ingestPeerCapabilityAdvertisement(adv);
      }
      emitter.emitCurrentSnapshot();
      return ComputeLiveFailoverRunner(emitter);
    } catch (_) {
      await emitter.close();
      await recovered.close();
      rethrow;
    }
  }

  static bool _isRecoverablePeerTransportFailure(Object error) {
    if (error is StudioException) {
      if (error.code == 'DIRECT_RTC_POLICY_DISABLED' ||
          error.code == 'INVALID_ARGUMENT') {
        return false;
      }
      return true;
    }
    return error is SocketException ||
        error is HandshakeException ||
        error is TlsException ||
        error is TimeoutException ||
        error is HttpException ||
        error is IOException;
  }

  static String _classifyFailureCode(Object error) {
    if (error is StudioException) {
      return error.code;
    }
    if (error is TimeoutException) {
      return 'PEER_TIMEOUT';
    }
    return 'PEER_TRANSPORT_FAILURE';
  }

  static String _extractDigest(Map<String, dynamic> result) {
    final direct = result['digest'];
    if (direct is String && direct.isNotEmpty) {
      return direct;
    }
    final nested = result['result'];
    if (nested is Map && nested['digest'] is String) {
      return nested['digest'] as String;
    }
    return result.toString();
  }
}
