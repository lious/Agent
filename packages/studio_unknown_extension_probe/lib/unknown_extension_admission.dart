import 'package:studio_contracts/studio_contracts.dart';

const unknownExtensionKinds = {'unknownExtensionReadOnly'};

final class UnknownExtensionRequest {
  const UnknownExtensionRequest({
    required this.kind,
    this.extensionRecognized = false,
    this.treatsUnknownAsWritable = false,
  });

  /// `unknownExtensionReadOnly`.
  final String kind;

  /// True when the client recognizes the extension.
  final bool extensionRecognized;

  /// True when the caller treats an unrecognized extension
  /// as writable or editable.
  final bool treatsUnknownAsWritable;
}

final class UnknownExtensionReceipt {
  const UnknownExtensionReceipt({
    required this.admitted,
    required this.extensionRecognized,
    required this.readOnly,
  });

  final bool admitted;
  final bool extensionRecognized;

  /// True when the extension is not recognized. An unknown
  /// extension must be presented read-only.
  final bool readOnly;
}

/// DEV-PURE s1a admission: when an old client does not
/// recognize an extension, that extension must be presented
/// read-only and must not be treated as writable.
///
/// This does not officialize “不要求逐次上传凭证或额外风险勾选才能继续”
/// or “默认不是隐性needsReview排队” (already complete under the
/// 1C allow_with_warning default and I-058
/// WARNING_IS_NOT_HARD_BLOCK). It does not officialize
/// “不以缺证据另名硬阻断”, “不因缺许可资料退回block”, or
/// “用户源素材/肖像/voice不因本策略获共享权”. It does not
/// officialize “不向additionalProperties:false对象塞新字段”
/// or “授权私密证明不进入可移植工程包”. Increment 4.28
/// OldAppPolicyAdmission, Increment 4.30 workbench and
/// semantic-tree contracts, and Project 2.0.0 root schema
/// are not re-qualified. Schema v10 and edit_proposals are
/// not merged. A typography runtime, packing runtime, and
/// CommercialUseContext evaluator are not invented. I-013
/// stays partial. I-010 stays partial. I-033
/// “真实资金对账仍未打开” is not cleared.
final class UnknownExtensionAdmission {
  bool userAssetSharingRequalified = false;
  bool oldAppPolicyRequalified = false;
  bool licenseExecutionRequalified = false;
  bool releaseQualifierRequalified = false;
  bool workbenchChromeRequalified = false;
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
  bool trainingRuntimeInvented = false;
  bool typographyRuntimeInvented = false;
  bool realDeviceClaimed = false;
  bool realDeviceQualificationInvented = false;
  bool fundReconciliationOpened = false;
  bool schemaV10Merged = false;
  bool editProposalsInvented = false;
  bool foundationAppRewritten = false;
  bool i010Requalified = false;

  UnknownExtensionReceipt admit(UnknownExtensionRequest request) {
    if (!unknownExtensionKinds.contains(request.kind)) {
      throw const StudioException(
        'UNKNOWN_EXTENSION_KIND_UNKNOWN',
        'publication',
      );
    }
    if (!request.extensionRecognized && request.treatsUnknownAsWritable) {
      throw const StudioException(
        'UNKNOWN_EXTENSION_MUST_BE_READ_ONLY',
        'publication',
      );
    }
    return UnknownExtensionReceipt(
      admitted: true,
      extensionRecognized: request.extensionRecognized,
      readOnly: !request.extensionRecognized,
    );
  }
}
