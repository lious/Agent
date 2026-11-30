import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_unknown_failure_probe/studio_unknown_failure_probe.dart';
import 'package:test/test.dart';

/// Increment 4.33 official s1c leftover: an unknown
/// non-license failure must not be guessed as a licenseGap
/// by name. The original reason must be retained and
/// classified correctly.
///
/// This file does not officialize the legacy mixed
/// license+capability block leftover or Increment 3.32
/// HTTP_403_NOT_LICENSE_WARNING. InversePatch kind stays
/// restoreSnapshot. Project user_version stays 9.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  test('an unknown non-license failure must not be guessed as a licenseGap by name, and its reason must be retained', () {
    final admission = UnknownFailureAdmission();

    final kept = admission.admit(
      const UnknownFailureRequest(kind: 'unknownFailureClassification'),
    );
    expect(kept.admitted, isTrue);
    expect(kept.reasonRetained, isTrue);
    expect(kept.classifiedAsLicenseGap, isFalse);

    expect(
      () => admission.admit(
        const UnknownFailureRequest(kind: 'unknown'),
      ),
      code('UNKNOWN_FAILURE_KIND_UNKNOWN'),
    );
    expect(
      () => admission.admit(
        const UnknownFailureRequest(
          kind: 'unknownFailureClassification',
          guessedAsLicenseGapByName: true,
        ),
      ),
      code('UNKNOWN_NON_LICENSE_FAILURE_MUST_NOT_BE_GUESSED_AS_LICENSE_GAP'),
    );
    expect(
      () => admission.admit(
        const UnknownFailureRequest(
          kind: 'unknownFailureClassification',
          reasonRetained: false,
        ),
      ),
      code('UNKNOWN_FAILURE_REASON_MUST_BE_RETAINED'),
    );
  });

  test('legacy mixed-block independent-gate bound, HTTP_403_NOT_LICENSE_WARNING, typography, and FoundationApp stay closed', () {
    final admission = UnknownFailureAdmission();
    expect(admission.licenseFactsEpochRequalified, isFalse);
    expect(admission.unknownExtensionRequalified, isFalse);
    expect(admission.userAssetSharingRequalified, isFalse);
    expect(admission.oldAppPolicyRequalified, isFalse);
    expect(admission.licenseExecutionRequalified, isFalse);
    expect(admission.releaseQualifierRequalified, isFalse);
    expect(admission.workbenchChromeRequalified, isFalse);
    expect(admission.policyRebaseRequalified, isFalse);
    expect(admission.i033GrantRequalified, isFalse);
    expect(admission.independentGateBoundRequalified, isFalse);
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
  });
}
