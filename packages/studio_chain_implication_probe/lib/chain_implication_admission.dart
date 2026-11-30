import 'package:studio_contracts/studio_contracts.dart';

const chainImplicationKinds = {'chainImplication'};

final class ChainImplicationRequest {
  const ChainImplicationRequest({
    required this.kind,
    this.componentCommercializable = false,
    this.treatsChainedComponentAsCommercial = false,
  });

  /// `chainImplication`.
  final String kind;

  /// True when one component in a chain is commercializable.
  final bool componentCommercializable;

  /// True when the caller treats that as also making a chained
  /// or composed component, or the pipeline, commercializable.
  final bool treatsChainedComponentAsCommercial;
}

final class ChainImplicationReceipt {
  const ChainImplicationReceipt({
    required this.admitted,
    required this.componentCommercializable,
    required this.chainedComponentMadeCommercial,
  });

  final bool admitted;
  final bool componentCommercializable;

  /// Always false. One component being commercializable does
  /// not make a chained component or pipeline commercializable.
  final bool chainedComponentMadeCommercial;
}

/// DEV-PURE s1b admission: one component being commercializable
/// does not make a chained or composed component, or the
/// pipeline, commercializable.
///
/// This does not officialize Increment 4.17
/// SharedObligationAdmission (per-component rights verification
/// and retained license/NOTICE/modification/attribution/AUP).
/// Itemized verification of a single component is not a
/// chain-implication bound. It does not officialize
/// “§2(d)输出可商业使用不等于商业运行权重获准”,
/// “量化不绕过”, “最终用户例外不解除发行方义务”,
/// “用户主动下载不自动免除发行方责任”,
/// “可信AppProfile商业角色不可被LLM/外部Skill/“个人模式”降级”,
/// “不因有API就推断获得自托管权利,” or “不伪造grant” again.
/// A paid API, packing runtime, and CommercialUseContext
/// evaluator are not invented. Increment 4.20, Increment 4.11,
/// Increment 3.35, Increment 4.18, Increment 4.14, Increment
/// 4.19, Increment 4.15, Increment 4.16, Increment 4.13, and
/// I-033 “不代表许可grant” are not re-qualified. I-013 stays
/// partial. I-033 “真实资金对账仍未打开” is not cleared.
final class ChainImplicationAdmission {
  bool sharedObligationRequalified = false;
  bool operationImplicationRequalified = false;
  bool licenseProvenanceRequalified = false;
  bool personalRevenueObligationRequalified = false;
  bool unknownDefaultRequalified = false;
  bool restrictionDisclosureRequalified = false;
  bool endUserExceptionRequalified = false;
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

  ChainImplicationReceipt admit(ChainImplicationRequest request) {
    if (!chainImplicationKinds.contains(request.kind)) {
      throw const StudioException(
        'CHAIN_IMPLICATION_KIND_UNKNOWN',
        'publication',
      );
    }
    if (request.treatsChainedComponentAsCommercial) {
      throw const StudioException(
        'COMPONENT_COMMERCIAL_DOES_NOT_MAKE_CHAIN_COMMERCIAL',
        'publication',
      );
    }
    return ChainImplicationReceipt(
      admitted: true,
      componentCommercializable: request.componentCommercializable,
      chainedComponentMadeCommercial: false,
    );
  }
}
