import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_unknown_default_probe/studio_unknown_default_probe.dart';
import 'package:test/test.dart';

/// Increment 4.18 official s1a leftover: territory must not be
/// empty, unknown revenue must not be treated as 0, and unknown
/// competition must not be treated as false.
///
/// This file does not officialize “可信AppProfile商业角色不可被
/// LLM/外部Skill/个人模式降级” (already complete under Increment
/// 3.35 ROLE_NOT_TRUSTED_CONFIG / PERSONAL_EXEMPTION_SELF_SELECTED).
/// It does not invent a CommercialUseContext evaluator.
/// InversePatch kind stays restoreSnapshot. Project user_version
/// stays 9.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  test('territory must be present, unknown revenue must not be 0, and unknown competes must not be false', () {
    final admission = UnknownDefaultAdmission();
    final receipt = admission.admit(
      const UnknownDefaultRequest(kind: 'unknownDefault'),
    );
    expect(receipt.admitted, isTrue);
    expect(receipt.territoryPresent, isTrue);
    expect(receipt.unknownRevenueTreatedAsZero, isFalse);
    expect(receipt.unknownCompetesTreatedAsFalse, isFalse);
    expect(receipt.affiliateRevenueAggregated, isFalse);

    expect(
      () => admission.admit(const UnknownDefaultRequest(kind: 'unknown')),
      code('UNKNOWN_DEFAULT_KIND_UNKNOWN'),
    );
    expect(
      () => admission.admit(
        const UnknownDefaultRequest(
          kind: 'unknownDefault',
          territoryEmpty: true,
        ),
      ),
      code('TERRITORY_MUST_NOT_BE_EMPTY'),
    );
    expect(
      () => admission.admit(
        const UnknownDefaultRequest(
          kind: 'unknownDefault',
          treatsUnknownRevenueAsZero: true,
        ),
      ),
      code('UNKNOWN_REVENUE_TREATED_AS_ZERO'),
    );
    expect(
      () => admission.admit(
        const UnknownDefaultRequest(
          kind: 'unknownDefault',
          treatsUnknownCompetesAsFalse: true,
        ),
      ),
      code('UNKNOWN_COMPETES_TREATED_AS_FALSE'),
    );
  });

  test('ROLE_NOT_TRUSTED_CONFIG, RestrictionDisclosureAdmission, CommercialUseContext, and paid APIs stay closed', () {
    final admission = UnknownDefaultAdmission();
    expect(admission.restrictionDisclosureRequalified, isFalse);
    expect(admission.licenseProvenanceRequalified, isFalse);
    expect(admission.sharedObligationRequalified, isFalse);
    expect(admission.distributionCompatibilityRequalified, isFalse);
    expect(admission.operationImplicationRequalified, isFalse);
    expect(admission.publisherResponsibilityRequalified, isFalse);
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
