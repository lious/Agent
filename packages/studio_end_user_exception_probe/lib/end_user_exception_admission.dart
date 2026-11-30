import 'package:studio_contracts/studio_contracts.dart';

const endUserExceptionKinds = {'endUserException'};

final class EndUserExceptionRequest {
  const EndUserExceptionRequest({
    required this.kind,
    this.endUserExceptionInvoked = false,
    this.endUserExceptionExemptsPublisher = false,
  });

  /// `endUserException`.
  final String kind;

  /// True when the caller invokes a license end-user exception.
  final bool endUserExceptionInvoked;

  /// True when the caller treats that end-user exception as
  /// lifting the publisher's own obligations.
  final bool endUserExceptionExemptsPublisher;
}

final class EndUserExceptionReceipt {
  const EndUserExceptionReceipt({
    required this.admitted,
    required this.endUserExceptionInvoked,
    required this.publisherExemptedByEndUserException,
  });

  final bool admitted;
  final bool endUserExceptionInvoked;

  /// Always false. A license end-user exception does not
  /// lift the publisher's obligations.
  final bool publisherExemptedByEndUserException;
}

/// DEV-PURE s1b admission: a license end-user exception does
/// not lift the publisher's obligations.
///
/// This does not officialize “用户主动下载不自动免除发行方责任”
/// (already complete under Increment 4.15
/// USER_DOWNLOAD_DOES_NOT_EXEMPT_PUBLISHER). A user-initiated
/// download and a license end-user exception are different
/// facts. It does not officialize “可信AppProfile商业角色不可被LLM/外部Skill/“个人模式”降级”,
/// “不因有API就推断获得自托管权利,” or “不伪造grant” again.
/// It does not officialize the same s1b row's revenue cap,
/// enterprise authorization, or affiliate aggregation. A
/// CommercialUseContext evaluator, paid API, packing runtime,
/// and secret-store are not invented. Increment 4.18,
/// Increment 3.35, Increment 4.14, Increment 4.17, Increment
/// 4.16, Increment 4.11, Increment 4.13, and I-033
/// “不代表许可grant” are not re-qualified. I-013 stays
/// partial. I-033 “真实资金对账仍未打开” is not cleared.
final class EndUserExceptionAdmission {
  bool publisherResponsibilityRequalified = false;
  bool unknownDefaultRequalified = false;
  bool restrictionDisclosureRequalified = false;
  bool licenseProvenanceRequalified = false;
  bool sharedObligationRequalified = false;
  bool distributionCompatibilityRequalified = false;
  bool operationImplicationRequalified = false;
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

  EndUserExceptionReceipt admit(EndUserExceptionRequest request) {
    if (!endUserExceptionKinds.contains(request.kind)) {
      throw const StudioException(
        'END_USER_EXCEPTION_KIND_UNKNOWN',
        'publication',
      );
    }
    if (request.endUserExceptionExemptsPublisher) {
      throw const StudioException(
        'END_USER_EXCEPTION_DOES_NOT_EXEMPT_PUBLISHER',
        'publication',
      );
    }
    return EndUserExceptionReceipt(
      admitted: true,
      endUserExceptionInvoked: request.endUserExceptionInvoked,
      publisherExemptedByEndUserException: false,
    );
  }
}
