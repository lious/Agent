import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_license_facts_epoch_probe/studio_license_facts_epoch_probe.dart';
import 'package:test/test.dart';

/// Increment 4.32 official s1c leftover: licenseFactsVersion
/// is independent of privacy, portrait, voice, and
/// sourceConsent epochs. A license-fact-only change must not
/// bump those epochs, and a license warning must not re-block
/// through a legacy mixed rightsEpoch.
///
/// This file does not officialize additionalProperties:false
/// stuffing or ADR 0099. InversePatch kind stays restoreSnapshot.
/// Project user_version stays 9.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  test('a license-fact-only change must not bump independent epochs, and a license warning must not re-block via a legacy mixed rightsEpoch', () {
    final admission = LicenseFactsEpochAdmission();

    final unchanged = admission.admit(
      const LicenseFactsEpochRequest(kind: 'licenseFactsEpochIsolation'),
    );
    expect(unchanged.admitted, isTrue);
    expect(unchanged.licenseFactsVersionIndependent, isTrue);

    final factsOnly = admission.admit(
      const LicenseFactsEpochRequest(
        kind: 'licenseFactsEpochIsolation',
        licenseFactsChanged: true,
      ),
    );
    expect(factsOnly.admitted, isTrue);
    expect(factsOnly.licenseFactsVersionIndependent, isTrue);

    final independentBumpWithoutLicenseChange = admission.admit(
      const LicenseFactsEpochRequest(
        kind: 'licenseFactsEpochIsolation',
        bumpedPrivacyEpoch: true,
        bumpedSourceConsentEpoch: true,
      ),
    );
    expect(independentBumpWithoutLicenseChange.admitted, isTrue);

    expect(
      () => admission.admit(
        const LicenseFactsEpochRequest(kind: 'unknown'),
      ),
      code('LICENSE_FACTS_EPOCH_KIND_UNKNOWN'),
    );
    expect(
      () => admission.admit(
        const LicenseFactsEpochRequest(
          kind: 'licenseFactsEpochIsolation',
          licenseFactsChanged: true,
          bumpedPrivacyEpoch: true,
        ),
      ),
      code('LICENSE_FACTS_MUST_NOT_BUMP_INDEPENDENT_EPOCHS'),
    );
    expect(
      () => admission.admit(
        const LicenseFactsEpochRequest(
          kind: 'licenseFactsEpochIsolation',
          licenseFactsChanged: true,
          bumpedPortraitEpoch: true,
        ),
      ),
      code('LICENSE_FACTS_MUST_NOT_BUMP_INDEPENDENT_EPOCHS'),
    );
    expect(
      () => admission.admit(
        const LicenseFactsEpochRequest(
          kind: 'licenseFactsEpochIsolation',
          licenseFactsChanged: true,
          bumpedVoiceEpoch: true,
        ),
      ),
      code('LICENSE_FACTS_MUST_NOT_BUMP_INDEPENDENT_EPOCHS'),
    );
    expect(
      () => admission.admit(
        const LicenseFactsEpochRequest(
          kind: 'licenseFactsEpochIsolation',
          licenseFactsChanged: true,
          bumpedSourceConsentEpoch: true,
        ),
      ),
      code('LICENSE_FACTS_MUST_NOT_BUMP_INDEPENDENT_EPOCHS'),
    );
    expect(
      () => admission.admit(
        const LicenseFactsEpochRequest(
          kind: 'licenseFactsEpochIsolation',
          reblocksViaLegacyRightsEpoch: true,
        ),
      ),
      code('LICENSE_WARNING_MUST_NOT_REBLOCK_VIA_LEGACY_RIGHTS_EPOCH'),
    );
  });

  test('additionalProperties validation, ADR 0099, UnknownExtensionAdmission, typography, and FoundationApp stay closed', () {
    final admission = LicenseFactsEpochAdmission();
    expect(admission.unknownExtensionRequalified, isFalse);
    expect(admission.userAssetSharingRequalified, isFalse);
    expect(admission.oldAppPolicyRequalified, isFalse);
    expect(admission.licenseExecutionRequalified, isFalse);
    expect(admission.releaseQualifierRequalified, isFalse);
    expect(admission.workbenchChromeRequalified, isFalse);
    expect(admission.policyRebaseRequalified, isFalse);
    expect(admission.i033GrantRequalified, isFalse);
    expect(admission.i033ConsentExemptionRequalified, isFalse);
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
    expect(admission.realDeviceClaimed, isFalse);
    expect(admission.realDeviceQualificationInvented, isFalse);
    expect(admission.fundReconciliationOpened, isFalse);
    expect(admission.schemaV10Merged, isFalse);
    expect(admission.editProposalsInvented, isFalse);
    expect(admission.foundationAppRewritten, isFalse);
    expect(admission.i010Requalified, isFalse);
    expect(admission.additionalPropertiesBoundRequalified, isFalse);
    expect(admission.adr0099Requalified, isFalse);
  });
}
