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
    this.peerFailureCode,
    this.peerFailureMessage,
  });

  final String nodeId;
  final String digest;
  final bool executedOnPeer;
  final bool fellBackToLocal;
  final String? attemptedPeerId;
  final String? peerFailureCode;
  final String? peerFailureMessage;
  final ComputeLiveScheduleSnapshot snapshot;

  Map<String, Object?> toJson() => <String, Object?>{
    'nodeId': nodeId,
    'digest': digest,
    'executedOnPeer': executedOnPeer,
    'fellBackToLocal': fellBackToLocal,
    'attemptedPeerId': attemptedPeerId,
    'peerFailureCode': peerFailureCode,
    'peerFailureMessage': peerFailureMessage,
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
