import 'package:studio_contracts/studio_contracts.dart';

const lamaTemporalKinds = {'lamaTemporalIsolation'};

final class LamaTemporalRequest {
  const LamaTemporalRequest({
    required this.kind,
    this.treatsFrameLamaAsTemporalInpainting = false,
  });

  /// `lamaTemporalIsolation`.
  final String kind;

  /// True when per-frame LaMa is treated as already-
  /// implemented temporal inpainting (for example
  /// ProPainter / E2FGVI temporal completion).
  final bool treatsFrameLamaAsTemporalInpainting;
}

final class LamaTemporalReceipt {
  const LamaTemporalReceipt({
    required this.admitted,
    required this.frameLamaIsTemporalInpainting,
  });

  final bool admitted;

  /// Per-frame LaMa is not already-implemented
  /// temporal inpainting.
  final bool frameLamaIsTemporalInpainting;
}

/// DEV-PURE s1b admission: per-frame LaMa must not
/// be passed off as already-implemented temporal
/// inpainting.
///
/// This does not officialize “本轮不扩展承诺其他V2/V3”
/// (already complete under Increment 4.23
/// PRIOR_VERSION_EVIDENCE_NOT_INHERITED, Increment
/// 4.25 API_LICENSE_DOES_NOT_TRANSFER_TO_OTHER_WEIGHTS,
/// and Increment 3.35 MODEL_NAME_NOT_HASH /
/// “不能按系列名启用”). It does not officialize
/// “API授权事实另评” or invent a paid API. Increment
/// 4.35 officializes only that official variants are
/// not capability-interchangeable. I-058
/// FIXTURES_UNQUALIFIED officializes only that
/// fixtures do not qualify unverified capabilities.
/// Those bounds are not re-qualified. Increment
/// 4.36, Increment 4.34, Increment 4.33, Increment
/// 4.32, Increment 4.31, Increment 4.30, and C.5
/// typography are not re-qualified. A typography
/// runtime, packing runtime, secret-store, billing
/// runtime, paid API, capability catalog runtime,
/// and CommercialUseContext evaluator are not
/// invented. I-013 stays partial. I-010 stays
/// partial. Complete OpenType shaping is not
/// claimed. I-033 “真实资金对账仍未打开” is not
/// cleared.
final class LamaTemporalAdmission {
  bool weightLicenseScopeRequalified = false;
  bool variantCapabilityRequalified = false;
  bool leaderboardLicenseRequalified = false;
  bool unknownFailureRequalified = false;
  bool licenseFactsEpochRequalified = false;
  bool unknownExtensionRequalified = false;
  bool apiLicenseScopeRequalified = false;
  bool evidenceInheritanceRequalified = false;
  bool licenseProvenanceRequalified = false;
  bool i058FixturesRequalified = false;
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

  LamaTemporalReceipt admit(LamaTemporalRequest request) {
    if (!lamaTemporalKinds.contains(request.kind)) {
      throw const StudioException(
        'LAMA_TEMPORAL_KIND_UNKNOWN',
        'publication',
      );
    }
    if (request.treatsFrameLamaAsTemporalInpainting) {
      throw const StudioException(
        'FRAME_LAMA_NOT_TEMPORAL_INPAINTING',
        'publication',
      );
    }
    return const LamaTemporalReceipt(
      admitted: true,
      frameLamaIsTemporalInpainting: false,
    );
  }
}
