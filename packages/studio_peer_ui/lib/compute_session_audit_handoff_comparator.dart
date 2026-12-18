import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:studio_peer_ui/compute_session_audit_bundle_builder.dart';
import 'package:studio_peer_ui/compute_workload_execution_finalizer.dart';

/// Verified UTF-8 JSON audit envelope wrapping a [ComputeSessionAuditBundle]
/// for deterministic cross-device handoff inside the same compute session.
///
/// Pure Dart Web-safe library. Carries three non-negotiable honesty locks:
/// direct RTC remains unavailable, verification is limited to cloud Linux
/// local runs, and six-platform real-device verification has not happened.
class ComputeSessionAuditEnvelope {
  const ComputeSessionAuditEnvelope({
    required this.bundle,
    required this.envelopeJson,
    required this.envelopeByteLength,
    required this.envelopeSha256,
  });

  static const String schemaId = 'studio.computeSessionAuditEnvelope.v1';

  final ComputeSessionAuditBundle bundle;
  final String envelopeJson;
  final int envelopeByteLength;
  final String envelopeSha256;

  bool get directRtcAvailable => false;
  bool get verifiedOnLinuxOnly => true;
  bool get sixPlatformHardwareVerified => false;
}

/// Deterministic comparison result between a baseline and candidate
/// [ComputeSessionAuditBundle] from the same compute session.
class ComputeSessionAuditHandoffComparison {
  const ComputeSessionAuditHandoffComparison({
    required this.sessionId,
    required this.baselineBundleSha256,
    required this.candidateBundleSha256,
    required this.identical,
    required this.baselineStatus,
    required this.candidateStatus,
    required this.addedWorkloadIds,
    required this.removedWorkloadIds,
    required this.progressedWorkloadIds,
    required this.regressedWorkloadIds,
    required this.manifestDigestDriftWorkloadIds,
    required this.deltaReadyWorkloadCount,
    required this.deltaBlockedWorkloadCount,
    required this.deltaRemoteCompletedChunks,
    required this.deltaLocalFallbackCompletedChunks,
    required this.isMonotonicSafe,
    required this.comparisonSha256,
  });

  static const String schemaId =
      'studio.computeSessionAuditHandoffComparison.v1';

  final String sessionId;
  final String baselineBundleSha256;
  final String candidateBundleSha256;
  final bool identical;
  final ComputeSessionAuditStatus baselineStatus;
  final ComputeSessionAuditStatus candidateStatus;
  final List<String> addedWorkloadIds;
  final List<String> removedWorkloadIds;
  final List<String> progressedWorkloadIds;
  final List<String> regressedWorkloadIds;
  final List<String> manifestDigestDriftWorkloadIds;
  final int deltaReadyWorkloadCount;
  final int deltaBlockedWorkloadCount;
  final int deltaRemoteCompletedChunks;
  final int deltaLocalFallbackCompletedChunks;
  final bool isMonotonicSafe;
  final String comparisonSha256;

  bool get directRtcAvailable => false;
  bool get verifiedOnLinuxOnly => true;
  bool get sixPlatformHardwareVerified => false;

  Map<String, Object?> toJson() {
    return <String, Object?>{
      'schema': schemaId,
      'sessionId': sessionId,
      'baselineBundleSha256': baselineBundleSha256,
      'candidateBundleSha256': candidateBundleSha256,
      'identical': identical,
      'baselineStatus': baselineStatus.name,
      'candidateStatus': candidateStatus.name,
      'addedWorkloadIds': addedWorkloadIds,
      'removedWorkloadIds': removedWorkloadIds,
      'progressedWorkloadIds': progressedWorkloadIds,
      'regressedWorkloadIds': regressedWorkloadIds,
      'manifestDigestDriftWorkloadIds': manifestDigestDriftWorkloadIds,
      'deltaReadyWorkloadCount': deltaReadyWorkloadCount,
      'deltaBlockedWorkloadCount': deltaBlockedWorkloadCount,
      'deltaRemoteCompletedChunks': deltaRemoteCompletedChunks,
      'deltaLocalFallbackCompletedChunks': deltaLocalFallbackCompletedChunks,
      'isMonotonicSafe': isMonotonicSafe,
      'comparisonSha256': comparisonSha256,
      'directRtcAvailable': directRtcAvailable,
      'verifiedOnLinuxOnly': verifiedOnLinuxOnly,
      'sixPlatformHardwareVerified': sixPlatformHardwareVerified,
    };
  }
}

/// Fail-closed encoder, decoder, and monotonic handoff comparator for
/// [ComputeSessionAuditBundle] instances.
class ComputeSessionAuditHandoffComparator {
  const ComputeSessionAuditHandoffComparator._();

  static final RegExp _sha256Pattern = RegExp(r'^[0-9a-f]{64}$');

  /// Encodes a pre-verified [bundle] into a canonical UTF-8 JSON envelope with
  /// a dual-digest SHA-256 chain.
  ///
  /// Throws [ArgumentError] if [bundle] fails [ComputeSessionAuditBundleBuilder.verify].
  static ComputeSessionAuditEnvelope encodeEnvelope(
    ComputeSessionAuditBundle bundle,
  ) {
    final verification = ComputeSessionAuditBundleBuilder.verify(bundle);
    if (!verification.valid) {
      throw ArgumentError.value(
        bundle.bundleSha256,
        'bundle',
        'bundle failed integrity verification before envelope encoding: '
        '${verification.mismatchReasons.join(", ")}',
      );
    }

    final payload = <String, Object?>{
      'schema': ComputeSessionAuditEnvelope.schemaId,
      'bundleSha256': bundle.bundleSha256,
      'bundle': bundle.toJson(),
      'directRtcAvailable': false,
      'verifiedOnLinuxOnly': true,
      'sixPlatformHardwareVerified': false,
    };
    final envelopeJson = jsonEncode(payload);
    final bytes = utf8.encode(envelopeJson);
    final envelopeSha256 = sha256.convert(bytes).toString();

    return ComputeSessionAuditEnvelope(
      bundle: bundle,
      envelopeJson: envelopeJson,
      envelopeByteLength: bytes.length,
      envelopeSha256: envelopeSha256,
    );
  }

  /// Decodes and verifies a UTF-8 JSON audit envelope, failing closed with
  /// [FormatException] on any malformed JSON, unknown schema, tampered honesty
  /// lock, inner bundle verification failure, or digest mismatch.
  static ComputeSessionAuditEnvelope decodeAndVerifyEnvelope(
    String envelopeJson, {
    String? expectedEnvelopeSha256,
    String? expectedBundleSha256,
  }) {
    if (envelopeJson.isEmpty) {
      throw const FormatException('envelopeJson must not be empty');
    }

    final bytes = utf8.encode(envelopeJson);
    final actualEnvelopeSha256 = sha256.convert(bytes).toString();

    if (expectedEnvelopeSha256 != null) {
      if (!_sha256Pattern.hasMatch(expectedEnvelopeSha256) ||
          expectedEnvelopeSha256 != actualEnvelopeSha256) {
        throw const FormatException('expectedEnvelopeSha256 mismatch');
      }
    }

    final Object? decoded;
    try {
      decoded = jsonDecode(envelopeJson);
    } on FormatException {
      rethrow;
    } catch (_) {
      throw const FormatException('envelopeJson is not valid JSON');
    }

    if (decoded is! Map) {
      throw const FormatException('envelope root must be a JSON object');
    }
    final map = <String, Object?>{
      for (final entry in decoded.entries) entry.key.toString(): entry.value,
    };

    if (map['schema'] != ComputeSessionAuditEnvelope.schemaId) {
      throw FormatException(
        'unsupported audit envelope schema: ${map['schema']}',
      );
    }

    if (map['directRtcAvailable'] != false ||
        map['verifiedOnLinuxOnly'] != true ||
        map['sixPlatformHardwareVerified'] != false) {
      throw const FormatException(
        'audit envelope honesty locks were tampered or missing',
      );
    }

    final declaredBundleSha256 = map['bundleSha256'];
    if (declaredBundleSha256 is! String ||
        !_sha256Pattern.hasMatch(declaredBundleSha256)) {
      throw const FormatException('envelope bundleSha256 must be 64-hex sha256');
    }

    final rawBundle = map['bundle'];
    if (rawBundle is! Map) {
      throw const FormatException('envelope bundle must be a JSON object');
    }
    final bundleMap = <String, Object?>{
      for (final entry in rawBundle.entries) entry.key.toString(): entry.value,
    };

    final bundle = ComputeSessionAuditBundle.fromJson(bundleMap);
    final verification = ComputeSessionAuditBundleBuilder.verify(bundle);
    if (!verification.valid) {
      throw FormatException(
        'decoded inner bundle failed verification: '
        '${verification.mismatchReasons.join(", ")}',
      );
    }
    if (bundle.bundleSha256 != declaredBundleSha256) {
      throw const FormatException(
        'envelope bundleSha256 does not match inner bundle.bundleSha256',
      );
    }
    if (expectedBundleSha256 != null) {
      if (!_sha256Pattern.hasMatch(expectedBundleSha256) ||
          expectedBundleSha256 != bundle.bundleSha256) {
        throw const FormatException('expectedBundleSha256 mismatch');
      }
    }

    return ComputeSessionAuditEnvelope(
      bundle: bundle,
      envelopeJson: envelopeJson,
      envelopeByteLength: bytes.length,
      envelopeSha256: actualEnvelopeSha256,
    );
  }

  /// Compares [baseline] and [candidate] bundles from the same session and
  /// evaluates whether the handoff transition is monotonically safe.
  ///
  /// Throws [ArgumentError] if either bundle fails verification or if their
  /// `sessionId` values do not match.
  static ComputeSessionAuditHandoffComparison compare({
    required ComputeSessionAuditBundle baseline,
    required ComputeSessionAuditBundle candidate,
  }) {
    final baselineCheck = ComputeSessionAuditBundleBuilder.verify(baseline);
    if (!baselineCheck.valid) {
      throw ArgumentError.value(
        baseline.bundleSha256,
        'baseline',
        'baseline bundle failed integrity verification: '
        '${baselineCheck.mismatchReasons.join(", ")}',
      );
    }
    final candidateCheck = ComputeSessionAuditBundleBuilder.verify(candidate);
    if (!candidateCheck.valid) {
      throw ArgumentError.value(
        candidate.bundleSha256,
        'candidate',
        'candidate bundle failed integrity verification: '
        '${candidateCheck.mismatchReasons.join(", ")}',
      );
    }
    if (baseline.sessionId != candidate.sessionId) {
      throw ArgumentError(
        'cannot compare bundles across different sessions: '
        '${baseline.sessionId} vs ${candidate.sessionId}',
      );
    }

    final baselineById = <String, ComputeSessionAuditWorkloadSummary>{
      for (final item in baseline.workloadSummaries) item.workloadId: item,
    };
    final candidateById = <String, ComputeSessionAuditWorkloadSummary>{
      for (final item in candidate.workloadSummaries) item.workloadId: item,
    };

    final addedWorkloadIds = <String>[
      for (final id in candidateById.keys)
        if (!baselineById.containsKey(id)) id,
    ]..sort();

    final removedWorkloadIds = <String>[
      for (final id in baselineById.keys)
        if (!candidateById.containsKey(id)) id,
    ]..sort();

    final progressedWorkloadIds = <String>[];
    final regressedWorkloadIds = <String>[];
    final manifestDigestDriftWorkloadIds = <String>[];

    final sharedIds = <String>[
      for (final id in baselineById.keys)
        if (candidateById.containsKey(id)) id,
    ]..sort();

    for (final id in sharedIds) {
      final before = baselineById[id]!;
      final after = candidateById[id]!;
      final beforeRank = _statusRank(before.status);
      final afterRank = _statusRank(after.status);

      if (afterRank > beforeRank) {
        progressedWorkloadIds.add(id);
      } else if (afterRank < beforeRank) {
        regressedWorkloadIds.add(id);
      }

      if (before.manifestSha256 != null &&
          after.manifestSha256 != null &&
          before.manifestSha256 != after.manifestSha256) {
        manifestDigestDriftWorkloadIds.add(id);
      }
    }

    final identical = baseline.bundleSha256 == candidate.bundleSha256;
    final deltaReady = candidate.readyWorkloadCount - baseline.readyWorkloadCount;
    final deltaBlocked =
        candidate.blockedWorkloadCount - baseline.blockedWorkloadCount;
    final deltaRemote =
        candidate.totalRemoteCompletedChunks -
        baseline.totalRemoteCompletedChunks;
    final deltaLocalFallback =
        candidate.totalLocalFallbackCompletedChunks -
        baseline.totalLocalFallbackCompletedChunks;

    final isMonotonicSafe =
        removedWorkloadIds.isEmpty &&
        regressedWorkloadIds.isEmpty &&
        manifestDigestDriftWorkloadIds.isEmpty;

    final canonical = <String, Object?>{
      'schema': ComputeSessionAuditHandoffComparison.schemaId,
      'sessionId': baseline.sessionId,
      'baselineBundleSha256': baseline.bundleSha256,
      'candidateBundleSha256': candidate.bundleSha256,
      'identical': identical,
      'baselineStatus': baseline.auditStatus.name,
      'candidateStatus': candidate.auditStatus.name,
      'addedWorkloadIds': addedWorkloadIds,
      'removedWorkloadIds': removedWorkloadIds,
      'progressedWorkloadIds': progressedWorkloadIds,
      'regressedWorkloadIds': regressedWorkloadIds,
      'manifestDigestDriftWorkloadIds': manifestDigestDriftWorkloadIds,
      'deltaReadyWorkloadCount': deltaReady,
      'deltaBlockedWorkloadCount': deltaBlocked,
      'deltaRemoteCompletedChunks': deltaRemote,
      'deltaLocalFallbackCompletedChunks': deltaLocalFallback,
      'isMonotonicSafe': isMonotonicSafe,
      'directRtcAvailable': false,
      'verifiedOnLinuxOnly': true,
      'sixPlatformHardwareVerified': false,
    };
    final comparisonSha256 = sha256
        .convert(utf8.encode(jsonEncode(canonical)))
        .toString();

    return ComputeSessionAuditHandoffComparison(
      sessionId: baseline.sessionId,
      baselineBundleSha256: baseline.bundleSha256,
      candidateBundleSha256: candidate.bundleSha256,
      identical: identical,
      baselineStatus: baseline.auditStatus,
      candidateStatus: candidate.auditStatus,
      addedWorkloadIds: List<String>.unmodifiable(addedWorkloadIds),
      removedWorkloadIds: List<String>.unmodifiable(removedWorkloadIds),
      progressedWorkloadIds: List<String>.unmodifiable(progressedWorkloadIds),
      regressedWorkloadIds: List<String>.unmodifiable(regressedWorkloadIds),
      manifestDigestDriftWorkloadIds: List<String>.unmodifiable(
        manifestDigestDriftWorkloadIds,
      ),
      deltaReadyWorkloadCount: deltaReady,
      deltaBlockedWorkloadCount: deltaBlocked,
      deltaRemoteCompletedChunks: deltaRemote,
      deltaLocalFallbackCompletedChunks: deltaLocalFallback,
      isMonotonicSafe: isMonotonicSafe,
      comparisonSha256: comparisonSha256,
    );
  }

  static int _statusRank(ComputeWorkloadFinalizationStatus status) {
    switch (status) {
      case ComputeWorkloadFinalizationStatus.blockedRequiresIntervention:
        return 0;
      case ComputeWorkloadFinalizationStatus.retryablePartial:
        return 1;
      case ComputeWorkloadFinalizationStatus.awaitingPending:
        return 2;
      case ComputeWorkloadFinalizationStatus.readyToCommit:
        return 3;
    }
  }
}
