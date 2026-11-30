import 'package:studio_contracts/studio_contracts.dart';

import 'codes.dart';
import 'manifest.dart';

final class ModelPackLicenseAssessment {
  const ModelPackLicenseAssessment({
    required this.status,
    required this.warnings,
    this.grantRef,
  });

  final String status;
  final List<String> warnings;
  final String? grantRef;
}

/// s1c / s8o: a commercial-license gap is allow_with_warning and must
/// not fabricate a grant. This is not a hard install block.
ModelPackLicenseAssessment assessModelPackLicense(
  ModelLicenseEvidence? evidence,
) {
  if (evidence == null) {
    return const ModelPackLicenseAssessment(
      status: 'missing',
      warnings: [licenseEvidenceMissing],
    );
  }
  switch (evidence.status) {
    case 'allowed':
      return ModelPackLicenseAssessment(
        status: 'allowed',
        warnings: const [],
        grantRef: evidence.grantRef,
      );
    case 'restricted':
      return const ModelPackLicenseAssessment(
        status: 'restricted',
        warnings: [commercialLicenseRequired],
      );
    case 'unknown':
    case 'missing':
      return ModelPackLicenseAssessment(
        status: evidence.status,
        warnings: const [licenseEvidenceMissing],
      );
    default:
      throw const StudioException('INVALID_ID', 'licenseEvidence.status');
  }
}

/// s8o security gate: refuse untrusted pickle / YAML !new /
/// trust_remote_code. This is a DEV manifest declaration check, not a
/// pickle or YAML parser.
void refuseUntrustedModelPackFormat(ModelInstallManifest manifest) {
  if (manifest.trustRemoteCode) {
    throw const StudioException(untrustedModelPackFormat, 'trustRemoteCode');
  }
  if (_refusedKinds.contains(manifest.payloadKind)) {
    throw const StudioException(untrustedModelPackFormat, 'payloadKind');
  }
}

const _refusedKinds = {'pickle', 'yaml-new', 'eval-script'};
