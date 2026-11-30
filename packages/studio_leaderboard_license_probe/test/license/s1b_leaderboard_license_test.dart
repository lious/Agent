import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_leaderboard_license_probe/studio_leaderboard_license_probe.dart';
import 'package:test/test.dart';

/// Increment 4.34 official s1b leftover: a leaderboard
/// must not be used to supplement license evidence.
///
/// This file does not officialize the local-license-gap
/// extra-approval leftover, Increment 3.35, or Increment
/// 4.23. InversePatch kind stays restoreSnapshot. Project
/// user_version stays 9.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  test('a leaderboard must not be used to supplement license evidence', () {
    final admission = LeaderboardLicenseAdmission();

    final kept = admission.admit(
      const LeaderboardLicenseRequest(kind: 'leaderboardLicenseEvidence'),
    );
    expect(kept.admitted, isTrue);
    expect(kept.licenseEvidenceFromLeaderboard, isFalse);

    expect(
      () => admission.admit(
        const LeaderboardLicenseRequest(kind: 'unknown'),
      ),
      code('LEADERBOARD_LICENSE_KIND_UNKNOWN'),
    );
    expect(
      () => admission.admit(
        const LeaderboardLicenseRequest(
          kind: 'leaderboardLicenseEvidence',
          supplementsLicenseWithLeaderboard: true,
        ),
      ),
      code('LEADERBOARD_MUST_NOT_SUPPLEMENT_LICENSE'),
    );
  });

  test('extra-approval wrap, MODEL_NAME_NOT_HASH, C.5 typography, and FoundationApp stay closed', () {
    final admission = LeaderboardLicenseAdmission();
    expect(admission.unknownFailureRequalified, isFalse);
    expect(admission.licenseFactsEpochRequalified, isFalse);
    expect(admission.unknownExtensionRequalified, isFalse);
    expect(admission.policyRebaseRequalified, isFalse);
    expect(admission.unknownOutputBanRequalified, isFalse);
    expect(admission.evidenceInheritanceRequalified, isFalse);
    expect(admission.licenseProvenanceRequalified, isFalse);
    expect(admission.i033GrantRequalified, isFalse);
    expect(admission.i033ConsentExemptionRequalified, isFalse);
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
