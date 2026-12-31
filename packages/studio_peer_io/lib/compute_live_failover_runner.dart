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
