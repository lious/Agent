import 'package:studio_contracts/studio_contracts.dart';

const policyMigrationFillKinds = {'policyMigrationExplicitFill'};

final class PolicyMigrationFillRequest {
  const PolicyMigrationFillRequest({
    required this.kind,
    this.leavesMissingOldPolicyImplicit = false,
  });

  /// `policyMigrationExplicitFill`.
  final String kind;

  /// True when a missing old policy record is left
  /// implicit on migration instead of being
  /// explicitly filled with allow_with_warning.
  final bool leavesMissingOldPolicyImplicit;
}

final class PolicyMigrationFillReceipt {
  const PolicyMigrationFillReceipt({
    required this.admitted,
    required this.missingOldPolicyLeftImplicit,
  });

  final bool admitted;

  /// A missing old policy record is explicitly
  /// filled with allow_with_warning on migration.
  final bool missingOldPolicyLeftImplicit;
}

/// DEV-PURE s1c admission: when an old policy
/// record is missing during migration, the 1C
/// allow_with_warning default must be filled
/// explicitly.
///
/// This does not officialize “带风险产物不能标「已获授权/已通过商店审核」”
/// (already complete under I-033 “不代表许可grant”,
/// Increment 3.78, I-058 store-release /
/// V022_GATE_UNMET, and s1c Planner
/// “不自动取得服务访问或商店审核通过”). It does not
/// officialize “不因缺许可资料退回block” (already
/// complete under the 1C allow_with_warning
/// default and Increment 3.32, as recorded in
/// Increment 4.29). Increment 4.26 officializes
/// only PolicyRebaseReceipt for a same-scope
/// license fact or policy-hash change. Those
/// bounds are not re-qualified. Increment 4.41,
/// Increment 4.40, Increment 4.39, Increment
/// 4.38, Increment 4.37, Increment 4.36,
/// Increment 4.35, Increment 4.34, Increment
/// 4.33, Increment 4.32, Increment 4.31,
/// Increment 4.30, and C.5 typography are not
/// re-qualified. A typography runtime, packing
/// runtime, secret-store, billing runtime, paid
/// API, schema migrator, and
/// CommercialUseContext evaluator are not
/// invented. I-013 stays partial. I-010 stays
/// partial. Complete OpenType shaping is not
/// claimed. I-033 “真实资金对账仍未打开” is not
/// cleared.
final class PolicyMigrationFillAdmission {
  bool operationFactDecisionRequalified = false;
  bool auditEventSeparationRequalified = false;
  bool consentRevocationRequalified = false;
  bool personalOutputRightRequalified = false;
  bool lamaTemporalRequalified = false;
  bool policyRebaseRequalified = false;
  bool licenseExecutionRequalified = false;
  bool unknownDefaultRequalified = false;
  bool i033GrantRequalified = false;
  bool i058StoreReleaseRequalified = false;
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

  PolicyMigrationFillReceipt admit(PolicyMigrationFillRequest request) {
    if (!policyMigrationFillKinds.contains(request.kind)) {
      throw const StudioException(
        'POLICY_MIGRATION_FILL_KIND_UNKNOWN',
        'publication',
      );
    }
    if (request.leavesMissingOldPolicyImplicit) {
      throw const StudioException(
        'MISSING_POLICY_RECORD_MUST_BE_EXPLICITLY_FILLED',
        'publication',
      );
    }
    return const PolicyMigrationFillReceipt(
      admitted: true,
      missingOldPolicyLeftImplicit: false,
    );
  }
}
