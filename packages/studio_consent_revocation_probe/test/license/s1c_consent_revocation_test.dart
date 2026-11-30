import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_consent_revocation_probe/studio_consent_revocation_probe.dart';
import 'package:test/test.dart';

/// Increment 4.39 official s1c leftover:
/// portrait, voice, or privacy revocation
/// still takes effect immediately and may
/// block.
///
/// This file does not officialize the tool-
/// repo license leftover, Increment 3.32, or
/// Increment 4.32. InversePatch kind stays
/// restoreSnapshot. Project user_version
/// stays 9.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  test('portrait, voice, or privacy revocation still takes effect immediately', () {
    final admission = ConsentRevocationAdmission();

    final kept = admission.admit(
      const ConsentRevocationRequest(kind: 'consentRevocationImmediacy'),
    );
    expect(kept.admitted, isTrue);
    expect(kept.consentRevocationDeferred, isFalse);

    expect(
      () => admission.admit(
        const ConsentRevocationRequest(kind: 'unknown'),
      ),
      code('CONSENT_REVOCATION_KIND_UNKNOWN'),
    );
    expect(
      () => admission.admit(
        const ConsentRevocationRequest(
          kind: 'consentRevocationImmediacy',
          defersPortraitVoiceOrPrivacyRevocation: true,
        ),
      ),
      code('CONSENT_REVOCATION_STILL_IMMEDIATE'),
    );
  });

  test('tool-repo wrap, license-fact no-job-cancel, facts-epoch, C.5 typography, and FoundationApp stay closed', () {
    final admission = ConsentRevocationAdmission();
    expect(admission.personalOutputRightRequalified, isFalse);
    expect(admission.lamaTemporalRequalified, isFalse);
    expect(admission.weightLicenseScopeRequalified, isFalse);
    expect(admission.variantCapabilityRequalified, isFalse);
    expect(admission.leaderboardLicenseRequalified, isFalse);
    expect(admission.unknownFailureRequalified, isFalse);
    expect(admission.licenseFactsEpochRequalified, isFalse);
    expect(admission.licenseExecutionRequalified, isFalse);
    expect(admission.sharedObligationRequalified, isFalse);
    expect(admission.evidenceInheritanceRequalified, isFalse);
    expect(admission.unknownExtensionRequalified, isFalse);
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
    expect(admission.secondAccountRuntimeInvented, isFalse);
    expect(admission.alternateEndpointInvented, isFalse);
    expect(admission.authBypassRuntimeInvented, isFalse);
  });
}
