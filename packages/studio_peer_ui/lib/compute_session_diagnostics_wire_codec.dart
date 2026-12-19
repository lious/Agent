import 'dart:convert';

import 'package:crypto/crypto.dart' as crypto;

import 'compute_session_diagnostics_adapter.dart';

/// Deterministic fail-closed error codes returned by
/// [ComputeSessionDiagnosticsWireCodec.decodeAndVerify].
abstract final class ComputeSessionDiagnosticsWireErrorCode {
  static const String invalidEnvelopeSchema = 'INVALID_ENVELOPE_SCHEMA';
  static const String invalidSnapshotPayload = 'INVALID_SNAPSHOT_PAYLOAD';
  static const String directRtcPolicyDisabled = 'DIRECT_RTC_POLICY_DISABLED';
  static const String unverifiedPlatformClaimRejected =
      'UNVERIFIED_PLATFORM_CLAIM_REJECTED';
  static const String sessionIdMismatch = 'SESSION_ID_MISMATCH';
  static const String staleOrReplayedSequence = 'STALE_OR_REPLAYED_SEQUENCE';
  static const String snapshotDigestMismatch = 'SNAPSHOT_DIGEST_MISMATCH';
}

/// Immutable, pure-Dart Web-safe wire envelope carrying a verified
/// [ComputeSessionDiagnosticsSnapshot] JSON payload across same-session peers.
final class ComputeSessionDiagnosticsWireEnvelope {
  static const String schemaId =
      'studio.computeSessionDiagnosticsWireEnvelope.v1';

  ComputeSessionDiagnosticsWireEnvelope._({
    required this.schemaVersion,
    required this.sessionId,
    required this.senderPeerId,
    required this.sequenceNumber,
    required this.emittedAtMs,
    required this.snapshotDigest,
    required this.snapshotJson,
  });

  final String schemaVersion;
  final String sessionId;
  final String senderPeerId;
  final int sequenceNumber;
  final int emittedAtMs;
  final String snapshotDigest;
  final Map<String, Object?> snapshotJson;

  Map<String, Object?> toJson() => <String, Object?>{
        'schemaVersion': schemaVersion,
        'sessionId': sessionId,
        'senderPeerId': senderPeerId,
        'sequenceNumber': sequenceNumber,
        'emittedAtMs': emittedAtMs,
        'snapshotDigest': snapshotDigest,
        'snapshotJson': _deepCopyJson(snapshotJson),
      };
}

/// Explicit fail-closed decode & verification outcome.
final class ComputeSessionDiagnosticsWireDecodeResult {
  const ComputeSessionDiagnosticsWireDecodeResult._({
    required this.envelope,
    required this.errorCode,
    required this.reason,
  });

  const ComputeSessionDiagnosticsWireDecodeResult.valid(
    ComputeSessionDiagnosticsWireEnvelope envelope,
  ) : this._(envelope: envelope, errorCode: null, reason: null);

  const ComputeSessionDiagnosticsWireDecodeResult.rejected({
    required String errorCode,
    required String reason,
  }) : this._(envelope: null, errorCode: errorCode, reason: reason);

  final ComputeSessionDiagnosticsWireEnvelope? envelope;
  final String? errorCode;
  final String? reason;

  bool get isValid => envelope != null && errorCode == null;
}

/// Pure-Dart Web-safe encoder & fail-closed tamper-evident verifier for
/// cross-device XD10 session diagnostics wire envelopes.
abstract final class ComputeSessionDiagnosticsWireCodec {
  static ComputeSessionDiagnosticsWireEnvelope encode({
    required ComputeSessionDiagnosticsSnapshot snapshot,
    required String senderPeerId,
    required int sequenceNumber,
    required int emittedAtMs,
  }) {
    final normalizedSender = senderPeerId.trim();
    if (normalizedSender.isEmpty) {
      throw ArgumentError.value(
        senderPeerId,
        'senderPeerId',
        'senderPeerId must be non-empty.',
      );
    }
    if (sequenceNumber < 1) {
      throw ArgumentError.value(
        sequenceNumber,
        'sequenceNumber',
        'sequenceNumber must be >= 1.',
      );
    }
    if (emittedAtMs < 0) {
      throw ArgumentError.value(
        emittedAtMs,
        'emittedAtMs',
        'emittedAtMs must be >= 0.',
      );
    }

    final frozenSnapshot = _deepFreezeMap(snapshot.toJson());
    return ComputeSessionDiagnosticsWireEnvelope._(
      schemaVersion: ComputeSessionDiagnosticsWireEnvelope.schemaId,
      sessionId: snapshot.sessionId,
      senderPeerId: normalizedSender,
      sequenceNumber: sequenceNumber,
      emittedAtMs: emittedAtMs,
      snapshotDigest: snapshot.snapshotDigest,
      snapshotJson: frozenSnapshot,
    );
  }

  static ComputeSessionDiagnosticsWireDecodeResult decodeAndVerify(
    Map<String, Object?> raw, {
    String? expectedSessionId,
    int? lastAcceptedSequenceNumber,
  }) {
    // 1. Envelope schema version check
    final envelopeSchema = raw['schemaVersion'];
    if (envelopeSchema is! String ||
        envelopeSchema != ComputeSessionDiagnosticsWireEnvelope.schemaId) {
      return const ComputeSessionDiagnosticsWireDecodeResult.rejected(
        errorCode: ComputeSessionDiagnosticsWireErrorCode.invalidEnvelopeSchema,
        reason:
            'Envelope schemaVersion must be studio.computeSessionDiagnosticsWireEnvelope.v1.',
      );
    }

    // 2. Snapshot container check + snapshot schema version check
    final rawSnapshot = raw['snapshotJson'];
    if (rawSnapshot is! Map) {
      return const ComputeSessionDiagnosticsWireDecodeResult.rejected(
        errorCode:
            ComputeSessionDiagnosticsWireErrorCode.invalidSnapshotPayload,
        reason: 'Envelope snapshotJson must be a JSON object.',
      );
    }
    final snapshotMap = <String, Object?>{};
    for (final entry in rawSnapshot.entries) {
      if (entry.key is! String) {
        return const ComputeSessionDiagnosticsWireDecodeResult.rejected(
          errorCode:
              ComputeSessionDiagnosticsWireErrorCode.invalidSnapshotPayload,
          reason: 'snapshotJson keys must be strings.',
        );
      }
      snapshotMap[entry.key as String] = entry.value;
    }

    final snapshotSchema = snapshotMap['schemaVersion'];
    if (snapshotSchema is! String ||
        snapshotSchema != ComputeSessionDiagnosticsSnapshot.schemaId) {
      return const ComputeSessionDiagnosticsWireDecodeResult.rejected(
        errorCode: ComputeSessionDiagnosticsWireErrorCode.invalidEnvelopeSchema,
        reason:
            'Snapshot schemaVersion must be studio.computeSessionDiagnosticsSnapshot.v1.',
      );
    }

    // 3. Envelope scalar validation
    final envelopeSessionId = raw['sessionId'];
    final senderPeerId = raw['senderPeerId'];
    final sequenceNumber = raw['sequenceNumber'];
    final emittedAtMs = raw['emittedAtMs'];
    final envelopeDigest = raw['snapshotDigest'];

    if (envelopeSessionId is! String || envelopeSessionId.trim().isEmpty) {
      return const ComputeSessionDiagnosticsWireDecodeResult.rejected(
        errorCode:
            ComputeSessionDiagnosticsWireErrorCode.invalidSnapshotPayload,
        reason: 'Envelope sessionId must be a non-empty string.',
      );
    }
    if (senderPeerId is! String || senderPeerId.trim().isEmpty) {
      return const ComputeSessionDiagnosticsWireDecodeResult.rejected(
        errorCode:
            ComputeSessionDiagnosticsWireErrorCode.invalidSnapshotPayload,
        reason: 'Envelope senderPeerId must be a non-empty string.',
      );
    }
    if (sequenceNumber is! int) {
      return const ComputeSessionDiagnosticsWireDecodeResult.rejected(
        errorCode:
            ComputeSessionDiagnosticsWireErrorCode.invalidSnapshotPayload,
        reason: 'Envelope sequenceNumber must be an integer.',
      );
    }
    if (emittedAtMs is! int || emittedAtMs < 0) {
      return const ComputeSessionDiagnosticsWireDecodeResult.rejected(
        errorCode:
            ComputeSessionDiagnosticsWireErrorCode.invalidSnapshotPayload,
        reason: 'Envelope emittedAtMs must be a non-negative integer.',
      );
    }
    if (envelopeDigest is! String || envelopeDigest.trim().isEmpty) {
      return const ComputeSessionDiagnosticsWireDecodeResult.rejected(
        errorCode:
            ComputeSessionDiagnosticsWireErrorCode.invalidSnapshotPayload,
        reason: 'Envelope snapshotDigest must be a non-empty string.',
      );
    }

    // 4. Snapshot required fields & type validation
    final snapshotSessionId = snapshotMap['sessionId'];
    final localRole = snapshotMap['localRole'];
    final executionMode = snapshotMap['executionMode'];
    final fallbackReason = snapshotMap['fallbackReason'];
    final directRtcAvailable = snapshotMap['directRtcAvailable'];
    final directRtcPolicyReason = snapshotMap['directRtcPolicyReason'];
    final verifiedOnLinuxOnly = snapshotMap['verifiedOnLinuxOnly'];
    final sixPlatformHardwareVerified =
        snapshotMap['sixPlatformHardwareVerified'];
    final onlinePeerCount = snapshotMap['onlinePeerCount'];
    final availableRemoteWorkerCount =
        snapshotMap['availableRemoteWorkerCount'];
    final gplBlockedPeerCount = snapshotMap['gplBlockedPeerCount'];
    final peerIdsRaw = snapshotMap['peerIds'];
    final queuedJobs = snapshotMap['queuedJobs'];
    final runningJobs = snapshotMap['runningJobs'];
    final completedJobs = snapshotMap['completedJobs'];
    final cancelledJobs = snapshotMap['cancelledJobs'];
    final jobIdsRaw = snapshotMap['jobIds'];
    final rejectedLiveEventCount = snapshotMap['rejectedLiveEventCount'];
    final lastLiveErrorCode = snapshotMap['lastLiveErrorCode'];
    final snapshotAtMs = snapshotMap['snapshotAtMs'];
    final domainReadinessRaw = snapshotMap['domainReadiness'];
    final snapshotDigest = snapshotMap['snapshotDigest'];

    if (snapshotSessionId is! String ||
        snapshotSessionId.trim().isEmpty ||
        localRole is! String ||
        localRole.trim().isEmpty ||
        executionMode is! String ||
        executionMode.trim().isEmpty ||
        (fallbackReason != null && fallbackReason is! String) ||
        directRtcAvailable is! bool ||
        directRtcPolicyReason is! String ||
        directRtcPolicyReason.trim().isEmpty ||
        verifiedOnLinuxOnly is! bool ||
        sixPlatformHardwareVerified is! bool ||
        onlinePeerCount is! int ||
        onlinePeerCount < 0 ||
        availableRemoteWorkerCount is! int ||
        availableRemoteWorkerCount < 0 ||
        gplBlockedPeerCount is! int ||
        gplBlockedPeerCount < 0 ||
        queuedJobs is! int ||
        queuedJobs < 0 ||
        runningJobs is! int ||
        runningJobs < 0 ||
        completedJobs is! int ||
        completedJobs < 0 ||
        cancelledJobs is! int ||
        cancelledJobs < 0 ||
        rejectedLiveEventCount is! int ||
        rejectedLiveEventCount < 0 ||
        (lastLiveErrorCode != null && lastLiveErrorCode is! String) ||
        (snapshotAtMs != null && (snapshotAtMs is! int || snapshotAtMs < 0)) ||
        snapshotDigest is! String ||
        snapshotDigest.trim().isEmpty) {
      return const ComputeSessionDiagnosticsWireDecodeResult.rejected(
        errorCode:
            ComputeSessionDiagnosticsWireErrorCode.invalidSnapshotPayload,
        reason:
            'Snapshot payload is missing required fields, has invalid types, or contains negative counts.',
      );
    }

    final peerIds = _parseStringList(peerIdsRaw);
    final jobIds = _parseStringList(jobIdsRaw);
    final domainReadiness = _parseDomainReadinessList(domainReadinessRaw);
    if (peerIds == null || jobIds == null || domainReadiness == null) {
      return const ComputeSessionDiagnosticsWireDecodeResult.rejected(
        errorCode:
            ComputeSessionDiagnosticsWireErrorCode.invalidSnapshotPayload,
        reason:
            'Snapshot peerIds, jobIds, or domainReadiness entries are malformed.',
      );
    }

    // 5. Honesty invariants (fail-closed)
    if (directRtcAvailable != false) {
      return const ComputeSessionDiagnosticsWireDecodeResult.rejected(
        errorCode:
            ComputeSessionDiagnosticsWireErrorCode.directRtcPolicyDisabled,
        reason:
            'directRtcAvailable must remain false under hosted network policy.',
      );
    }
    if (verifiedOnLinuxOnly != true || sixPlatformHardwareVerified != false) {
      return const ComputeSessionDiagnosticsWireDecodeResult.rejected(
        errorCode: ComputeSessionDiagnosticsWireErrorCode
            .unverifiedPlatformClaimRejected,
        reason:
            'Platform verification claims must keep verifiedOnLinuxOnly=true and sixPlatformHardwareVerified=false.',
      );
    }

    // 6. Cross-session isolation
    if (envelopeSessionId != snapshotSessionId ||
        (expectedSessionId != null && envelopeSessionId != expectedSessionId)) {
      return const ComputeSessionDiagnosticsWireDecodeResult.rejected(
        errorCode: ComputeSessionDiagnosticsWireErrorCode.sessionIdMismatch,
        reason:
            'Envelope sessionId does not match snapshot sessionId or expectedSessionId.',
      );
    }

    // 7. Monotonic sequence anti-replay guard
    if (sequenceNumber < 1 ||
        (lastAcceptedSequenceNumber != null &&
            sequenceNumber <= lastAcceptedSequenceNumber)) {
      return const ComputeSessionDiagnosticsWireDecodeResult.rejected(
        errorCode:
            ComputeSessionDiagnosticsWireErrorCode.staleOrReplayedSequence,
        reason:
            'Envelope sequenceNumber must be >= 1 and strictly greater than lastAcceptedSequenceNumber.',
      );
    }

    // 8. Canonical SHA-256 tamper verification (exact key order from
    // compute_session_diagnostics_adapter.dart:281-310)
    final canonicalPayload = <String, Object?>{
      'schemaVersion': ComputeSessionDiagnosticsSnapshot.schemaId,
      'sessionId': snapshotSessionId,
      'localRole': localRole,
      'executionMode': executionMode,
      'fallbackReason': fallbackReason,
      'directRtcAvailable': directRtcAvailable,
      'directRtcPolicyReason': directRtcPolicyReason,
      'verifiedOnLinuxOnly': verifiedOnLinuxOnly,
      'sixPlatformHardwareVerified': sixPlatformHardwareVerified,
      'onlinePeerCount': onlinePeerCount,
      'availableRemoteWorkerCount': availableRemoteWorkerCount,
      'gplBlockedPeerCount': gplBlockedPeerCount,
      'peerIds': peerIds,
      'queuedJobs': queuedJobs,
      'runningJobs': runningJobs,
      'completedJobs': completedJobs,
      'cancelledJobs': cancelledJobs,
      'jobIds': jobIds,
      'rejectedLiveEventCount': rejectedLiveEventCount,
      'lastLiveErrorCode': lastLiveErrorCode,
      'snapshotAtMs': snapshotAtMs,
      'domainReadiness': domainReadiness,
    };
    final recomputedDigest = crypto.sha256
        .convert(utf8.encode(jsonEncode(canonicalPayload)))
        .toString();

    if (envelopeDigest != snapshotDigest ||
        recomputedDigest != envelopeDigest) {
      return const ComputeSessionDiagnosticsWireDecodeResult.rejected(
        errorCode:
            ComputeSessionDiagnosticsWireErrorCode.snapshotDigestMismatch,
        reason:
            'Recomputed canonical SHA-256 digest does not match envelope/snapshot snapshotDigest.',
      );
    }

    final canonicalVerifiedSnapshot = <String, Object?>{
      ...canonicalPayload,
      'snapshotDigest': snapshotDigest,
    };

    return ComputeSessionDiagnosticsWireDecodeResult.valid(
      ComputeSessionDiagnosticsWireEnvelope._(
        schemaVersion: envelopeSchema,
        sessionId: envelopeSessionId,
        senderPeerId: senderPeerId.trim(),
        sequenceNumber: sequenceNumber,
        emittedAtMs: emittedAtMs,
        snapshotDigest: envelopeDigest,
        snapshotJson: _deepFreezeMap(canonicalVerifiedSnapshot),
      ),
    );
  }

  static List<String>? _parseStringList(Object? raw) {
    if (raw is! List) {
      return null;
    }
    final out = <String>[];
    for (final item in raw) {
      if (item is! String) {
        return null;
      }
      out.add(item);
    }
    return out;
  }

  static List<Map<String, Object?>>? _parseDomainReadinessList(Object? raw) {
    if (raw is! List) {
      return null;
    }
    final out = <Map<String, Object?>>[];
    for (final entry in raw) {
      if (entry is! Map) {
        return null;
      }
      final domain = entry['domain'];
      final state = entry['state'];
      final reason = entry['reason'];
      final itemCount = entry['itemCount'];
      if (domain is! String ||
          state is! String ||
          reason is! String ||
          itemCount is! int ||
          itemCount < 0) {
        return null;
      }
      out.add(<String, Object?>{
        'domain': domain,
        'state': state,
        'reason': reason,
        'itemCount': itemCount,
      });
    }
    return out;
  }
}

Map<String, Object?> _deepFreezeMap(Map<String, Object?> source) {
  final copy = <String, Object?>{};
  source.forEach((key, value) {
    copy[key] = _deepFreezeValue(value);
  });
  return Map<String, Object?>.unmodifiable(copy);
}

Object? _deepFreezeValue(Object? value) {
  if (value is Map) {
    final mapCopy = <String, Object?>{};
    value.forEach((k, v) {
      mapCopy[k.toString()] = _deepFreezeValue(v);
    });
    return Map<String, Object?>.unmodifiable(mapCopy);
  }
  if (value is List) {
    return List<Object?>.unmodifiable(
      <Object?>[for (final item in value) _deepFreezeValue(item)],
    );
  }
  return value;
}

Map<String, Object?> _deepCopyJson(Map<String, Object?> source) {
  final copy = <String, Object?>{};
  source.forEach((key, value) {
    copy[key] = _deepCopyValue(value);
  });
  return copy;
}

Object? _deepCopyValue(Object? value) {
  if (value is Map) {
    final mapCopy = <String, Object?>{};
    value.forEach((k, v) {
      mapCopy[k.toString()] = _deepCopyValue(v);
    });
    return mapCopy;
  }
  if (value is List) {
    return <Object?>[for (final item in value) _deepCopyValue(item)];
  }
  return value;
}
