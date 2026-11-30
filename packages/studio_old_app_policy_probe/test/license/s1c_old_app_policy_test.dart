import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_old_app_policy_probe/studio_old_app_policy_probe.dart';
import 'package:test/test.dart';

/// Increment 4.28 official s1c leftover: an old App that has
/// not implemented the policy must be marked unsupported, and
/// the current App must not be claimed to have already
/// executed there.
///
/// This file does not officialize Increment 4.10
/// CrossAppRecheckAdmission. InversePatch kind stays
/// restoreSnapshot. Project user_version stays 9.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  test('an old App without the policy is marked unsupported and must not be claimed as already executed by the current App', () {
    final admission = OldAppPolicyAdmission();

    final implemented = admission.admit(
      const OldAppPolicyRequest(
        kind: 'oldAppPolicy',
        policyImplemented: true,
      ),
    );
    expect(implemented.admitted, isTrue);
    expect(implemented.policyImplemented, isTrue);
    expect(implemented.markedUnsupported, isFalse);
    expect(implemented.currentAppExecutionClaimed, isFalse);

    final unsupported = admission.admit(
      const OldAppPolicyRequest(
        kind: 'oldAppPolicy',
        marksUnsupported: true,
      ),
    );
    expect(unsupported.admitted, isTrue);
    expect(unsupported.policyImplemented, isFalse);
    expect(unsupported.markedUnsupported, isTrue);
    expect(unsupported.currentAppExecutionClaimed, isFalse);

    expect(
      () => admission.admit(
        const OldAppPolicyRequest(kind: 'unknown'),
      ),
      code('OLD_APP_POLICY_KIND_UNKNOWN'),
    );
    expect(
      () => admission.admit(
        const OldAppPolicyRequest(kind: 'oldAppPolicy'),
      ),
      code('OLD_APP_POLICY_UNSUPPORTED'),
    );
    expect(
      () => admission.admit(
        const OldAppPolicyRequest(
          kind: 'oldAppPolicy',
          policyImplemented: true,
          claimsCurrentAppAlreadyExecuted: true,
        ),
      ),
      code('OLD_APP_MUST_NOT_CLAIM_CURRENT_APP_EXECUTED'),
    );
    expect(
      () => admission.admit(
        const OldAppPolicyRequest(
          kind: 'oldAppPolicy',
          marksUnsupported: true,
          claimsCurrentAppAlreadyExecuted: true,
        ),
      ),
      code('OLD_APP_MUST_NOT_CLAIM_CURRENT_APP_EXECUTED'),
    );
  });

  test('CrossAppRecheckAdmission, secrets, billing, and paid APIs stay closed', () {
    final admission = OldAppPolicyAdmission();
    expect(admission.crossAppRecheckRequalified, isFalse);
    expect(admission.unknownOutputBanRequalified, isFalse);
    expect(admission.policyRebaseRequalified, isFalse);
    expect(admission.licenseExecutionRequalified, isFalse);
    expect(admission.i001Requalified, isFalse);
    expect(admission.i033GrantRequalified, isFalse);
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
    expect(admission.realDeviceClaimed, isFalse);
    expect(admission.realDeviceQualificationInvented, isFalse);
    expect(admission.fundReconciliationOpened, isFalse);
    expect(admission.appGroupRuntimeInvented, isFalse);
  });
}
