import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_weight_license_scope_probe/studio_weight_license_scope_probe.dart';
import 'package:test/test.dart';

/// Increment 4.36 official s1b leftover: a
/// weight-pack license must not be treated as
/// an API subscription contract.
///
/// This file does not officialize the provider-
/// refusal leftover, Increment 4.25, or
/// Increment 4.11. InversePatch kind stays
/// restoreSnapshot. Project user_version stays 9.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  test('a weight-pack license must not be treated as an API subscription', () {
    final admission = WeightLicenseScopeAdmission();

    final kept = admission.admit(
      const WeightLicenseScopeRequest(kind: 'weightLicenseNotApiContract'),
    );
    expect(kept.admitted, isTrue);
    expect(kept.weightLicenseIsApiSubscription, isFalse);

    expect(
      () => admission.admit(
        const WeightLicenseScopeRequest(kind: 'unknown'),
      ),
      code('WEIGHT_LICENSE_SCOPE_KIND_UNKNOWN'),
    );
    expect(
      () => admission.admit(
        const WeightLicenseScopeRequest(
          kind: 'weightLicenseNotApiContract',
          treatsWeightLicenseAsApiSubscription: true,
        ),
      ),
      code('WEIGHT_LICENSE_IS_NOT_API_SUBSCRIPTION'),
    );
  });

  test('provider-refusal wrap, API-license transfer, C.5 typography, and FoundationApp stay closed', () {
    final admission = WeightLicenseScopeAdmission();
    expect(admission.variantCapabilityRequalified, isFalse);
    expect(admission.leaderboardLicenseRequalified, isFalse);
    expect(admission.unknownFailureRequalified, isFalse);
    expect(admission.licenseFactsEpochRequalified, isFalse);
    expect(admission.unknownExtensionRequalified, isFalse);
    expect(admission.apiLicenseScopeRequalified, isFalse);
    expect(admission.operationImplicationRequalified, isFalse);
    expect(admission.evidenceInheritanceRequalified, isFalse);
    expect(admission.licenseProvenanceRequalified, isFalse);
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
