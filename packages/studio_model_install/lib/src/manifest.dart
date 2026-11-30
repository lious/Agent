import 'package:crypto/crypto.dart';
import 'package:studio_contracts/studio_contracts.dart';

final _sha = RegExp(r'^[a-f0-9]{64}$');

void requireSha256Hex(String value, [String path = 'digest']) {
  if (!_sha.hasMatch(value)) throw StudioException('INVALID_ID', path);
}

String sha256Hex(List<int> bytes) => sha256.convert(bytes).toString();

/// How a pack manifest is verified before install.
enum ModelPackVerifyKind {
  /// DEV policy map. Not a production publisher root (Increment 3.74).
  devTrustedSignature,

  /// Pinned official upstream payload digest and size. Not a Studio signature.
  upstreamDigest,
}

/// Closed license-evidence record used at ModelPack verify time.
/// This is not a production LicenseComplianceGate and does not mint a grant.
final class ModelLicenseEvidence {
  ModelLicenseEvidence({
    this.status = 'missing',
    this.licenseId = 'unknown',
    this.termsSha256,
    this.grantRef,
    this.evidenceUrl,
  }) {
    if (!_statuses.contains(status)) {
      throw const StudioException('INVALID_ID', 'licenseEvidence.status');
    }
    requireId(licenseId);
    if (termsSha256 != null) {
      requireSha256Hex(termsSha256!, 'termsSha256');
    }
    if (grantRef != null) requireId(grantRef!);
    final localMissing =
        evidenceUrl != null &&
        evidenceUrl!.startsWith('urn:studio:missing-license:');
    if (evidenceUrl != null && !localMissing && termsSha256 == null) {
      throw const StudioException('INVALID_ID', 'evidenceUrl');
    }
    if (grantRef != null && (status != 'allowed' || termsSha256 == null)) {
      throw const StudioException('INVALID_ID', 'grantRef');
    }
    if (status == 'allowed' && termsSha256 == null) {
      throw const StudioException('INVALID_ID', 'termsSha256');
    }
  }

  static const _statuses = {'missing', 'unknown', 'restricted', 'allowed'};

  final String status;
  final String licenseId;
  final String? termsSha256;
  final String? grantRef;
  final String? evidenceUrl;
}

/// Closed install manifest. [signatureSha256] is a DEV trusted-signature
/// digest only when [verifyKind] is [ModelPackVerifyKind.devTrustedSignature].
/// This is not a production publisher root. Production official packs use
/// [ModelPackVerifyKind.upstreamDigest] and a pinned upstream sha256.
final class ModelInstallManifest {
  ModelInstallManifest({
    required this.packId,
    required this.version,
    required this.digestSha256,
    required this.sizeBytes,
    this.signatureSha256,
    this.verifyKind = ModelPackVerifyKind.devTrustedSignature,
    this.licenseEvidence,
    this.trustRemoteCode = false,
    this.payloadKind = 'opaque',
  }) {
    requireId(packId);
    requireId(version);
    requireSha256Hex(digestSha256, 'digestSha256');
    if (sizeBytes <= 0) {
      throw const StudioException('INVALID_ID', 'sizeBytes');
    }
    requireId(payloadKind);
    switch (verifyKind) {
      case ModelPackVerifyKind.devTrustedSignature:
        if (signatureSha256 == null) {
          throw const StudioException('INVALID_ID', 'signatureSha256');
        }
        requireSha256Hex(signatureSha256!, 'signatureSha256');
      case ModelPackVerifyKind.upstreamDigest:
        if (signatureSha256 != null && signatureSha256 != digestSha256) {
          throw const StudioException('INVALID_ID', 'signatureSha256');
        }
    }
  }

  final String packId, version, digestSha256;
  final String? signatureSha256;
  final ModelPackVerifyKind verifyKind;
  final int sizeBytes;
  final ModelLicenseEvidence? licenseEvidence;
  final bool trustRemoteCode;
  final String payloadKind;
}
