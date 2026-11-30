import 'package:studio_contracts/studio_contracts.dart';

const legalSelfContainedKinds = {'legalSelfContainedLabel'};

final class LegalSelfContainedRequest {
  const LegalSelfContainedRequest({
    required this.kind,
    required this.sourceCompleteness,
    this.claimsLegallySelfContained = false,
  });

  /// `legalSelfContainedLabel`.
  final String kind;

  /// Technical Increment 2.50 / s5d sourceCompleteness
  /// (selfContained, proxyOnly, externalRefs, or incomplete).
  /// Echoed only; this admission does not recompute it.
  final String sourceCompleteness;

  /// True when the caller labels the package “合法自包含.”
  final bool claimsLegallySelfContained;
}

final class LegalSelfContainedReceipt {
  const LegalSelfContainedReceipt({
    required this.admitted,
    required this.legallySelfContained,
    required this.sourceCompleteness,
  });

  final bool admitted;

  /// Always false. Technical sourceCompleteness is not a
  /// legal self-containment claim.
  final bool legallySelfContained;
  final String sourceCompleteness;
}

/// DEV-PURE 1C admission: a package must not be labeled
/// legally self-contained. Technical sourceCompleteness=
/// selfContained means the required edit/render sources
/// are packed; it is not a legal redistribution claim.
///
/// This does not re-qualify FONT_REDISTRIBUTION_FACT,
/// I-033 “不代表许可grant,” Increment 2.50 packMode /
/// sourceCompleteness, or Increment 3.41
/// OutputAssuranceAdmission. It does not officialize
/// “商业再分发许可缺口按1C仅提示，不剔除用户选定收集的字节”
/// (already complete under FONT_REDISTRIBUTION_FACT,
/// Increment 3.32, and s5d). It does not reopen
/// Increment 4.11 OperationImplicationAdmission. A
/// packing runtime, paid API, and job-archival
/// coordinator are not invented. I-013 stays partial.
/// I-033 “真实资金对账仍未打开” is not cleared.
final class LegalSelfContainedAdmission {
  bool fontRedistributionRequalified = false;
  bool i033GrantRequalified = false;
  bool sourceCompletenessRequalified = false;
  bool packModeRequalified = false;
  bool outputAssuranceRequalified = false;
  bool commercialRedistributionOfficialized = false;
  bool operationImplicationRequalified = false;
  bool licenseExecutionRequalified = false;
  bool paidApiCalled = false;
  bool jobArchivalInvented = false;
  bool quoteApplyStarted = false;
  bool secretStoreInvented = false;
  bool packingRuntimeInvented = false;

  LegalSelfContainedReceipt admit(LegalSelfContainedRequest request) {
    if (!legalSelfContainedKinds.contains(request.kind)) {
      throw const StudioException(
        'LEGAL_SELF_CONTAINED_KIND_UNKNOWN',
        'publication',
      );
    }
    if (request.claimsLegallySelfContained) {
      throw const StudioException(
        'LEGAL_SELF_CONTAINED_FORBIDDEN',
        'publication',
      );
    }
    return LegalSelfContainedReceipt(
      admitted: true,
      legallySelfContained: false,
      sourceCompleteness: request.sourceCompleteness,
    );
  }
}
