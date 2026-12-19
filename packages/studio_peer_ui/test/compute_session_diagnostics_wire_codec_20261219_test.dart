import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_session_coordinator.dart';
import 'package:studio_peer_ui/compute_session_diagnostics_adapter.dart';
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

ComputeSessionDiagnosticsSnapshot _buildRealSnapshot({
  String sessionId = 'sess-wire-01',
  int snapshotAtMs = 1766112000000,
}) {
  final coordinator = ComputeSessionCoordinator(
    sessionId: sessionId,
    localRole: ComputeSessionRole.coordinator,
  );
  coordinator.ingestPeerAdvertisement(
    _peerAdv('peer-mac-01'),
    online: true,
    acceptsRemoteJobs: true,
    maxConcurrentJobs: 2,
  );
  return ComputeSessionDiagnosticsAdapter.project(
    coordinator: coordinator,
    telemetry: ComputeSessionTelemetryInputs(snapshotAtMs: snapshotAtMs),
  );
}

Map<String, Object?> _jsonRoundTrip(Map<String, Object?> input) {
  final decoded = jsonDecode(jsonEncode(input));
  return Map<String, Object?>.from(decoded as Map);
}

void main() {
  group('XD10 Batch 30 ComputeSessionDiagnosticsWireCodec (2026-12-19)', () {
    test(
      'T1: encode -> JSON round-trip -> decodeAndVerify preserves all fields, digest, and honesty invariants',
      () {
        final snapshot = _buildRealSnapshot();
        final envelope = ComputeSessionDiagnosticsWireCodec.encode(
          snapshot: snapshot,
          senderPeerId: 'peer-coord-01',
          sequenceNumber: 1,
          emittedAtMs: 1766112000500,
        );

        expect(
          envelope.schemaVersion,
          ComputeSessionDiagnosticsWireEnvelope.schemaId,
        );
        expect(envelope.sessionId, 'sess-wire-01');
        expect(envelope.senderPeerId, 'peer-coord-01');
        expect(envelope.sequenceNumber, 1);
        expect(envelope.emittedAtMs, 1766112000500);
        expect(envelope.snapshotDigest, snapshot.snapshotDigest);

        final wireMap = _jsonRoundTrip(envelope.toJson());
        final result = ComputeSessionDiagnosticsWireCodec.decodeAndVerify(
          wireMap,
          expectedSessionId: 'sess-wire-01',
          lastAcceptedSequenceNumber: 0,
        );

        expect(result.isValid, isTrue);
        expect(result.errorCode, isNull);
        expect(result.reason, isNull);
        expect(result.envelope, isNotNull);

        final verified = result.envelope!;
        expect(
          verified.schemaVersion,
          ComputeSessionDiagnosticsWireEnvelope.schemaId,
        );
        expect(verified.sessionId, snapshot.sessionId);
        expect(verified.senderPeerId, 'peer-coord-01');
        expect(verified.sequenceNumber, 1);
        expect(verified.emittedAtMs, 1766112000500);
        expect(verified.snapshotDigest, snapshot.snapshotDigest);
        expect(verified.snapshotJson['directRtcAvailable'], isFalse);
        expect(verified.snapshotJson['verifiedOnLinuxOnly'], isTrue);
        expect(verified.snapshotJson['sixPlatformHardwareVerified'], isFalse);
        expect(verified.snapshotJson['onlinePeerCount'], 1);
      },
    );

    test(
      'T2: fail-closed rejects tampered payload and forged honesty invariants with deterministic error codes',
      () {
        final snapshot = _buildRealSnapshot();
        final baseWire = ComputeSessionDiagnosticsWireCodec.encode(
          snapshot: snapshot,
          senderPeerId: 'peer-coord-01',
          sequenceNumber: 2,
          emittedAtMs: 1766112001000,
        ).toJson();

        // 1) Tampered onlinePeerCount -> SNAPSHOT_DIGEST_MISMATCH
        final tamperedCount = _jsonRoundTrip(baseWire);
        (tamperedCount['snapshotJson'] as Map<String, dynamic>)['onlinePeerCount'] =
            99;
        final tamperResult = ComputeSessionDiagnosticsWireCodec.decodeAndVerify(
          tamperedCount,
          expectedSessionId: 'sess-wire-01',
          lastAcceptedSequenceNumber: 1,
        );
        expect(tamperResult.isValid, isFalse);
        expect(tamperResult.envelope, isNull);
        expect(
          tamperResult.errorCode,
          ComputeSessionDiagnosticsWireErrorCode.snapshotDigestMismatch,
        );

        // 2) Forged directRtcAvailable: true -> DIRECT_RTC_POLICY_DISABLED
        final forgedRtc = _jsonRoundTrip(baseWire);
        (forgedRtc['snapshotJson'] as Map<String, dynamic>)['directRtcAvailable'] =
            true;
        final rtcResult = ComputeSessionDiagnosticsWireCodec.decodeAndVerify(
          forgedRtc,
          expectedSessionId: 'sess-wire-01',
        );
        expect(rtcResult.isValid, isFalse);
        expect(
          rtcResult.errorCode,
          ComputeSessionDiagnosticsWireErrorCode.directRtcPolicyDisabled,
        );

        // 3) Forged sixPlatformHardwareVerified: true -> UNVERIFIED_PLATFORM_CLAIM_REJECTED
        final forgedSixPlatform = _jsonRoundTrip(baseWire);
        (forgedSixPlatform['snapshotJson']
                as Map<String, dynamic>)['sixPlatformHardwareVerified'] =
            true;
        final sixPlatformResult =
            ComputeSessionDiagnosticsWireCodec.decodeAndVerify(
              forgedSixPlatform,
              expectedSessionId: 'sess-wire-01',
            );
        expect(sixPlatformResult.isValid, isFalse);
        expect(
          sixPlatformResult.errorCode,
          ComputeSessionDiagnosticsWireErrorCode.unverifiedPlatformClaimRejected,
        );

        // 4) Forged verifiedOnLinuxOnly: false -> UNVERIFIED_PLATFORM_CLAIM_REJECTED
        final forgedLinuxFlag = _jsonRoundTrip(baseWire);
        (forgedLinuxFlag['snapshotJson']
                as Map<String, dynamic>)['verifiedOnLinuxOnly'] =
            false;
        final linuxFlagResult =
            ComputeSessionDiagnosticsWireCodec.decodeAndVerify(
              forgedLinuxFlag,
              expectedSessionId: 'sess-wire-01',
            );
        expect(linuxFlagResult.isValid, isFalse);
        expect(
          linuxFlagResult.errorCode,
          ComputeSessionDiagnosticsWireErrorCode.unverifiedPlatformClaimRejected,
        );
      },
    );

    test(
      'T3: fail-closed rejects cross-session mismatch, replayed/stale sequence, invalid schema, and malformed payload',
      () {
        final snapshot = _buildRealSnapshot();
        final baseWire = ComputeSessionDiagnosticsWireCodec.encode(
          snapshot: snapshot,
          senderPeerId: 'peer-coord-01',
          sequenceNumber: 5,
          emittedAtMs: 1766112002000,
        ).toJson();

        // 1) Cross-session mismatch -> SESSION_ID_MISMATCH
        final crossSession = ComputeSessionDiagnosticsWireCodec.decodeAndVerify(
          _jsonRoundTrip(baseWire),
          expectedSessionId: 'sess-other-99',
        );
        expect(crossSession.isValid, isFalse);
        expect(
          crossSession.errorCode,
          ComputeSessionDiagnosticsWireErrorCode.sessionIdMismatch,
        );

        // 2) Replayed sequence (==) and stale sequence (<) -> STALE_OR_REPLAYED_SEQUENCE
        final replayed = ComputeSessionDiagnosticsWireCodec.decodeAndVerify(
          _jsonRoundTrip(baseWire),
          expectedSessionId: 'sess-wire-01',
          lastAcceptedSequenceNumber: 5,
        );
        expect(replayed.isValid, isFalse);
        expect(
          replayed.errorCode,
          ComputeSessionDiagnosticsWireErrorCode.staleOrReplayedSequence,
        );

        final stale = ComputeSessionDiagnosticsWireCodec.decodeAndVerify(
          _jsonRoundTrip(baseWire),
          expectedSessionId: 'sess-wire-01',
          lastAcceptedSequenceNumber: 8,
        );
        expect(stale.isValid, isFalse);
        expect(
          stale.errorCode,
          ComputeSessionDiagnosticsWireErrorCode.staleOrReplayedSequence,
        );

        // 3) Unknown envelope schema -> INVALID_ENVELOPE_SCHEMA
        final badSchema = _jsonRoundTrip(baseWire);
        badSchema['schemaVersion'] = 'studio.unknownEnvelope.v99';
        final badSchemaResult =
            ComputeSessionDiagnosticsWireCodec.decodeAndVerify(badSchema);
        expect(badSchemaResult.isValid, isFalse);
        expect(
          badSchemaResult.errorCode,
          ComputeSessionDiagnosticsWireErrorCode.invalidEnvelopeSchema,
        );

        // 4) Missing required field or negative emittedAtMs -> INVALID_SNAPSHOT_PAYLOAD
        final negativeTime = _jsonRoundTrip(baseWire);
        negativeTime['emittedAtMs'] = -1;
        final negTimeResult =
            ComputeSessionDiagnosticsWireCodec.decodeAndVerify(negativeTime);
        expect(negTimeResult.isValid, isFalse);
        expect(
          negTimeResult.errorCode,
          ComputeSessionDiagnosticsWireErrorCode.invalidSnapshotPayload,
        );

        final missingField = _jsonRoundTrip(baseWire);
        (missingField['snapshotJson'] as Map<String, dynamic>).remove(
          'onlinePeerCount',
        );
        final missingFieldResult =
            ComputeSessionDiagnosticsWireCodec.decodeAndVerify(missingField);
        expect(missingFieldResult.isValid, isFalse);
        expect(
          missingFieldResult.errorCode,
          ComputeSessionDiagnosticsWireErrorCode.invalidSnapshotPayload,
        );
      },
    );

    test(
      'T4: encode guards invalid arguments and decoded envelope snapshotJson is deeply immutable',
      () {
        final snapshot = _buildRealSnapshot();

        expect(
          () => ComputeSessionDiagnosticsWireCodec.encode(
            snapshot: snapshot,
            senderPeerId: '   ',
            sequenceNumber: 1,
            emittedAtMs: 0,
          ),
          throwsArgumentError,
        );
        expect(
          () => ComputeSessionDiagnosticsWireCodec.encode(
            snapshot: snapshot,
            senderPeerId: 'peer-coord-01',
            sequenceNumber: 0,
            emittedAtMs: 0,
          ),
          throwsArgumentError,
        );
        expect(
          () => ComputeSessionDiagnosticsWireCodec.encode(
            snapshot: snapshot,
            senderPeerId: 'peer-coord-01',
            sequenceNumber: 1,
            emittedAtMs: -10,
          ),
          throwsArgumentError,
        );

        final wire = _jsonRoundTrip(
          ComputeSessionDiagnosticsWireCodec.encode(
            snapshot: snapshot,
            senderPeerId: 'peer-coord-01',
            sequenceNumber: 1,
            emittedAtMs: 1000,
          ).toJson(),
        );
        final decoded = ComputeSessionDiagnosticsWireCodec.decodeAndVerify(
          wire,
          expectedSessionId: 'sess-wire-01',
        );
        expect(decoded.isValid, isTrue);

        // Mutating external raw Map and nested lists does not affect verified envelope
        (wire['snapshotJson'] as Map<String, dynamic>)['onlinePeerCount'] = 777;
        ((wire['snapshotJson'] as Map<String, dynamic>)['peerIds'] as List)
            .add('forged-peer');

        expect(decoded.envelope!.snapshotJson['onlinePeerCount'], 1);
        expect(
          decoded.envelope!.snapshotJson['peerIds'],
          const <String>['peer-mac-01'],
        );
        expect(
          () => decoded.envelope!.snapshotJson['onlinePeerCount'] = 999,
          throwsUnsupportedError,
        );
      },
    );
  });
}
