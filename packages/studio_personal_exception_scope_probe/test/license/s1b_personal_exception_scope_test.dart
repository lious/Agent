import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_personal_exception_scope_probe/studio_personal_exception_scope_probe.dart';
import 'package:test/test.dart';

/// Increment 4.24 official s1b leftover: a personal-creation,
/// client-work, or sell-output exception does not derive
/// commercial App hosting or commercial weight-redistribution
/// authorization.
///
/// This file does not officialize Increment 3.35
/// MODEL_NAME_NOT_HASH, Increment 4.11 C_DOES_NOT_IMPLY_H / D,
/// Increment 4.13, or Increment 4.19. InversePatch kind stays
/// restoreSnapshot. Project user_version stays 9.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  test('a personal-creator exception does not derive commercial hosting or weight redistribution', () {
    final admission = PersonalExceptionScopeAdmission();
    for (final invoked in [false, true]) {
      final receipt = admission.admit(
        PersonalExceptionScopeRequest(
          kind: 'personalExceptionScope',
          personalExceptionInvoked: invoked,
        ),
      );
      expect(receipt.admitted, isTrue);
      expect(receipt.personalExceptionInvoked, invoked);
      expect(receipt.commercialHostingDerived, isFalse);
      expect(receipt.commercialWeightRedistributionDerived, isFalse);
    }

    expect(
      () => admission.admit(
        const PersonalExceptionScopeRequest(kind: 'unknown'),
      ),
      code('PERSONAL_EXCEPTION_SCOPE_KIND_UNKNOWN'),
    );
    expect(
      () => admission.admit(
        const PersonalExceptionScopeRequest(
          kind: 'personalExceptionScope',
          personalExceptionInvoked: true,
          derivesCommercialHosting: true,
        ),
      ),
      code('PERSONAL_EXCEPTION_DOES_NOT_DERIVE_HOSTING'),
    );
    expect(
      () => admission.admit(
        const PersonalExceptionScopeRequest(
          kind: 'personalExceptionScope',
          personalExceptionInvoked: true,
          derivesCommercialWeightRedistribution: true,
        ),
      ),
      code('PERSONAL_EXCEPTION_DOES_NOT_DERIVE_REDISTRIBUTION'),
    );
  });

  test('MODEL_NAME_NOT_HASH, C_DOES_NOT_IMPLY_H, CREATOR_AND_OPERATOR_RIGHTS_MUST_BE_SEPARATE, and paid APIs stay closed', () {
    final admission = PersonalExceptionScopeAdmission();
    expect(admission.licenseProvenanceRequalified, isFalse);
    expect(admission.operationImplicationRequalified, isFalse);
    expect(admission.subjectClassificationRequalified, isFalse);
    expect(admission.endUserExceptionRequalified, isFalse);
    expect(admission.evidenceInheritanceRequalified, isFalse);
    expect(admission.localNoncommercialRequalified, isFalse);
    expect(admission.sharedObligationRequalified, isFalse);
    expect(admission.chainImplicationRequalified, isFalse);
    expect(admission.personalRevenueObligationRequalified, isFalse);
    expect(admission.unknownDefaultRequalified, isFalse);
    expect(admission.restrictionDisclosureRequalified, isFalse);
    expect(admission.publisherResponsibilityRequalified, isFalse);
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
  });
}
