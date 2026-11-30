import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_personal_output_right_probe/studio_personal_output_right_probe.dart';
import 'package:test/test.dart';

/// Increment 4.38 official s1b leftover: a
/// personal-creation exception must not erase
/// the personal commercial output right.
///
/// This file does not officialize the filings-
/// and-terms-closure leftover, Increment 4.24,
/// or Increment 4.27. InversePatch kind stays
/// restoreSnapshot. Project user_version stays 9.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  test('a personal exception must not erase the personal commercial output right', () {
    final admission = PersonalOutputRightAdmission();

    final kept = admission.admit(
      const PersonalOutputRightRequest(kind: 'personalOutputRightPreservation'),
    );
    expect(kept.admitted, isTrue);
    expect(kept.personalCommercialOutputRightErased, isFalse);

    expect(
      () => admission.admit(
        const PersonalOutputRightRequest(kind: 'unknown'),
      ),
      code('PERSONAL_OUTPUT_RIGHT_KIND_UNKNOWN'),
    );
    expect(
      () => admission.admit(
        const PersonalOutputRightRequest(
          kind: 'personalOutputRightPreservation',
          erasesPersonalCommercialOutputRight: true,
        ),
      ),
      code('PERSONAL_COMMERCIAL_OUTPUT_RIGHT_NOT_ERASED'),
    );
  });

  test('filings-closure wrap, hosting-derivation, unclosed-chain output ban, C.5 typography, and FoundationApp stay closed', () {
    final admission = PersonalOutputRightAdmission();
    expect(admission.lamaTemporalRequalified, isFalse);
    expect(admission.weightLicenseScopeRequalified, isFalse);
    expect(admission.variantCapabilityRequalified, isFalse);
    expect(admission.leaderboardLicenseRequalified, isFalse);
    expect(admission.unknownFailureRequalified, isFalse);
    expect(admission.licenseFactsEpochRequalified, isFalse);
    expect(admission.unknownExtensionRequalified, isFalse);
    expect(admission.personalExceptionScopeRequalified, isFalse);
    expect(admission.unknownOutputBanRequalified, isFalse);
    expect(admission.restrictionDisclosureRequalified, isFalse);
    expect(admission.distributionCompatibilityRequalified, isFalse);
    expect(admission.unknownDefaultRequalified, isFalse);
    expect(admission.crossAppRecheckRequalified, isFalse);
    expect(admission.outputAssuranceRequalified, isFalse);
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
