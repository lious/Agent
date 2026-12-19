import 'dart:convert';

import 'package:crypto/crypto.dart' as crypto;

import 'compute_session_diagnostics_remote_receiver.dart';

/// Deterministic liveness classification of a remote peer's latest diagnostics
/// envelope evaluated against an explicitly injected [nowMs] clock reading.
enum ComputePeerDiagnosticsLiveness {
  fresh,
  stale,
  clockSkewed,
}

/// Overall fleet health of a same-session cross-device compute session.
enum ComputeSessionFleetHealth {
  empty,
  healthy,
  degraded,
}

/// Immutable per-peer diagnostics summary inside a
/// [ComputeSessionDiagnosticsFleetSummary].
final class ComputePeerDiagnosticsSummary {
  const ComputePeerDiagnosticsSummary({
    required this.senderPeerId,
    required this.sequenceNumber,
    required this.emittedAtMs,
    required this.ageMs,
    required this.liveness,
    required this.snapshotDigest,
    required this.directRtcAvailable,
    required this.hasPolicyViolation,
  });

  final String senderPeerId;
  final int sequenceNumber;
  final int emittedAtMs;
  final int ageMs;
  final ComputePeerDiagnosticsLiveness liveness;
  final String snapshotDigest;
  final bool directRtcAvailable;
  final bool hasPolicyViolation;

  Map<String, Object?> toJson() => <String, Object?>{
        'senderPeerId': senderPeerId,
        'sequenceNumber': sequenceNumber,
        'emittedAtMs': emittedAtMs,
        'ageMs': ageMs,
        'liveness': liveness.name,
        'snapshotDigest': snapshotDigest,
        'directRtcAvailable': directRtcAvailable,
        'hasPolicyViolation': hasPolicyViolation,
      };
}

/// Immutable, deterministically ordered, SHA-256 tamper-evident fleet summary
/// aggregated from [ComputeSessionDiagnosticsRemoteState].
final class ComputeSessionDiagnosticsFleetSummary {
  static const String schemaId =
      'studio.computeSessionDiagnosticsFleetSummary.v1';

  ComputeSessionDiagnosticsFleetSummary._({
    required this.schemaVersion,
    required this.sessionId,
    required this.evaluatedAtMs,
    required this.staleAfterMs,
    required this.maxFutureSkewMs,
    required this.receiverClosed,
    required this.acceptedEnvelopeCount,
    required this.rejectedEnvelopeCount,
    required this.totalPeerCount,
    required this.freshPeerCount,
    required this.stalePeerCount,
    required this.clockSkewedPeerCount,
    required this.policyViolationCount,
    required this.fleetHealth,
    required List<ComputePeerDiagnosticsSummary> peers,
    required this.summaryDigest,
  }) : peers = List<ComputePeerDiagnosticsSummary>.unmodifiable(peers);

  final String schemaVersion;
  final String sessionId;
  final int evaluatedAtMs;
  final int staleAfterMs;
  final int maxFutureSkewMs;
  final bool receiverClosed;
  final int acceptedEnvelopeCount;
  final int rejectedEnvelopeCount;
  final int totalPeerCount;
  final int freshPeerCount;
  final int stalePeerCount;
  final int clockSkewedPeerCount;
  final int policyViolationCount;

  /// Hard-locked policy invariant: direct RTC candidates remain unavailable
  /// under managed network policy. Any peer claiming otherwise is surfaced
  /// via [policyViolationCount] and [fleetHealth] == [ComputeSessionFleetHealth.degraded].
  bool get directRtcAvailable => false;

  final ComputeSessionFleetHealth fleetHealth;
  final List<ComputePeerDiagnosticsSummary> peers;
  final String summaryDigest;

  Map<String, Object?> _canonicalBodyJson() => <String, Object?>{
        'schemaVersion': schemaVersion,
        'sessionId': sessionId,
        'evaluatedAtMs': evaluatedAtMs,
        'staleAfterMs': staleAfterMs,
        'maxFutureSkewMs': maxFutureSkewMs,
        'receiverClosed': receiverClosed,
        'acceptedEnvelopeCount': acceptedEnvelopeCount,
        'rejectedEnvelopeCount': rejectedEnvelopeCount,
        'totalPeerCount': totalPeerCount,
        'freshPeerCount': freshPeerCount,
        'stalePeerCount': stalePeerCount,
        'clockSkewedPeerCount': clockSkewedPeerCount,
        'policyViolationCount': policyViolationCount,
        'directRtcAvailable': directRtcAvailable,
        'fleetHealth': fleetHealth.name,
        'peers': peers.map((peer) => peer.toJson()).toList(growable: false),
      };

  Map<String, Object?> toJson() => <String, Object?>{
        ..._canonicalBodyJson(),
        'summaryDigest': summaryDigest,
      };
}

/// Pure-Dart Web-safe stateless fleet diagnostics aggregator.
abstract final class ComputeSessionDiagnosticsFleetAggregator {
  static const int defaultStaleAfterMs = 15000;
  static const int defaultMaxFutureSkewMs = 2000;

  static ComputePeerDiagnosticsSummary evaluatePeer({
    required String senderPeerId,
    required int sequenceNumber,
    required int emittedAtMs,
    required String snapshotDigest,
    required Map<String, Object?> snapshotJson,
    required int nowMs,
    int staleAfterMs = defaultStaleAfterMs,
    int maxFutureSkewMs = defaultMaxFutureSkewMs,
  }) {
    _validateTimingArgs(
      nowMs: nowMs,
      staleAfterMs: staleAfterMs,
      maxFutureSkewMs: maxFutureSkewMs,
    );
    final normalizedPeer = senderPeerId.trim();
    if (normalizedPeer.isEmpty) {
      throw ArgumentError.value(
        senderPeerId,
        'senderPeerId',
        'senderPeerId must be non-empty.',
      );
    }

    final deltaMs = nowMs - emittedAtMs;
    final ComputePeerDiagnosticsLiveness liveness;
    if (deltaMs < -maxFutureSkewMs) {
      liveness = ComputePeerDiagnosticsLiveness.clockSkewed;
    } else if (deltaMs > staleAfterMs) {
      liveness = ComputePeerDiagnosticsLiveness.stale;
    } else {
      liveness = ComputePeerDiagnosticsLiveness.fresh;
    }

    final rawDirectRtc = snapshotJson['directRtcAvailable'];
    final peerClaimsDirectRtc = rawDirectRtc is bool ? rawDirectRtc : true;
    final hasPolicyViolation = rawDirectRtc != false;

    return ComputePeerDiagnosticsSummary(
      senderPeerId: normalizedPeer,
      sequenceNumber: sequenceNumber,
      emittedAtMs: emittedAtMs,
      ageMs: deltaMs,
      liveness: liveness,
      snapshotDigest: snapshotDigest,
      directRtcAvailable: peerClaimsDirectRtc,
      hasPolicyViolation: hasPolicyViolation,
    );
  }

  static ComputeSessionDiagnosticsFleetSummary aggregate(
    ComputeSessionDiagnosticsRemoteState remoteState, {
    required int nowMs,
    int staleAfterMs = defaultStaleAfterMs,
    int maxFutureSkewMs = defaultMaxFutureSkewMs,
  }) {
    _validateTimingArgs(
      nowMs: nowMs,
      staleAfterMs: staleAfterMs,
      maxFutureSkewMs: maxFutureSkewMs,
    );

    final evaluatedPeers = remoteState.latestBySender.values
        .map(
          (envelope) => evaluatePeer(
            senderPeerId: envelope.senderPeerId,
            sequenceNumber: envelope.sequenceNumber,
            emittedAtMs: envelope.emittedAtMs,
            snapshotDigest: envelope.snapshotDigest,
            snapshotJson: envelope.snapshotJson,
            nowMs: nowMs,
            staleAfterMs: staleAfterMs,
            maxFutureSkewMs: maxFutureSkewMs,
          ),
        )
        .toList(growable: false);

    return aggregatePeers(
      sessionId: remoteState.sessionId,
      peers: evaluatedPeers,
      acceptedEnvelopeCount: remoteState.acceptedEnvelopeCount,
      rejectedEnvelopeCount: remoteState.rejectedEnvelopeCount,
      receiverClosed: remoteState.isClosed,
      nowMs: nowMs,
      staleAfterMs: staleAfterMs,
      maxFutureSkewMs: maxFutureSkewMs,
    );
  }

  static ComputeSessionDiagnosticsFleetSummary aggregatePeers({
    required String sessionId,
    required List<ComputePeerDiagnosticsSummary> peers,
    required int acceptedEnvelopeCount,
    required int rejectedEnvelopeCount,
    required bool receiverClosed,
    required int nowMs,
    int staleAfterMs = defaultStaleAfterMs,
    int maxFutureSkewMs = defaultMaxFutureSkewMs,
  }) {
    _validateTimingArgs(
      nowMs: nowMs,
      staleAfterMs: staleAfterMs,
      maxFutureSkewMs: maxFutureSkewMs,
    );
    final normalizedSessionId = sessionId.trim();
    if (normalizedSessionId.isEmpty) {
      throw ArgumentError.value(
        sessionId,
        'sessionId',
        'sessionId must be non-empty.',
      );
    }

    final sortedPeers = List<ComputePeerDiagnosticsSummary>.from(peers)
      ..sort((a, b) => a.senderPeerId.compareTo(b.senderPeerId));

    var freshCount = 0;
    var staleCount = 0;
    var clockSkewedCount = 0;
    var policyViolationCount = 0;

    for (final peer in sortedPeers) {
      switch (peer.liveness) {
        case ComputePeerDiagnosticsLiveness.fresh:
          freshCount += 1;
        case ComputePeerDiagnosticsLiveness.stale:
          staleCount += 1;
        case ComputePeerDiagnosticsLiveness.clockSkewed:
          clockSkewedCount += 1;
      }
      if (peer.hasPolicyViolation) {
        policyViolationCount += 1;
      }
    }

    final ComputeSessionFleetHealth fleetHealth;
    if (sortedPeers.isEmpty) {
      fleetHealth = ComputeSessionFleetHealth.empty;
    } else if (staleCount > 0 ||
        clockSkewedCount > 0 ||
        policyViolationCount > 0 ||
        receiverClosed) {
      fleetHealth = ComputeSessionFleetHealth.degraded;
    } else {
      fleetHealth = ComputeSessionFleetHealth.healthy;
    }

    final canonicalBody = <String, Object?>{
      'schemaVersion': ComputeSessionDiagnosticsFleetSummary.schemaId,
      'sessionId': normalizedSessionId,
      'evaluatedAtMs': nowMs,
      'staleAfterMs': staleAfterMs,
      'maxFutureSkewMs': maxFutureSkewMs,
      'receiverClosed': receiverClosed,
      'acceptedEnvelopeCount': acceptedEnvelopeCount,
      'rejectedEnvelopeCount': rejectedEnvelopeCount,
      'totalPeerCount': sortedPeers.length,
      'freshPeerCount': freshCount,
      'stalePeerCount': staleCount,
      'clockSkewedPeerCount': clockSkewedCount,
      'policyViolationCount': policyViolationCount,
      'directRtcAvailable': false,
      'fleetHealth': fleetHealth.name,
      'peers': sortedPeers.map((peer) => peer.toJson()).toList(growable: false),
    };
    final digest =
        crypto.sha256.convert(utf8.encode(jsonEncode(canonicalBody))).toString();

    return ComputeSessionDiagnosticsFleetSummary._(
      schemaVersion: ComputeSessionDiagnosticsFleetSummary.schemaId,
      sessionId: normalizedSessionId,
      evaluatedAtMs: nowMs,
      staleAfterMs: staleAfterMs,
      maxFutureSkewMs: maxFutureSkewMs,
      receiverClosed: receiverClosed,
      acceptedEnvelopeCount: acceptedEnvelopeCount,
      rejectedEnvelopeCount: rejectedEnvelopeCount,
      totalPeerCount: sortedPeers.length,
      freshPeerCount: freshCount,
      stalePeerCount: staleCount,
      clockSkewedPeerCount: clockSkewedCount,
      policyViolationCount: policyViolationCount,
      fleetHealth: fleetHealth,
      peers: sortedPeers,
      summaryDigest: digest,
    );
  }

  static void _validateTimingArgs({
    required int nowMs,
    required int staleAfterMs,
    required int maxFutureSkewMs,
  }) {
    if (nowMs < 0) {
      throw ArgumentError.value(nowMs, 'nowMs', 'nowMs must be >= 0.');
    }
    if (staleAfterMs < 0) {
      throw ArgumentError.value(
        staleAfterMs,
        'staleAfterMs',
        'staleAfterMs must be >= 0.',
      );
    }
    if (maxFutureSkewMs < 0) {
      throw ArgumentError.value(
        maxFutureSkewMs,
        'maxFutureSkewMs',
        'maxFutureSkewMs must be >= 0.',
      );
    }
  }
}
