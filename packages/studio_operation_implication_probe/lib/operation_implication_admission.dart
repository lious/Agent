import 'package:studio_contracts/studio_contracts.dart';

const operationImplicationKinds = {'operationImplication'};
const commercialOperations = {'C', 'H', 'D', 'T', 'Q', 'R', 'A', 'O'};

final class OperationImplicationRequest {
  const OperationImplicationRequest({
    required this.kind,
    required this.operation,
    this.impliesHosting = false,
    this.impliesDistribution = false,
    this.impliesSelfHosting = false,
    this.reverseAuthorizesWeightRun = false,
  });

  /// `operationImplication`.
  final String kind;

  /// s1a operation: C, H, D, T, Q, R, A, or O.
  final String operation;

  /// True when the caller treats an admitted C as also
  /// authorizing commercial hosting (H).
  final bool impliesHosting;

  /// True when the caller treats an admitted C as also
  /// authorizing in-app weight distribution (D).
  final bool impliesDistribution;

  /// True when the caller treats an admitted A (authorized
  /// third-party API) as also authorizing self-hosting.
  final bool impliesSelfHosting;

  /// True when the caller treats an admitted O (commercial
  /// output) as reverse-authorizing a disallowed weight run.
  final bool reverseAuthorizesWeightRun;
}

final class OperationImplicationReceipt {
  const OperationImplicationReceipt({
    required this.admitted,
    required this.operation,
    required this.hostingImplied,
    required this.distributionImplied,
    required this.selfHostingImplied,
    required this.weightRunReverseAuthorized,
  });

  final bool admitted;
  final String operation;
  final bool hostingImplied;
  final bool distributionImplied;
  final bool selfHostingImplied;
  final bool weightRunReverseAuthorized;
}

/// DEV-PURE s1a admission: admitting C does not imply H or D;
/// admitting A does not imply self-hosting; admitting O does
/// not reverse-authorize a disallowed weight run.
///
/// This does not officialize “商业再分发许可缺口按1C仅提示，不剔除
/// 用户选定收集的字节” (already complete under
/// FONT_REDISTRIBUTION_FACT, Increment 3.32
/// LicenseExecutionAdmission, and s5d “再分发/执行许可分开”).
/// It does not officialize “禁止标合法自包含.” It does not
/// re-qualify Increment 3.35 LicenseProvenanceAdmission,
/// Increment 4.10 CrossAppRecheckAdmission, I-001 session
/// isolation, or Increment 2.50 packMode. A paid API, quote
/// or apply path, generation runtime, and job-archival
/// coordinator are not invented. I-013 stays partial. I-033
/// “真实资金对账仍未打开” is not cleared.
final class OperationImplicationAdmission {
  bool fontRedistributionRequalified = false;
  bool licenseExecutionRequalified = false;
  bool licenseProvenanceRequalified = false;
  bool crossAppRecheckRequalified = false;
  bool modelsReferencedRequalified = false;
  bool packModeRequalified = false;
  bool commercialRedistributionOfficialized = false;
  bool legallySelfContainedOfficialized = false;
  bool paidApiCalled = false;
  bool jobArchivalInvented = false;
  bool quoteApplyStarted = false;
  bool secretStoreInvented = false;
  bool appGroupRuntimeInvented = false;

  OperationImplicationReceipt admit(OperationImplicationRequest request) {
    if (!operationImplicationKinds.contains(request.kind) ||
        !commercialOperations.contains(request.operation)) {
      throw const StudioException(
        'OPERATION_IMPLICATION_KIND_UNKNOWN',
        'publication',
      );
    }
    if (request.operation == 'C' && request.impliesHosting) {
      throw const StudioException('C_DOES_NOT_IMPLY_H', 'publication');
    }
    if (request.operation == 'C' && request.impliesDistribution) {
      throw const StudioException('C_DOES_NOT_IMPLY_D', 'publication');
    }
    if (request.operation == 'A' && request.impliesSelfHosting) {
      throw const StudioException(
        'A_DOES_NOT_IMPLY_SELF_HOSTING',
        'publication',
      );
    }
    if (request.operation == 'O' && request.reverseAuthorizesWeightRun) {
      throw const StudioException(
        'O_DOES_NOT_REVERSE_AUTHORIZE_WEIGHT_RUN',
        'publication',
      );
    }
    return OperationImplicationReceipt(
      admitted: true,
      operation: request.operation,
      hostingImplied: false,
      distributionImplied: false,
      selfHostingImplied: false,
      weightRunReverseAuthorized: false,
    );
  }
}
