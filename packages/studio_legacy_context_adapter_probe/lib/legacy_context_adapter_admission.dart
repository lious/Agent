import 'package:studio_contracts/studio_contracts.dart';

const legacyContextAdapterKinds = {'legacyContextAdapterOnly'};

final class LegacyContextAdapterRequest {
  const LegacyContextAdapterRequest({
    required this.kind,
    this.treatsLegacyEightDContextAsStandaloneAllow = false,
  });

  /// `legacyContextAdapterOnly`.
  final String kind;

  /// True when the old 8D context is treated as
  /// sufficient by itself to allow, rather than
  /// as an adapter layer only.
  final bool treatsLegacyEightDContextAsStandaloneAllow;
}

final class LegacyContextAdapterReceipt {
  const LegacyContextAdapterReceipt({
    required this.admitted,
    required this.legacyEightDContextAllowedAlone,
  });

  final bool admitted;

  /// The old 8D context is only an adapter
  /// layer and must not allow alone.
  final bool legacyEightDContextAllowedAlone;
}

/// DEV-PURE s1a admission: the old 8D context
/// is only an adapter layer and must not
/// allow alone.
///
/// This does not officialize “API条款/竞争归类/商业报价未核实不编造”
/// (already complete under Increment 4.18
/// UNKNOWN_COMPETES_TREATED_AS_FALSE and
/// UNKNOWN_REVENUE_TREATED_AS_ZERO, I-033
/// “不代表许可grant”, and Increment 3.78).
/// It does not officialize “经营角色由可信配置签发，不允许请求自己选个人豁免”
/// or “可信AppProfile商业角色不可被LLM/外部Skill/「个人模式」降级”
/// (already complete under Increment 3.35
/// ROLE_NOT_TRUSTED_CONFIG and
/// PERSONAL_EXEMPTION_SELF_SELECTED, as
/// recorded in Increment 4.18 and Increment
/// 4.07). Those bounds are not re-qualified.
/// A CommercialUseContext evaluator is not
/// invented. Increment 4.42, Increment 4.41,
/// Increment 4.40, Increment 4.39, Increment
/// 4.38, Increment 4.37, Increment 4.36,
/// Increment 4.35, Increment 4.34, Increment
/// 4.33, Increment 4.32, Increment 4.31,
/// Increment 4.30, and C.5 typography are not
/// re-qualified. A typography runtime, packing
/// runtime, secret-store, billing runtime,
/// paid API, and schema migrator are not
/// invented. I-013 stays partial. I-010 stays
/// partial. Complete OpenType shaping is not
/// claimed. I-033 “真实资金对账仍未打开” is not
/// cleared.
final class LegacyContextAdapterAdmission {
  bool policyMigrationFillRequalified = false;
  bool operationFactDecisionRequalified = false;
  bool auditEventSeparationRequalified = false;
  bool consentRevocationRequalified = false;
  bool unknownDefaultRequalified = false;
  bool roleTrustedConfigRequalified = false;
  bool personalExemptionRequalified = false;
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
  bool schemaMigratorInvented = false;

  LegacyContextAdapterReceipt admit(LegacyContextAdapterRequest request) {
    if (!legacyContextAdapterKinds.contains(request.kind)) {
      throw const StudioException(
        'LEGACY_CONTEXT_ADAPTER_KIND_UNKNOWN',
        'publication',
      );
    }
    if (request.treatsLegacyEightDContextAsStandaloneAllow) {
      throw const StudioException(
        'LEGACY_8D_CONTEXT_MUST_NOT_ALLOW_ALONE',
        'publication',
      );
    }
    return const LegacyContextAdapterReceipt(
      admitted: true,
      legacyEightDContextAllowedAlone: false,
    );
  }
}
