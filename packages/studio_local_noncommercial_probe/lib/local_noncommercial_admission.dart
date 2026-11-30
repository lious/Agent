import 'package:studio_contracts/studio_contracts.dart';

const localNoncommercialKinds = {'localNoncommercial'};

final class LocalNoncommercialRequest {
  const LocalNoncommercialRequest({
    required this.kind,
    this.runsLocally = false,
    this.treatsLocalAsNonCommercial = false,
  });

  /// `localNoncommercial`.
  final String kind;

  /// True when the caller is describing a local or on-device run.
  final bool runsLocally;

  /// True when the caller treats that local run as automatically
  /// non-commercial.
  final bool treatsLocalAsNonCommercial;
}

final class LocalNoncommercialReceipt {
  const LocalNoncommercialReceipt({
    required this.admitted,
    required this.runsLocally,
    required this.localTreatedAsNonCommercial,
  });

  final bool admitted;
  final bool runsLocally;

  /// Always false. A local or on-device run is not automatically
  /// non-commercial.
  final bool localTreatedAsNonCommercial;
}

/// DEV-PURE s1b admission: a local or on-device run is not
/// automatically non-commercial.
///
/// This does not officialize “Kokoro权重Apache不覆盖eSpeak GPL”
/// (already complete under Increment 4.17 SharedObligationAdmission:
/// weights and phonemizer are separate itemized kinds, and each
/// must retain its own license). It does not officialize
/// “免费获客也不能自动视为非商业” (already complete under
/// Increment 4.13 FREE_ACQUISITION_NOT_AUTOMATICALLY_NONCOMMERCIAL).
/// Free acquisition and local deployment are different facts.
/// It does not officialize “OpenVoice可商用不使串接F5预训练变成可商用”,
/// “§2(d)输出可商业使用不等于商业运行权重获准”, “量化不绕过”,
/// “最终用户例外不解除发行方义务”,
/// “用户主动下载不自动免除发行方责任”,
/// “可信AppProfile商业角色不可被LLM/外部Skill/“个人模式”降级”,
/// “不因有API就推断获得自托管权利,” or “不伪造grant” again.
/// A CommercialUseContext evaluator, paid API, and packing
/// runtime are not invented. Increment 4.21, Increment 4.17,
/// Increment 4.20, Increment 4.11, Increment 3.35, Increment
/// 4.18, Increment 4.14, Increment 4.19, Increment 4.15,
/// Increment 4.16, and I-033 “不代表许可grant” are not
/// re-qualified. I-013 stays partial. I-033
/// “真实资金对账仍未打开” is not cleared.
final class LocalNoncommercialAdmission {
  bool subjectClassificationRequalified = false;
  bool sharedObligationRequalified = false;
  bool chainImplicationRequalified = false;
  bool operationImplicationRequalified = false;
  bool licenseProvenanceRequalified = false;
  bool personalRevenueObligationRequalified = false;
  bool unknownDefaultRequalified = false;
  bool restrictionDisclosureRequalified = false;
  bool endUserExceptionRequalified = false;
  bool publisherResponsibilityRequalified = false;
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

  LocalNoncommercialReceipt admit(LocalNoncommercialRequest request) {
    if (!localNoncommercialKinds.contains(request.kind)) {
      throw const StudioException(
        'LOCAL_NONCOMMERCIAL_KIND_UNKNOWN',
        'publication',
      );
    }
    if (request.treatsLocalAsNonCommercial) {
      throw const StudioException(
        'LOCAL_DOES_NOT_MEAN_NONCOMMERCIAL',
        'publication',
      );
    }
    return LocalNoncommercialReceipt(
      admitted: true,
      runsLocally: request.runsLocally,
      localTreatedAsNonCommercial: false,
    );
  }
}
