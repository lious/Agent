import 'package:studio_contracts/studio_contracts.dart';

const weightLicenseScopeKinds = {'weightLicenseNotApiContract'};

final class WeightLicenseScopeRequest {
  const WeightLicenseScopeRequest({
    required this.kind,
    this.treatsWeightLicenseAsApiSubscription = false,
  });

  /// `weightLicenseNotApiContract`.
  final String kind;

  /// True when a weight-pack license (for example
  /// the FLUX.1-dev NC License v1.1.1) is treated
  /// as an API subscription contract.
  final bool treatsWeightLicenseAsApiSubscription;
}

final class WeightLicenseScopeReceipt {
  const WeightLicenseScopeReceipt({
    required this.admitted,
    required this.weightLicenseIsApiSubscription,
  });

  final bool admitted;

  /// A weight-pack license is not an API
  /// subscription contract.
  final bool weightLicenseIsApiSubscription;
}

/// DEV-PURE s1b admission: a weight-pack license
/// must not be treated as an API subscription
/// contract.
///
/// This does not officialize “provider因许可拒绝的事实仍providerRefusal，不绕其鉴权/另接口/另一账号”
/// (already complete under s1c 不覆盖, Increment
/// 3.32 HTTP_403_NOT_LICENSE_WARNING and
/// LICENSE_GAP_NO_AUTO_SWITCH, and the Increment
/// 4.27 wrap of “不能把warning当供应商鉴权”). It
/// does not officialize “合法获授权API输出独立核验”
/// or invent a paid API. Increment 4.25 officializes
/// only that an API license does not transfer to
/// other weights. Increment 4.11 officializes only
/// that an admitted A does not imply self-hosting.
/// Those bounds are not re-qualified. Increment
/// 4.35, Increment 4.34, Increment 4.33, Increment
/// 4.32, Increment 4.31, Increment 4.30, and C.5
/// typography are not re-qualified. A typography
/// runtime, packing runtime, secret-store, billing
/// runtime, paid API, second-account runtime,
/// alternate-endpoint runtime, auth-bypass runtime,
/// and CommercialUseContext evaluator are not
/// invented. I-013 stays partial. I-010 stays
/// partial. Complete OpenType shaping is not
/// claimed. I-033 “真实资金对账仍未打开” is not
/// cleared.
final class WeightLicenseScopeAdmission {
  bool variantCapabilityRequalified = false;
  bool leaderboardLicenseRequalified = false;
  bool unknownFailureRequalified = false;
  bool licenseFactsEpochRequalified = false;
  bool unknownExtensionRequalified = false;
  bool apiLicenseScopeRequalified = false;
  bool operationImplicationRequalified = false;
  bool evidenceInheritanceRequalified = false;
  bool licenseProvenanceRequalified = false;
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

  WeightLicenseScopeReceipt admit(WeightLicenseScopeRequest request) {
    if (!weightLicenseScopeKinds.contains(request.kind)) {
      throw const StudioException(
        'WEIGHT_LICENSE_SCOPE_KIND_UNKNOWN',
        'publication',
      );
    }
    if (request.treatsWeightLicenseAsApiSubscription) {
      throw const StudioException(
        'WEIGHT_LICENSE_IS_NOT_API_SUBSCRIPTION',
        'publication',
      );
    }
    return const WeightLicenseScopeReceipt(
      admitted: true,
      weightLicenseIsApiSubscription: false,
    );
  }
}
