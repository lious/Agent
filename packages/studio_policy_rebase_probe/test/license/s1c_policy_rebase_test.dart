import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_policy_rebase_probe/studio_policy_rebase_probe.dart';
import 'package:test/test.dart';

/// Increment 4.26 official s1c leftover: a PolicyRebaseReceipt
/// may be admitted only for a commercial license fact or
/// policy change, reusing a same-scope original approval,
/// without altering the original approval hash.
///
/// This file does not officialize I-058 FIXTURES_UNQUALIFIED
/// or invent a billing runtime. InversePatch kind stays
/// restoreSnapshot. Project user_version stays 9.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  test('a PolicyRebaseReceipt is admitted only for a same-scope license fact or policy change without altering the original hash', () {
    final admission = PolicyRebaseAdmission();
    final receipt = admission.admit(
      const PolicyRebaseRequest(
        kind: 'policyRebase',
        licenseFactOrPolicyChange: true,
      ),
    );
    expect(receipt.admitted, isTrue);
    expect(receipt.licenseFactOrPolicyChange, isTrue);
    expect(receipt.sameScope, isTrue);
    expect(receipt.originalApprovalHashAltered, isFalse);

    expect(
      () => admission.admit(
        const PolicyRebaseRequest(kind: 'unknown'),
      ),
      code('POLICY_REBASE_KIND_UNKNOWN'),
    );
    expect(
      () => admission.admit(
        const PolicyRebaseRequest(kind: 'policyRebase'),
      ),
      code('POLICY_REBASE_NOT_FOR_NON_LICENSE_CHANGE'),
    );
    expect(
      () => admission.admit(
        const PolicyRebaseRequest(
          kind: 'policyRebase',
          licenseFactOrPolicyChange: true,
          scopeChanged: true,
        ),
      ),
      code('POLICY_REBASE_SCOPE_CHANGED'),
    );
    expect(
      () => admission.admit(
        const PolicyRebaseRequest(
          kind: 'policyRebase',
          licenseFactOrPolicyChange: true,
          altersOriginalApprovalHash: true,
        ),
      ),
      code('POLICY_REBASE_MUST_NOT_ALTER_ORIGINAL_HASH'),
    );
  });

  test('FIXTURES_UNQUALIFIED, billing, paid APIs, and prior admissions stay closed', () {
    final admission = PolicyRebaseAdmission();
    expect(admission.apiLicenseScopeRequalified, isFalse);
    expect(admission.personalExceptionScopeRequalified, isFalse);
    expect(admission.licenseExecutionRequalified, isFalse);
    expect(admission.releaseQualifierRequalified, isFalse);
    expect(admission.operationImplicationRequalified, isFalse);
    expect(admission.evidenceInheritanceRequalified, isFalse);
    expect(admission.licenseProvenanceRequalified, isFalse);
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
  });
}
