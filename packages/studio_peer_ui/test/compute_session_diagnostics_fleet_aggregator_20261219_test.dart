import 'dart:convert';

import 'package:crypto/crypto.dart' as crypto;
import 'package:flutter_test/flutter_test.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_session_coordinator.dart';
import 'package:studio_peer_ui/compute_session_diagnostics_adapter.dart';
import 'package:studio_peer_ui/compute_session_diagnostics_fleet_aggregator.dart';
import 'package:studio_peer_ui/compute_session_diagnostics_remote_receiver.dart';
import 'package:studio_peer_ui/compute_session_diagnostics_wire_codec.dart';

Map<String, Object?> _peerAdv(String peerId) => <String, Object?>{
      'schema': 'studio.hwCodecCapability.v1',
      'deviceId': peerId,
      'directRtcAvailable': false,
      'hasAnyRealDeviceVerification': false,
      'platforms': const <Map<String, Object?>>[
        <String, Object?>{'lgplPolicyVerdict': 'lgplHardware'},
        <String, Object?>{'lgplPolicyVerdict': 'lgplCpuFallback'},
      ],
    };

Map<String, Object?> _wireEnvelope({
  required String sessionId,
  required String senderPeerId,
  required int sequenceNumber,
  required int emittedAtMs,
  int snapshotAtMs = 1766112000000,
}) {
  final coordinator = ComputeSessionCoordinator(
    sessionId: sessionId,
    localRole: ComputeSessionRole.coordinator,
  );
  coordinator.ingestPeerAdvertisement(
    _peerAdv(senderPeerId),
    online: true,
    acceptsRemoteJobs: true,
    maxConcurrentJobs: 2,
  );
  final snapshot = ComputeSessionDiagnosticsAdapter.project(
    coordinator: coordinator,
    telemetry: ComputeSessionTelemetryInputs(snapshotAtMs: snapshotAtMs),
  );
  final envelope = ComputeSessionDiagnosticsWireCodec.encode(
    snapshot: snapshot,
    senderPeerId: senderPeerId,
    sequenceNumber: sequenceNumber,
    emittedAtMs: emittedAtMs,
  );
  return Map<String, Object?>.from(
    jsonDecode(jsonEncode(envelope.toJson())) as Map,
  );
}

void main() {
  group(
    'XD10 Batch 32 ComputeSessionDiagnosticsFleetAggregator (2026-12-19)',
    () {
      test(
        'T1: empty state is empty; multi-peer ingestion in any order yields sorted healthy summary with identical SHA-256 digest',
        () async {
          final rEmpty = ComputeSessionDiagnosticsRemoteReceiver(
            sessionId: 'sess-b32',
          );
          final emptySummary = ComputeSessionDiagnosticsFleetAggregator
              .aggregate(rEmpty.state, nowMs: 10000);
          expect(emptySummary.schemaVersion,
              ComputeSessionDiagnosticsFleetSummary.schemaId);
          expect(emptySummary.sessionId, 'sess-b32');
          expect(emptySummary.fleetHealth, ComputeSessionFleetHealth.empty);
          expect(emptySummary.totalPeerCount, 0);
          expect(emptySummary.freshPeerCount, 0);
          expect(emptySummary.stalePeerCount, 0);
          expect(emptySummary.clockSkewedPeerCount, 0);
          expect(emptySummary.policyViolationCount, 0);
          expect(emptySummary.directRtcAvailable, isFalse);
          expect(emptySummary.peers, isEmpty);
          expect(
            RegExp(r'^[0-9a-f]{64}$').hasMatch(emptySummary.summaryDigest),
            isTrue,
          );
          await rEmpty.close();

          final r1 = ComputeSessionDiagnosticsRemoteReceiver(
            sessionId: 'sess-b32',
          );
          final r2 = ComputeSessionDiagnosticsRemoteReceiver(
            sessionId: 'sess-b32',
          );

          final envZ = _wireEnvelope(
            sessionId: 'sess-b32',
            senderPeerId: 'peer-z',
            sequenceNumber: 1,
            emittedAtMs: 9000,
          );
          final envA = _wireEnvelope(
            sessionId: 'sess-b32',
            senderPeerId: 'peer-a',
            sequenceNumber: 1,
            emittedAtMs: 9500,
          );
          final envM = _wireEnvelope(
            sessionId: 'sess-b32',
            senderPeerId: 'peer-m',
            sequenceNumber: 1,
            emittedAtMs: 9200,
          );

          r1.ingestWireMap(envZ);
          r1.ingestWireMap(envA);
          r1.ingestWireMap(envM);

          r2.ingestWireMap(envA);
          r2.ingestWireMap(envM);
          r2.ingestWireMap(envZ);

          final s1 = ComputeSessionDiagnosticsFleetAggregator.aggregate(
            r1.state,
            nowMs: 10000,
          );
          final s2 = ComputeSessionDiagnosticsFleetAggregator.aggregate(
            r2.state,
            nowMs: 10000,
          );

          expect(
            s1.peers.map((p) => p.senderPeerId).toList(),
            equals(<String>['peer-a', 'peer-m', 'peer-z']),
          );
          expect(s1.fleetHealth, ComputeSessionFleetHealth.healthy);
          expect(s1.totalPeerCount, 3);
          expect(s1.freshPeerCount, 3);
          expect(s1.stalePeerCount, 0);
          expect(s1.clockSkewedPeerCount, 0);
          expect(s1.policyViolationCount, 0);
          expect(s1.directRtcAvailable, isFalse);
          expect(s1.summaryDigest, equals(s2.summaryDigest));

          await r1.close();
          await r2.close();
        },
      );

      test(
        'T2: freshness, stale, clock-skew exact boundaries and closed receiver downgrade fleetHealth to degraded',
        () async {
          final receiver = ComputeSessionDiagnosticsRemoteReceiver(
            sessionId: 'sess-b32-bounds',
          );
          receiver.ingestWireMap(
            _wireEnvelope(
              sessionId: 'sess-b32-bounds',
              senderPeerId: 'peer-exact-stale',
              sequenceNumber: 1,
              emittedAtMs: 10000,
            ),
          );
          receiver.ingestWireMap(
            _wireEnvelope(
              sessionId: 'sess-b32-bounds',
              senderPeerId: 'peer-exact-future',
              sequenceNumber: 1,
              emittedAtMs: 27000,
            ),
          );

          // nowMs = 25000, staleAfterMs = 15000, maxFutureSkewMs = 2000
          // peer-exact-stale: delta = 15000 -> fresh
          // peer-exact-future: delta = -2000 -> fresh
          final atBoundary = ComputeSessionDiagnosticsFleetAggregator.aggregate(
            receiver.state,
            nowMs: 25000,
            staleAfterMs: 15000,
            maxFutureSkewMs: 2000,
          );
          expect(atBoundary.fleetHealth, ComputeSessionFleetHealth.healthy);
          expect(atBoundary.freshPeerCount, 2);
          expect(atBoundary.stalePeerCount, 0);
          expect(atBoundary.clockSkewedPeerCount, 0);

          // nowMs = 25001 -> peer-exact-stale becomes stale (delta = 15001)
          final staleSummary =
              ComputeSessionDiagnosticsFleetAggregator.aggregate(
            receiver.state,
            nowMs: 25001,
            staleAfterMs: 15000,
            maxFutureSkewMs: 2000,
          );
          expect(staleSummary.fleetHealth, ComputeSessionFleetHealth.degraded);
          expect(staleSummary.stalePeerCount, 1);
          expect(staleSummary.freshPeerCount, 1);
          expect(
            staleSummary.peers
                .firstWhere((p) => p.senderPeerId == 'peer-exact-stale')
                .liveness,
            ComputePeerDiagnosticsLiveness.stale,
          );

          // nowMs = 24999 -> peer-exact-future becomes clockSkewed (delta = -2001)
          final skewedSummary =
              ComputeSessionDiagnosticsFleetAggregator.aggregate(
            receiver.state,
            nowMs: 24999,
            staleAfterMs: 15000,
            maxFutureSkewMs: 2000,
          );
          expect(skewedSummary.fleetHealth, ComputeSessionFleetHealth.degraded);
          expect(skewedSummary.clockSkewedPeerCount, 1);
          expect(
            skewedSummary.peers
                .firstWhere((p) => p.senderPeerId == 'peer-exact-future')
                .liveness,
            ComputePeerDiagnosticsLiveness.clockSkewed,
          );

          // Closing receiver degrades even when all peers are fresh.
          await receiver.close();
          final closedSummary =
              ComputeSessionDiagnosticsFleetAggregator.aggregate(
            receiver.state,
            nowMs: 25000,
            staleAfterMs: 15000,
            maxFutureSkewMs: 2000,
          );
          expect(closedSummary.receiverClosed, isTrue);
          expect(closedSummary.freshPeerCount, 2);
          expect(closedSummary.fleetHealth, ComputeSessionFleetHealth.degraded);
        },
      );

      test(
        'T3: immutability, argument validation, canonical SHA-256 verification, and fail-closed directRtcAvailable violation',
        () async {
          final receiver = ComputeSessionDiagnosticsRemoteReceiver(
            sessionId: 'sess-b32-digest',
          );
          receiver.ingestWireMap(
            _wireEnvelope(
              sessionId: 'sess-b32-digest',
              senderPeerId: 'peer-a',
              sequenceNumber: 1,
              emittedAtMs: 5000,
            ),
          );

          expect(
            () => ComputeSessionDiagnosticsFleetAggregator.aggregate(
              receiver.state,
              nowMs: -1,
            ),
            throwsArgumentError,
          );
          expect(
            () => ComputeSessionDiagnosticsFleetAggregator.aggregate(
              receiver.state,
              nowMs: 5000,
              staleAfterMs: -1,
            ),
            throwsArgumentError,
          );
          expect(
            () => ComputeSessionDiagnosticsFleetAggregator.aggregate(
              receiver.state,
              nowMs: 5000,
              maxFutureSkewMs: -1,
            ),
            throwsArgumentError,
          );

          final summary = ComputeSessionDiagnosticsFleetAggregator.aggregate(
            receiver.state,
            nowMs: 6000,
          );

          expect(
            () => summary.peers.add(summary.peers.first),
            throwsUnsupportedError,
          );

          final jsonCopy = summary.toJson();
          final digestFromSummary = jsonCopy.remove('summaryDigest');
          final recomputed =
              crypto.sha256.convert(utf8.encode(jsonEncode(jsonCopy))).toString();
          expect(digestFromSummary, equals(summary.summaryDigest));
          expect(recomputed, equals(summary.summaryDigest));

          // Mutating returned JSON copy does not corrupt subsequent toJson().
          jsonCopy['sessionId'] = 'tampered';
          expect(summary.toJson()['sessionId'], 'sess-b32-digest');

          // Fail-closed policy violation when snapshotJson claims directRtcAvailable: true.
          final violatingPeer =
              ComputeSessionDiagnosticsFleetAggregator.evaluatePeer(
            senderPeerId: 'peer-rogue',
            sequenceNumber: 1,
            emittedAtMs: 5500,
            snapshotDigest: '0' * 64,
            snapshotJson: const <String, Object?>{'directRtcAvailable': true},
            nowMs: 6000,
          );
          expect(violatingPeer.directRtcAvailable, isTrue);
          expect(violatingPeer.hasPolicyViolation, isTrue);

          final violatingFleet =
              ComputeSessionDiagnosticsFleetAggregator.aggregatePeers(
            sessionId: 'sess-b32-digest',
            peers: <ComputePeerDiagnosticsSummary>[violatingPeer],
            acceptedEnvelopeCount: 1,
            rejectedEnvelopeCount: 0,
            receiverClosed: false,
            nowMs: 6000,
          );
          expect(violatingFleet.policyViolationCount, 1);
          expect(violatingFleet.directRtcAvailable, isFalse);
          expect(violatingFleet.fleetHealth, ComputeSessionFleetHealth.degraded);

          await receiver.close();
        },
      );

      test(
        'T4: evicted sender is excluded while accepted/rejected counters propagate cleanly',
        () async {
          final receiver = ComputeSessionDiagnosticsRemoteReceiver(
            sessionId: 'sess-b32-evict',
          );
          receiver.ingestWireMap(
            _wireEnvelope(
              sessionId: 'sess-b32-evict',
              senderPeerId: 'peer-a',
              sequenceNumber: 1,
              emittedAtMs: 1000,
            ),
          );
          receiver.ingestWireMap(
            _wireEnvelope(
              sessionId: 'sess-b32-evict',
              senderPeerId: 'peer-b',
              sequenceNumber: 1,
              emittedAtMs: 1050,
            ),
          );

          // Replay peer-a sequence 1 -> rejected.
          final replay = receiver.ingestWireMap(
            _wireEnvelope(
              sessionId: 'sess-b32-evict',
              senderPeerId: 'peer-a',
              sequenceNumber: 1,
              emittedAtMs: 1060,
            ),
          );
          expect(replay.isValid, isFalse);

          expect(receiver.evictSender('peer-b'), isTrue);

          final summary = ComputeSessionDiagnosticsFleetAggregator.aggregate(
            receiver.state,
            nowMs: 1200,
          );
          expect(summary.totalPeerCount, 1);
          expect(summary.peers.single.senderPeerId, 'peer-a');
          expect(summary.acceptedEnvelopeCount, 2);
          expect(summary.rejectedEnvelopeCount, 1);
          expect(summary.fleetHealth, ComputeSessionFleetHealth.healthy);

          await receiver.close();
        },
      );
    },
  );
}
