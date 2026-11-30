import 'package:studio_contracts/studio_contracts.dart';

const unknownDefaultKinds = {'unknownDefault'};

final class UnknownDefaultRequest {
  const UnknownDefaultRequest({
    required this.kind,
    this.territoryEmpty = false,
    this.treatsUnknownRevenueAsZero = false,
    this.treatsUnknownCompetesAsFalse = false,
  });

  /// `unknownDefault`.
  final String kind;

  /// True when the territory field is left empty.
  final bool territoryEmpty;

  /// True when unknown revenue is filled in as 0.
  final bool treatsUnknownRevenueAsZero;

  /// True when unknown competition is filled in as false.
  final bool treatsUnknownCompetesAsFalse;
}

final class UnknownDefaultReceipt {
  const UnknownDefaultReceipt({
    required this.admitted,
    required this.territoryPresent,
    required this.unknownRevenueTreatedAsZero,
    required this.unknownCompetesTreatedAsFalse,
    required this.affiliateRevenueAggregated,
  });

  final bool admitted;
  final bool territoryPresent;
  final bool unknownRevenueTreatedAsZero;
  final bool unknownCompetesTreatedAsFalse;

  /// Always false. This admission does not invent affiliate
  /// revenue aggregation or a CommercialUseContext evaluator.
  final bool affiliateRevenueAggregated;
}

/// DEV-PURE s1a admission: territory must not be empty, unknown
/// revenue must not be treated as 0, and unknown competition
/// must not be treated as false.
///
/// This does not officialize “可信AppProfile商业角色不可被LLM/外部Skill/“个人模式”降级”
/// (already complete under Increment 3.35 ROLE_NOT_TRUSTED_CONFIG
/// / PERSONAL_EXEMPTION_SELF_SELECTED; Increment 4.07 already
/// stopped on that wrap). It does not re-qualify Increment 4.14
/// RestrictionDisclosureAdmission, which covers disclosing
/// known restrictions, not these unknown-default bounds. It
/// does not officialize “营收按许可证affiliate范围聚合,” which
/// would invent an aggregation runtime. A CommercialUseContext
/// evaluator, paid API, packing runtime, and secret-store are
/// not invented. Increment 4.17, Increment 4.16, Increment
/// 4.11, Increment 4.15, Increment 4.13, and I-033
/// “不代表许可grant” are not re-qualified. I-013 stays partial.
/// I-033 “真实资金对账仍未打开” is not cleared.
final class UnknownDefaultAdmission {
  bool restrictionDisclosureRequalified = false;
  bool licenseProvenanceRequalified = false;
  bool sharedObligationRequalified = false;
  bool distributionCompatibilityRequalified = false;
  bool operationImplicationRequalified = false;
  bool publisherResponsibilityRequalified = false;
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

  UnknownDefaultReceipt admit(UnknownDefaultRequest request) {
    if (!unknownDefaultKinds.contains(request.kind)) {
      throw const StudioException(
        'UNKNOWN_DEFAULT_KIND_UNKNOWN',
        'publication',
      );
    }
    if (request.territoryEmpty) {
      throw const StudioException(
        'TERRITORY_MUST_NOT_BE_EMPTY',
        'publication',
      );
    }
    if (request.treatsUnknownRevenueAsZero) {
      throw const StudioException(
        'UNKNOWN_REVENUE_TREATED_AS_ZERO',
        'publication',
      );
    }
    if (request.treatsUnknownCompetesAsFalse) {
      throw const StudioException(
        'UNKNOWN_COMPETES_TREATED_AS_FALSE',
        'publication',
      );
    }
    return const UnknownDefaultReceipt(
      admitted: true,
      territoryPresent: true,
      unknownRevenueTreatedAsZero: false,
      unknownCompetesTreatedAsFalse: false,
      affiliateRevenueAggregated: false,
    );
  }
}
