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
