import 'package:studio_contracts/studio_contracts.dart';

const crossAppRecheckKinds = {'crossAppRecheck'};

final class CrossAppRecheckRequest {
  const CrossAppRecheckRequest({
    required this.kind,
    required this.sourceAppId,
    required this.targetAppId,
    required this.sourceSubject,
    required this.targetSubject,
    required this.sourceRegion,
    required this.targetRegion,
    required this.sourceOperation,
    required this.targetOperation,
    this.subjectRechecked = false,
    this.regionRechecked = false,
    this.operationRechecked = false,
  });

  /// `crossAppRecheck`.
  final String kind;

  final String sourceAppId, targetAppId;
  final String sourceSubject, targetSubject;
  final String sourceRegion, targetRegion;

  /// s1a operation such as C, H, D, T, Q, R, A, or O.
  final String sourceOperation, targetOperation;

  /// True only when the target subject, region, or operation
  /// was explicitly rechecked for the target app.
  final bool subjectRechecked, regionRechecked, operationRechecked;
}

final class CrossAppRecheckReceipt {
  const CrossAppRecheckReceipt({
    required this.admitted,
    required this.recheckedAgainstTarget,
    required this.targetSubject,
    required this.targetRegion,
    required this.targetOperation,
  });

  final bool admitted;
  final bool recheckedAgainstTarget;
  final String targetSubject, targetRegion, targetOperation;
}

/// DEV-PURE s1a admission: crossing apps must recheck authorization
/// against the target subject, region, and operation.
///
/// This does not officialize “未选择收集或物理缺失的权重列引用/缺失清单”
/// (already complete under MODELS_REFERENCED_NOT_DOWNLOADED and
/// Increment 2.50 packMode / missingExternalRefs /
/// omission.impact=reproGeneration). It does not officialize
/// “商业再分发许可缺口按1C仅提示.” It does not re-qualify
/// Increment 3.35 LicenseProvenanceAdmission, Increment 3.13
/// SharedLibraryAdmission, workspace_test.dart host-profile
/// isolation, or I-001 “两App同asset字节但session不可互读.”
/// An App Group runtime, a secret-store, a billing runtime, and
/// paid APIs are not invented. I-001 namespace and session-isolation
/// labels are not cleared.
final class CrossAppRecheckAdmission {
  bool i001Requalified = false;
  bool sharedLibraryRequalified = false;
  bool workspaceIsolationRequalified = false;
  bool licenseProvenanceRequalified = false;
  bool modelsReferencedRequalified = false;
  bool packModeRequalified = false;
  bool fontRedistributionRequalified = false;
  bool commercialRedistributionOfficialized = false;
  bool appGroupRuntimeInvented = false;
  bool secretStoreInvented = false;
  bool paidApiCalled = false;
  bool jobArchivalInvented = false;
  bool quoteApplyStarted = false;

  CrossAppRecheckReceipt admit(CrossAppRecheckRequest request) {
    if (!crossAppRecheckKinds.contains(request.kind) ||
        request.sourceAppId.isEmpty ||
        request.targetAppId.isEmpty ||
        request.sourceAppId == request.targetAppId) {
      throw const StudioException(
        'CROSS_APP_RECHECK_KIND_UNKNOWN',
        'publication',
      );
    }
    if (!request.subjectRechecked || request.targetSubject.isEmpty) {
      throw const StudioException(
        'CROSS_APP_SUBJECT_RECHECK_REQUIRED',
        'publication',
      );
    }
    if (!request.regionRechecked || request.targetRegion.isEmpty) {
      throw const StudioException(
        'CROSS_APP_REGION_RECHECK_REQUIRED',
        'publication',
      );
    }
    if (!request.operationRechecked || request.targetOperation.isEmpty) {
      throw const StudioException(
        'CROSS_APP_OPERATION_RECHECK_REQUIRED',
        'publication',
      );
    }
    return CrossAppRecheckReceipt(
      admitted: true,
      recheckedAgainstTarget: true,
      targetSubject: request.targetSubject,
      targetRegion: request.targetRegion,
      targetOperation: request.targetOperation,
    );
  }
}
