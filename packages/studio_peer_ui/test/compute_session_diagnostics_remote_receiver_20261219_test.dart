import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_session_coordinator.dart';
import 'package:studio_peer_ui/compute_session_diagnostics_adapter.dart';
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
  group('XD10 Batch 31 ComputeSessionDiagnosticsRemoteReceiver (2026-12-19)', () {
    test(
      'T1: per-sender isolated ingestion updates latestBySender, watermarks, and broadcasts immutable states',
      () async {
        final receiver = ComputeSessionDiagnosticsRemoteReceiver(
          sessionId: 'sess-b31',
        );
        final observed = <ComputeSessionDiagnosticsRemoteState>[];
        final sub = receiver.states.listen(observed.add);

        final r1 = receiver.ingestWireMap(
          _wireEnvelope(
            sessionId: 'sess-b31',
            senderPeerId: 'peer-a',
            sequenceNumber: 1,
            emittedAtMs: 1000,
          ),
        );
        final r2 = receiver.ingestWireMap(
          _wireEnvelope(
            sessionId: 'sess-b31',
            senderPeerId: 'peer-b',
            sequenceNumber: 1,
            emittedAtMs: 1100,
          ),
        );
        final r3 = receiver.ingestWireMap(
          _wireEnvelope(
            sessionId: 'sess-b31',
            senderPeerId: 'peer-a',
            sequenceNumber: 2,
            emittedAtMs: 1200,
            snapshotAtMs: 1766112005000,
          ),
        );

        await Future<void>.delayed(Duration.zero);

        expect(r1.isValid, isTrue);
        expect(r2.isValid, isTrue);
        expect(r3.isValid, isTrue);

        expect(receiver.state.sessionId, 'sess-b31');
        expect(receiver.state.acceptedEnvelopeCount, 3);
        expect(receiver.state.rejectedEnvelopeCount, 0);
        expect(receiver.state.lastRejectionErrorCode, isNull);
        expect(receiver.state.latestBySender.keys, unorderedEquals(['peer-a', 'peer-b']));
        expect(receiver.state.latestBySender['peer-a']!.sequenceNumber, 2);
        expect(receiver.state.latestBySender['peer-b']!.sequenceNumber, 1);
        expect(receiver.state.highWaterSequenceBySender['peer-a'], 2);
        expect(receiver.state.highWaterSequenceBySender['peer-b'], 1);
        expect(observed.length, 3);
        expect(observed.last.acceptedEnvelopeCount, 3);

        await sub.cancel();
        await receiver.close();
      },
    );

    test(
      'T2: fail-closed rejects replay, tamper, forged directRtc, and cross-session without polluting cache',
      () async {
        final receiver = ComputeSessionDiagnosticsRemoteReceiver(
          sessionId: 'sess-b31',
        );

        final valid = receiver.ingestWireMap(
          _wireEnvelope(
            sessionId: 'sess-b31',
            senderPeerId: 'peer-a',
            sequenceNumber: 2,
            emittedAtMs: 2000,
          ),
        );
        expect(valid.isValid, isTrue);
        final originalDigest = receiver.state.latestBySender['peer-a']!.snapshotDigest;

        // 1) Replay peer-a seq 2 -> STALE_OR_REPLAYED_SEQUENCE
        final replay = receiver.ingestWireMap(
          _wireEnvelope(
            sessionId: 'sess-b31',
            senderPeerId: 'peer-a',
            sequenceNumber: 2,
            emittedAtMs: 2100,
          ),
        );
        expect(replay.isValid, isFalse);
        expect(
          replay.errorCode,
          ComputeSessionDiagnosticsWireErrorCode.staleOrReplayedSequence,
        );

        // 2) Tampered payload -> SNAPSHOT_DIGEST_MISMATCH
        final tampered = _wireEnvelope(
          sessionId: 'sess-b31',
          senderPeerId: 'peer-a',
          sequenceNumber: 3,
          emittedAtMs: 2200,
        );
        (tampered['snapshotJson'] as Map<String, dynamic>)['onlinePeerCount'] = 42;
        final tamperRes = receiver.ingestWireMap(tampered);
        expect(tamperRes.isValid, isFalse);
        expect(
          tamperRes.errorCode,
          ComputeSessionDiagnosticsWireErrorCode.snapshotDigestMismatch,
        );

        // 3) Forged directRtcAvailable: true -> DIRECT_RTC_POLICY_DISABLED
        final forgedRtc = _wireEnvelope(
          sessionId: 'sess-b31',
          senderPeerId: 'peer-a',
          sequenceNumber: 4,
          emittedAtMs: 2300,
        );
        (forgedRtc['snapshotJson'] as Map<String, dynamic>)['directRtcAvailable'] =
            true;
        final rtcRes = receiver.ingestWireMap(forgedRtc);
        expect(rtcRes.isValid, isFalse);
        expect(
          rtcRes.errorCode,
          ComputeSessionDiagnosticsWireErrorCode.directRtcPolicyDisabled,
        );

        // 4) Cross-session -> SESSION_ID_MISMATCH
        final crossSess = receiver.ingestWireMap(
          _wireEnvelope(
            sessionId: 'sess-other',
            senderPeerId: 'peer-c',
            sequenceNumber: 1,
            emittedAtMs: 2400,
          ),
        );
        expect(crossSess.isValid, isFalse);
        expect(
          crossSess.errorCode,
          ComputeSessionDiagnosticsWireErrorCode.sessionIdMismatch,
        );

        expect(receiver.state.acceptedEnvelopeCount, 1);
        expect(receiver.state.rejectedEnvelopeCount, 4);
        expect(
          receiver.state.lastRejectionErrorCode,
          ComputeSessionDiagnosticsWireErrorCode.sessionIdMismatch,
        );
        expect(receiver.state.latestBySender['peer-a']!.sequenceNumber, 2);
        expect(receiver.state.latestBySender['peer-a']!.snapshotDigest, originalDigest);
        expect(receiver.state.highWaterSequenceBySender['peer-a'], 2);
        expect(receiver.state.latestBySender.containsKey('peer-c'), isFalse);

        await receiver.close();
      },
    );

    test(
      'T3: evictSender removes cached envelope while preserving replay watermark by default',
      () async {
        final receiver = ComputeSessionDiagnosticsRemoteReceiver(
          sessionId: 'sess-b31',
        );

        receiver.ingestWireMap(
          _wireEnvelope(
            sessionId: 'sess-b31',
            senderPeerId: 'peer-a',
            sequenceNumber: 2,
            emittedAtMs: 3000,
          ),
        );

        expect(receiver.evictSender('peer-a'), isTrue);
        expect(receiver.state.latestBySender.containsKey('peer-a'), isFalse);
        expect(receiver.state.highWaterSequenceBySender['peer-a'], 2);

        // Post-disconnect replay of seq 2 must still be rejected
        final replayed = receiver.ingestWireMap(
          _wireEnvelope(
            sessionId: 'sess-b31',
            senderPeerId: 'peer-a',
            sequenceNumber: 2,
            emittedAtMs: 3100,
          ),
        );
        expect(replayed.isValid, isFalse);
        expect(
          replayed.errorCode,
          ComputeSessionDiagnosticsWireErrorCode.staleOrReplayedSequence,
        );

        // Strictly newer seq 3 resumes cleanly
        final resumed = receiver.ingestWireMap(
          _wireEnvelope(
            sessionId: 'sess-b31',
            senderPeerId: 'peer-a',
            sequenceNumber: 3,
            emittedAtMs: 3200,
          ),
        );
        expect(resumed.isValid, isTrue);
        expect(receiver.state.latestBySender['peer-a']!.sequenceNumber, 3);
        expect(receiver.state.highWaterSequenceBySender['peer-a'], 3);

        await receiver.close();
      },
    );

    test(
      'T4: constructor guards empty sessionId, state maps are unmodifiable, and close() is idempotent',
      () async {
        expect(
          () => ComputeSessionDiagnosticsRemoteReceiver(sessionId: '   '),
          throwsArgumentError,
        );

        final receiver = ComputeSessionDiagnosticsRemoteReceiver(
          sessionId: 'sess-b31',
        );
        receiver.ingestWireMap(
          _wireEnvelope(
            sessionId: 'sess-b31',
            senderPeerId: 'peer-a',
            sequenceNumber: 1,
            emittedAtMs: 4000,
          ),
        );

        expect(
          () => receiver.state.latestBySender.clear(),
          throwsUnsupportedError,
        );
        expect(
          () => receiver.state.highWaterSequenceBySender['peer-a'] = 999,
          throwsUnsupportedError,
        );

        await receiver.close();
        await receiver.close(); // idempotent
        expect(receiver.state.isClosed, isTrue);
        expect(receiver.evictSender('peer-a'), isFalse);

        final afterClose = receiver.ingestWireMap(
          _wireEnvelope(
            sessionId: 'sess-b31',
            senderPeerId: 'peer-a',
            sequenceNumber: 2,
            emittedAtMs: 4100,
          ),
        );
        expect(afterClose.isValid, isFalse);
        expect(
          afterClose.errorCode,
          ComputeSessionDiagnosticsRemoteReceiver.receiverClosedErrorCode,
        );
        expect(receiver.state.acceptedEnvelopeCount, 1);
        expect(receiver.state.rejectedEnvelopeCount, 0);
      },
    );
  });
}
