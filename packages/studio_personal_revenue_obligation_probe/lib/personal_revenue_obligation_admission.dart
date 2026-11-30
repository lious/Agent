import 'package:studio_contracts/studio_contracts.dart';

const personalRevenueObligationKinds = {'personalRevenueObligation'};

final class PersonalRevenueObligationRequest {
  const PersonalRevenueObligationRequest({
    required this.kind,
    this.lowPersonalRevenueLiftsTerritory = false,
    this.promisesGlobalConsumerDistribution = false,
  });

  /// `personalRevenueObligation`.
  final String kind;

  /// True when the caller treats low personal revenue as
  /// lifting territory or similar obligations.
  final bool lowPersonalRevenueLiftsTerritory;

  /// True when the caller treats low personal revenue as
  /// authorizing a promise of global consumer distribution.
  final bool promisesGlobalConsumerDistribution;
}

final class PersonalRevenueObligationReceipt {
  const PersonalRevenueObligationReceipt({
    required this.admitted,
    required this.territoryObligationsLiftedByLowPersonalRevenue,
    required this.globalConsumerDistributionPromised,
  });

  final bool admitted;

  /// Always false. Low personal revenue does not lift
  /// territory or similar obligations.
  final bool territoryObligationsLiftedByLowPersonalRevenue;

  /// Always false. Low personal revenue does not authorize
  /// promising global consumer distribution or store-release.
  final bool globalConsumerDistributionPromised;
}

/// DEV-PURE s1b admission: low personal revenue does not lift
/// territory or similar obligations, and does not authorize
/// promising global consumer distribution.
///
/// This does not officialize “§2(d)输出可商业使用不等于商业运行权重获准”
/// (already complete under Increment 4.11
/// O_DOES_NOT_REVERSE_AUTHORIZE_WEIGHT_RUN). It does not
/// officialize “量化不绕过” (already complete under Increment
/// 3.35 UPSTREAM_CONDITIONS_WASHED) or “合法获授权API输出独立核验”
/// (that would invent vendor-offer or paid-API verification).
/// It does not re-qualify Increment 4.18 UnknownDefaultAdmission,
/// Increment 4.14 RestrictionDisclosureAdmission, Increment
/// 4.19 EndUserExceptionAdmission, or I-033 “不代表许可grant.”
/// A CommercialUseContext evaluator, revenue-aggregation
/// runtime, paid API, and store-release claim are not invented.
/// I-013 stays partial. I-033 “真实资金对账仍未打开” is not
/// cleared.
final class PersonalRevenueObligationAdmission {
  bool operationImplicationRequalified = false;
  bool licenseProvenanceRequalified = false;
  bool unknownDefaultRequalified = false;
  bool restrictionDisclosureRequalified = false;
  bool endUserExceptionRequalified = false;
  bool publisherResponsibilityRequalified = false;
  bool sharedObligationRequalified = false;
  bool distributionCompatibilityRequalified = false;
  bool subjectClassificationRequalified = false;
  bool i033GrantRequalified = false;
  bool paidApiCalled = false;
  bool jobArchivalInvented = false;
  bool quoteApplyStarted = false;
  bool secretStoreInvented = false;
  bool packingRuntimeInvented = false;
  bool billingRuntimeInvented = false;
  bool commercialUseContextInvented = false;
  bool storeTermsRuntimeInvented = false;
  bool storeReleaseClaimed = false;
  bool affiliateRevenueAggregated = false;

  PersonalRevenueObligationReceipt admit(
    PersonalRevenueObligationRequest request,
  ) {
    if (!personalRevenueObligationKinds.contains(request.kind)) {
      throw const StudioException(
        'PERSONAL_REVENUE_OBLIGATION_KIND_UNKNOWN',
        'publication',
      );
    }
    if (request.lowPersonalRevenueLiftsTerritory) {
      throw const StudioException(
        'LOW_PERSONAL_REVENUE_DOES_NOT_LIFT_TERRITORY',
        'publication',
      );
    }
    if (request.promisesGlobalConsumerDistribution) {
      throw const StudioException(
        'LOW_PERSONAL_REVENUE_DOES_NOT_PROMISE_GLOBAL_DISTRIBUTION',
        'publication',
      );
    }
    return const PersonalRevenueObligationReceipt(
      admitted: true,
      territoryObligationsLiftedByLowPersonalRevenue: false,
      globalConsumerDistributionPromised: false,
    );
  }
}
