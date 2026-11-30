import 'package:studio_contracts/studio_contracts.dart';

const operationFactDecisionKinds = {'operationFactDecisionRecording'};

final class OperationFactDecisionRequest {
  const OperationFactDecisionRequest({
    required this.kind,
    this.omitsFactsOrDecisionOnDownloadSubmitReleaseArchiveOrOutput = false,
  });

  /// `operationFactDecisionRecording`.
  final String kind;

  /// True when a download, submit, release, archive,
  /// or output operation omits the license facts or
  /// the execution decision.
  final bool omitsFactsOrDecisionOnDownloadSubmitReleaseArchiveOrOutput;
}

final class OperationFactDecisionReceipt {
  const OperationFactDecisionReceipt({
    required this.admitted,
    required this.factsOrDecisionOmitted,
  });

  final bool admitted;

  /// Download, submit, release, archive, and output
  /// operations record both facts and the execution
  /// decision.
  final bool factsOrDecisionOmitted;
}

/// DEV-PURE s1a admission: download, submit,
/// release, archive, and output operations must
/// record both license facts and the execution
/// decision.
///
/// This does not officialize “构建完整性仍固定sourceRevision、文件SHA256与依赖SBOM”
/// (already complete under s1c 不覆盖 hash
/// integrity, Increment 3.35 MODEL_NAME_NOT_HASH,
/// and Increment 4.17 SharedObligationAdmission).
/// It does not officialize “不能把warning当供应商鉴权”
/// (already complete under the Increment 4.27
/// wrap). It does not officialize “分别记事件”
/// (Increment 4.40). Increment 4.40 officializes
/// only that fact, policy, decision, warning,
/// gate, and job event kinds must not be
/// collapsed. This does not invent I-013 job
/// archival or a packing runtime. Those bounds
/// are not re-qualified. Increment 4.39,
/// Increment 4.38, Increment 4.37, Increment
/// 4.36, Increment 4.35, Increment 4.34,
/// Increment 4.33, Increment 4.32, Increment
/// 4.31, Increment 4.30, and C.5 typography are
/// not re-qualified. A typography runtime,
/// packing runtime, secret-store, billing
/// runtime, paid API, and CommercialUseContext
/// evaluator are not invented. I-013 stays
/// partial. I-010 stays partial. Complete
/// OpenType shaping is not claimed. I-033
/// “真实资金对账仍未打开” is not cleared.
final class OperationFactDecisionAdmission {
  bool auditEventSeparationRequalified = false;
  bool consentRevocationRequalified = false;
  bool personalOutputRightRequalified = false;
  bool lamaTemporalRequalified = false;
  bool weightLicenseScopeRequalified = false;
  bool variantCapabilityRequalified = false;
  bool leaderboardLicenseRequalified = false;
  bool unknownFailureRequalified = false;
  bool licenseFactsEpochRequalified = false;
  bool sharedObligationRequalified = false;
  bool licenseProvenanceRequalified = false;
  bool unknownExtensionRequalified = false;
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

  OperationFactDecisionReceipt admit(OperationFactDecisionRequest request) {
    if (!operationFactDecisionKinds.contains(request.kind)) {
      throw const StudioException(
        'OPERATION_FACT_DECISION_KIND_UNKNOWN',
        'publication',
      );
    }
    if (request.omitsFactsOrDecisionOnDownloadSubmitReleaseArchiveOrOutput) {
      throw const StudioException(
        'OPERATION_MUST_RECORD_FACTS_AND_DECISION',
        'publication',
      );
    }
    return const OperationFactDecisionReceipt(
      admitted: true,
      factsOrDecisionOmitted: false,
    );
  }
}
