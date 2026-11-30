import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_variant_capability_probe/studio_variant_capability_probe.dart';
import 'package:test/test.dart';

/// Increment 4.35 official s1b leftover: official variants
/// must not be treated as having interchangeable
/// capabilities.
///
/// This file does not officialize the integrity/placeholder
/// leftover, Increment 3.35, or Increment 4.23. InversePatch
/// kind stays restoreSnapshot. Project user_version stays 9.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  test('official variants must not be treated as capability-interchangeable', () {
    final admission = VariantCapabilityAdmission();

    final kept = admission.admit(
      const VariantCapabilityRequest(kind: 'variantCapabilityIsolation'),
    );
    expect(kept.admitted, isTrue);
    expect(kept.variantsInterchangeable, isFalse);

    expect(
      () => admission.admit(
        const VariantCapabilityRequest(kind: 'unknown'),
      ),
      code('VARIANT_CAPABILITY_KIND_UNKNOWN'),
    );
    expect(
      () => admission.admit(
        const VariantCapabilityRequest(
          kind: 'variantCapabilityIsolation',
          treatsVariantsAsInterchangeable: true,
        ),
      ),
      code('VARIANT_CAPABILITIES_NOT_INTERCHANGEABLE'),
    );
  });

  test('integrity/placeholder wrap, MODEL_NAME_NOT_HASH, C.5 typography, and FoundationApp stay closed', () {
    final admission = VariantCapabilityAdmission();
    expect(admission.leaderboardLicenseRequalified, isFalse);
    expect(admission.unknownFailureRequalified, isFalse);
    expect(admission.licenseFactsEpochRequalified, isFalse);
    expect(admission.unknownExtensionRequalified, isFalse);
    expect(admission.evidenceInheritanceRequalified, isFalse);
    expect(admission.licenseProvenanceRequalified, isFalse);
    expect(admission.originalPlaceholderRequalified, isFalse);
    expect(admission.modelPackIntegrityRequalified, isFalse);
    expect(admission.i033GrantRequalified, isFalse);
    expect(admission.workbenchChromeRequalified, isFalse);
    expect(admission.typographyC5Requalified, isFalse);
    expect(admission.paidApiCalled, isFalse);
    expect(admission.jobArchivalInvented, isFalse);
    expect(admission.quoteApplyStarted, isFalse);
    expect(admission.secretStoreInvented, isFalse);
    expect(admission.packingRuntimeInvented, isFalse);
    expect(admission.billingRuntimeInvented, isFalse);
    expect(admission.commercialUseContextInvented, isFalse);
    expect(admission.storeTermsRuntimeInvented, isFalse);
    expect(admission.storeReleaseClaimed, isFalse);
    expect(admission.affiliateRevenueAggregated, isFalse);
    expect(admission.trainingRuntimeInvented, isFalse);
    expect(admission.typographyRuntimeInvented, isFalse);
    expect(admission.capabilityCatalogInvented, isFalse);
    expect(admission.realDeviceClaimed, isFalse);
    expect(admission.realDeviceQualificationInvented, isFalse);
    expect(admission.fundReconciliationOpened, isFalse);
    expect(admission.schemaV10Merged, isFalse);
    expect(admission.editProposalsInvented, isFalse);
    expect(admission.foundationAppRewritten, isFalse);
    expect(admission.i010Requalified, isFalse);
    expect(admission.completeOpenTypeShapingClaimed, isFalse);
    expect(admission.losslessAssRoundTripClaimed, isFalse);
    expect(admission.bitIdenticalGpuClaimed, isFalse);
  });
}
