import 'package:studio_contracts/studio_contracts.dart';

const personalOutputRightKinds = {'personalOutputRightPreservation'};

final class PersonalOutputRightRequest {
  const PersonalOutputRightRequest({
    required this.kind,
    this.erasesPersonalCommercialOutputRight = false,
  });

  /// `personalOutputRightPreservation`.
  final String kind;

  /// True when a personal-creation, client-work, or
  /// sell-output exception (for example the YuE2
  /// personal addendum) is treated as erasing the
  /// personal commercial output right.
  final bool erasesPersonalCommercialOutputRight;
}

final class PersonalOutputRightReceipt {
  const PersonalOutputRightReceipt({
    required this.admitted,
    required this.personalCommercialOutputRightErased,
  });

  final bool admitted;

  /// A personal exception must not erase the
  /// personal commercial output right.
  final bool personalCommercialOutputRightErased;
}

/// DEV-PURE s1b admission: a personal-creation
/// exception must not be read as erasing the
/// personal commercial output right.
///
/// This does not officialize “商业/安全审核备案及完整条款须按目标地域/用途闭合”
/// (already complete under Increment 4.14
/// territory/restriction disclosure, Increment
/// 4.16 declared distribution compatibility
/// checks, Increment 4.18
/// TERRITORY_MUST_NOT_BE_EMPTY, Increment 4.10
/// region/operation recheck, and Increment 4.27
/// UNCLOSED_CHAIN_DOES_NOT_BAN_ALL_OUTPUTS). It
/// does not officialize “也不推导托管运营权”
/// (already complete under Increment 4.24
/// PERSONAL_EXCEPTION_DOES_NOT_DERIVE_HOSTING).
/// Increment 4.27 officializes only that an
/// unclosed chain must not be rewritten as a
/// blanket output ban. Increment 3.41 officializes
/// only that output does not guarantee exclusivity,
/// copyrightability, or non-infringement. Those
/// bounds are not re-qualified. Increment 4.37,
/// Increment 4.36, Increment 4.35, Increment 4.34,
/// Increment 4.33, Increment 4.32, Increment 4.31,
/// Increment 4.30, and C.5 typography are not
/// re-qualified. A typography runtime, packing
/// runtime, secret-store, billing runtime, paid
/// API, store-terms runtime, and
/// CommercialUseContext evaluator are not
/// invented. I-013 stays partial. I-010 stays
/// partial. Complete OpenType shaping is not
/// claimed. I-033 “真实资金对账仍未打开” is not
/// cleared.
final class PersonalOutputRightAdmission {
  bool lamaTemporalRequalified = false;
  bool weightLicenseScopeRequalified = false;
  bool variantCapabilityRequalified = false;
  bool leaderboardLicenseRequalified = false;
  bool unknownFailureRequalified = false;
  bool licenseFactsEpochRequalified = false;
  bool unknownExtensionRequalified = false;
  bool personalExceptionScopeRequalified = false;
  bool unknownOutputBanRequalified = false;
  bool restrictionDisclosureRequalified = false;
  bool distributionCompatibilityRequalified = false;
  bool unknownDefaultRequalified = false;
  bool crossAppRecheckRequalified = false;
  bool outputAssuranceRequalified = false;
  bool i033GrantRequalified = false;
  bool workbenchChromeRequalified = false;
  bool typographyC5Requalified = false;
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
  bool trainingRuntimeInvented = false;
  bool typographyRuntimeInvented = false;
  bool capabilityCatalogInvented = false;
  bool realDeviceClaimed = false;
  bool realDeviceQualificationInvented = false;
  bool fundReconciliationOpened = false;
  bool schemaV10Merged = false;
  bool editProposalsInvented = false;
  bool foundationAppRewritten = false;
  bool i010Requalified = false;
  bool completeOpenTypeShapingClaimed = false;
  bool losslessAssRoundTripClaimed = false;
  bool bitIdenticalGpuClaimed = false;
  bool secondAccountRuntimeInvented = false;
  bool alternateEndpointInvented = false;
  bool authBypassRuntimeInvented = false;

  PersonalOutputRightReceipt admit(PersonalOutputRightRequest request) {
    if (!personalOutputRightKinds.contains(request.kind)) {
      throw const StudioException(
        'PERSONAL_OUTPUT_RIGHT_KIND_UNKNOWN',
        'publication',
      );
    }
    if (request.erasesPersonalCommercialOutputRight) {
      throw const StudioException(
        'PERSONAL_COMMERCIAL_OUTPUT_RIGHT_NOT_ERASED',
        'publication',
      );
    }
    return const PersonalOutputRightReceipt(
      admitted: true,
      personalCommercialOutputRightErased: false,
    );
  }
}
