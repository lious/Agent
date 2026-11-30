import 'package:studio_contracts/studio_contracts.dart';

const userAssetSharingKinds = {'userAssetSharing'};

final class UserAssetSharingRequest {
  const UserAssetSharingRequest({
    required this.kind,
    this.policyInvoked = false,
    this.claimsGrantsSourceSharing = false,
    this.claimsGrantsPortraitSharing = false,
    this.claimsGrantsVoiceSharing = false,
  });

  /// `userAssetSharing`.
  final String kind;

  /// True when the 1C license-execution or archive policy
  /// is invoked.
  final bool policyInvoked;

  /// True when the caller treats that policy as granting
  /// sharing rights over user source materials.
  final bool claimsGrantsSourceSharing;

  /// True when the caller treats that policy as granting
  /// sharing rights over portraits.
  final bool claimsGrantsPortraitSharing;

  /// True when the caller treats that policy as granting
  /// sharing rights over voice.
  final bool claimsGrantsVoiceSharing;
}

final class UserAssetSharingReceipt {
  const UserAssetSharingReceipt({
    required this.admitted,
    required this.policyInvoked,
    required this.sourceSharingGranted,
    required this.portraitSharingGranted,
    required this.voiceSharingGranted,
  });

  final bool admitted;
  final bool policyInvoked;

  /// Always false. The 1C policy does not grant sharing
  /// rights over user source materials.
  final bool sourceSharingGranted;

  /// Always false. The 1C policy does not grant sharing
  /// rights over portraits.
  final bool portraitSharingGranted;

  /// Always false. The 1C policy does not grant sharing
  /// rights over voice.
  final bool voiceSharingGranted;
}

/// DEV-PURE s1c admission: the 1C license-execution or
/// archive policy does not grant sharing rights over user
/// source materials, portraits, or voice.
///
/// This does not officialize “不以缺证据另名硬阻断” or
/// “不因缺许可资料退回block” (already complete under the 1C
/// allow_with_warning default / ADR 0001 and Increment 3.32).
/// It does not officialize “未实现策略的旧App标不支持，不能伪称当前App已执行”.
/// It does not re-qualify I-033 “费用/上传/肖像同意不能被许可warning豁免”,
/// I-053 WARNING_DOES_NOT_EXEMPT, or ADR 0229 packing /
/// session / omitted-history. A packing runtime, secret-store,
/// billing runtime, paid API, and CommercialUseContext
/// evaluator are not invented. I-013 stays partial. I-033
/// “真实资金对账仍未打开” is not cleared. I-010 stays partial
/// and is not re-qualified.
final class UserAssetSharingAdmission {
  bool licenseExecutionRequalified = false;
  bool oldAppPolicyRequalified = false;
  bool i033ConsentExemptRequalified = false;
  bool i033GrantRequalified = false;
  bool i053WarningExemptRequalified = false;
  bool packingClusterReopened = false;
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
  bool realDeviceClaimed = false;
  bool realDeviceQualificationInvented = false;
  bool fundReconciliationOpened = false;
  bool typographyRuntimeInvented = false;
  bool i010Requalified = false;

  UserAssetSharingReceipt admit(UserAssetSharingRequest request) {
    if (!userAssetSharingKinds.contains(request.kind)) {
      throw const StudioException(
        'USER_ASSET_SHARING_KIND_UNKNOWN',
        'publication',
      );
    }
    if (request.claimsGrantsSourceSharing) {
      throw const StudioException(
        'POLICY_DOES_NOT_GRANT_SOURCE_SHARING',
        'publication',
      );
    }
    if (request.claimsGrantsPortraitSharing) {
      throw const StudioException(
        'POLICY_DOES_NOT_GRANT_PORTRAIT_SHARING',
        'publication',
      );
    }
    if (request.claimsGrantsVoiceSharing) {
      throw const StudioException(
        'POLICY_DOES_NOT_GRANT_VOICE_SHARING',
        'publication',
      );
    }
    return UserAssetSharingReceipt(
      admitted: true,
      policyInvoked: request.policyInvoked,
      sourceSharingGranted: false,
      portraitSharingGranted: false,
      voiceSharingGranted: false,
    );
  }
}
