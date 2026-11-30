import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_personal_revenue_obligation_probe/studio_personal_revenue_obligation_probe.dart';
import 'package:test/test.dart';

/// Increment 4.20 official s1b leftover: low personal revenue
/// does not lift territory or similar obligations, and does
/// not authorize promising global consumer distribution.
///
/// This file does not officialize Increment 4.11
/// O_DOES_NOT_REVERSE_AUTHORIZE_WEIGHT_RUN. InversePatch kind
/// stays restoreSnapshot. Project user_version stays 9.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  test('low personal revenue does not lift territory obligations or promise global consumer distribution', () {
    final admission = PersonalRevenueObligationAdmission();
    final receipt = admission.admit(
      const PersonalRevenueObligationRequest(kind: 'personalRevenueObligation'),
    );
    expect(receipt.admitted, isTrue);
    expect(receipt.territoryObligationsLiftedByLowPersonalRevenue, isFalse);
    expect(receipt.globalConsumerDistributionPromised, isFalse);

    expect(
      () => admission.admit(
        const PersonalRevenueObligationRequest(kind: 'unknown'),
      ),
      code('PERSONAL_REVENUE_OBLIGATION_KIND_UNKNOWN'),
    );
    expect(
      () => admission.admit(
        const PersonalRevenueObligationRequest(
          kind: 'personalRevenueObligation',
          lowPersonalRevenueLiftsTerritory: true,
        ),
      ),
      code('LOW_PERSONAL_REVENUE_DOES_NOT_LIFT_TERRITORY'),
    );
    expect(
      () => admission.admit(
        const PersonalRevenueObligationRequest(
          kind: 'personalRevenueObligation',
          promisesGlobalConsumerDistribution: true,
        ),
      ),
      code('LOW_PERSONAL_REVENUE_DOES_NOT_PROMISE_GLOBAL_DISTRIBUTION'),
    );
  });

  test('O_DOES_NOT_REVERSE_AUTHORIZE_WEIGHT_RUN, CommercialUseContext, and paid APIs stay closed', () {
    final admission = PersonalRevenueObligationAdmission();
    expect(admission.operationImplicationRequalified, isFalse);
    expect(admission.licenseProvenanceRequalified, isFalse);
    expect(admission.unknownDefaultRequalified, isFalse);
    expect(admission.restrictionDisclosureRequalified, isFalse);
    expect(admission.endUserExceptionRequalified, isFalse);
    expect(admission.publisherResponsibilityRequalified, isFalse);
    expect(admission.sharedObligationRequalified, isFalse);
    expect(admission.distributionCompatibilityRequalified, isFalse);
    expect(admission.subjectClassificationRequalified, isFalse);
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
