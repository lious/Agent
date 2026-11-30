import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_cross_app_recheck_probe/studio_cross_app_recheck_probe.dart';
import 'package:test/test.dart';

/// Increment 4.10 official s1a leftover: crossing apps must
/// recheck authorization against the target subject, region,
/// and operation.
///
/// This file does not officialize the missing-weight inventory
/// leftover (already complete under MODELS_REFERENCED_NOT_DOWNLOADED
/// and Increment 2.50), and does not officialize “商业再分发许可缺口
/// 按1C仅提示.” It does not re-qualify Increment 3.35
/// LicenseProvenanceAdmission, Increment 3.13
/// SharedLibraryAdmission, workspace_test.dart host-profile
/// isolation, or I-001 “两App同asset字节但session不可互读.”
/// InversePatch kind stays restoreSnapshot. Project user_version
/// stays 9.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

const _cross = CrossAppRecheckRequest(
  kind: 'crossAppRecheck',
  sourceAppId: 'app-a',
  targetAppId: 'app-b',
  sourceSubject: 'licensee-a',
  targetSubject: 'licensee-b',
  sourceRegion: 'CN',
  targetRegion: 'US',
  sourceOperation: 'C',
  targetOperation: 'O',
  subjectRechecked: true,
  regionRechecked: true,
  operationRechecked: true,
);

void main() {
  test('crossing apps must recheck target subject, region, and operation', () {
    final admission = CrossAppRecheckAdmission();
    final receipt = admission.admit(_cross);
    expect(receipt.admitted, isTrue);
    expect(receipt.recheckedAgainstTarget, isTrue);
    expect(receipt.targetSubject, 'licensee-b');
    expect(receipt.targetRegion, 'US');
    expect(receipt.targetOperation, 'O');

    expect(
      () => admission.admit(
        const CrossAppRecheckRequest(
          kind: 'unknown',
          sourceAppId: 'app-a',
          targetAppId: 'app-b',
          sourceSubject: 'licensee-a',
          targetSubject: 'licensee-b',
          sourceRegion: 'CN',
          targetRegion: 'US',
          sourceOperation: 'C',
          targetOperation: 'O',
          subjectRechecked: true,
          regionRechecked: true,
          operationRechecked: true,
        ),
      ),
      code('CROSS_APP_RECHECK_KIND_UNKNOWN'),
    );
    expect(
      () => admission.admit(
        const CrossAppRecheckRequest(
          kind: 'crossAppRecheck',
          sourceAppId: 'app-a',
          targetAppId: 'app-a',
          sourceSubject: 'licensee-a',
          targetSubject: 'licensee-a',
          sourceRegion: 'CN',
          targetRegion: 'CN',
          sourceOperation: 'C',
          targetOperation: 'C',
          subjectRechecked: true,
          regionRechecked: true,
          operationRechecked: true,
        ),
      ),
      code('CROSS_APP_RECHECK_KIND_UNKNOWN'),
    );
    expect(
      () => admission.admit(
        _cross.copyWith(subjectRechecked: false),
      ),
      code('CROSS_APP_SUBJECT_RECHECK_REQUIRED'),
    );
    expect(
      () => admission.admit(
        _cross.copyWith(targetSubject: ''),
      ),
      code('CROSS_APP_SUBJECT_RECHECK_REQUIRED'),
    );
    expect(
      () => admission.admit(
        _cross.copyWith(regionRechecked: false),
      ),
      code('CROSS_APP_REGION_RECHECK_REQUIRED'),
    );
    expect(
      () => admission.admit(
        _cross.copyWith(operationRechecked: false),
      ),
      code('CROSS_APP_OPERATION_RECHECK_REQUIRED'),
    );
  });

  test('I-001 isolation, SharedLibraryAdmission, LicenseProvenanceAdmission, MODELS_REFERENCED_NOT_DOWNLOADED, and paid APIs stay closed', () {
    final admission = CrossAppRecheckAdmission();
    expect(admission.i001Requalified, isFalse);
    expect(admission.sharedLibraryRequalified, isFalse);
    expect(admission.workspaceIsolationRequalified, isFalse);
    expect(admission.licenseProvenanceRequalified, isFalse);
    expect(admission.modelsReferencedRequalified, isFalse);
    expect(admission.packModeRequalified, isFalse);
    expect(admission.fontRedistributionRequalified, isFalse);
    expect(admission.commercialRedistributionOfficialized, isFalse);
    expect(admission.appGroupRuntimeInvented, isFalse);
    expect(admission.secretStoreInvented, isFalse);
    expect(admission.paidApiCalled, isFalse);
    expect(admission.jobArchivalInvented, isFalse);
    expect(admission.quoteApplyStarted, isFalse);
  });
}

extension on CrossAppRecheckRequest {
  CrossAppRecheckRequest copyWith({
    bool? subjectRechecked,
    bool? regionRechecked,
    bool? operationRechecked,
    String? targetSubject,
  }) {
    return CrossAppRecheckRequest(
      kind: kind,
      sourceAppId: sourceAppId,
      targetAppId: targetAppId,
      sourceSubject: sourceSubject,
      targetSubject: targetSubject ?? this.targetSubject,
      sourceRegion: sourceRegion,
      targetRegion: targetRegion,
      sourceOperation: sourceOperation,
      targetOperation: targetOperation,
      subjectRechecked: subjectRechecked ?? this.subjectRechecked,
      regionRechecked: regionRechecked ?? this.regionRechecked,
      operationRechecked: operationRechecked ?? this.operationRechecked,
    );
  }
}
