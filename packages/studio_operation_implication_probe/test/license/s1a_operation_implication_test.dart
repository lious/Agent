import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_operation_implication_probe/studio_operation_implication_probe.dart';
import 'package:test/test.dart';

/// Increment 4.11 official s1a leftover: admitting C does not
/// imply H or D; admitting A does not imply self-hosting;
/// admitting O does not reverse-authorize a disallowed
/// weight run.
///
/// This file does not officialize “商业再分发许可缺口按1C仅提示，
/// 不剔除用户选定收集的字节” (already complete under
/// FONT_REDISTRIBUTION_FACT, Increment 3.32, and s5d
/// “再分发/执行许可分开”). It does not officialize
/// “禁止标合法自包含.” It does not re-qualify Increment 3.35,
/// Increment 4.10, I-001, or Increment 2.50. InversePatch
/// kind stays restoreSnapshot. Project user_version stays 9.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  test('admitting C, A, or O does not imply H, D, self-hosting, or a reverse weight-run grant', () {
    final admission = OperationImplicationAdmission();
    for (final operation in ['C', 'H', 'D', 'T', 'Q', 'R', 'A', 'O']) {
      final receipt = admission.admit(
        OperationImplicationRequest(
          kind: 'operationImplication',
          operation: operation,
        ),
      );
      expect(receipt.admitted, isTrue);
      expect(receipt.operation, operation);
      expect(receipt.hostingImplied, isFalse);
      expect(receipt.distributionImplied, isFalse);
      expect(receipt.selfHostingImplied, isFalse);
      expect(receipt.weightRunReverseAuthorized, isFalse);
    }

    expect(
      () => admission.admit(
        const OperationImplicationRequest(
          kind: 'unknown',
          operation: 'C',
        ),
      ),
      code('OPERATION_IMPLICATION_KIND_UNKNOWN'),
    );
    expect(
      () => admission.admit(
        const OperationImplicationRequest(
          kind: 'operationImplication',
          operation: 'X',
        ),
      ),
      code('OPERATION_IMPLICATION_KIND_UNKNOWN'),
    );
    expect(
      () => admission.admit(
        const OperationImplicationRequest(
          kind: 'operationImplication',
          operation: 'C',
          impliesHosting: true,
        ),
      ),
      code('C_DOES_NOT_IMPLY_H'),
    );
    expect(
      () => admission.admit(
        const OperationImplicationRequest(
          kind: 'operationImplication',
          operation: 'C',
          impliesDistribution: true,
        ),
      ),
      code('C_DOES_NOT_IMPLY_D'),
    );
    expect(
      () => admission.admit(
        const OperationImplicationRequest(
          kind: 'operationImplication',
          operation: 'A',
          impliesSelfHosting: true,
        ),
      ),
      code('A_DOES_NOT_IMPLY_SELF_HOSTING'),
    );
    expect(
      () => admission.admit(
        const OperationImplicationRequest(
          kind: 'operationImplication',
          operation: 'O',
          reverseAuthorizesWeightRun: true,
        ),
      ),
      code('O_DOES_NOT_REVERSE_AUTHORIZE_WEIGHT_RUN'),
    );
  });

  test('FONT_REDISTRIBUTION_FACT, LicenseExecutionAdmission, CrossAppRecheckAdmission, and paid APIs stay closed', () {
    final admission = OperationImplicationAdmission();
    expect(admission.fontRedistributionRequalified, isFalse);
    expect(admission.licenseExecutionRequalified, isFalse);
    expect(admission.licenseProvenanceRequalified, isFalse);
    expect(admission.crossAppRecheckRequalified, isFalse);
    expect(admission.modelsReferencedRequalified, isFalse);
    expect(admission.packModeRequalified, isFalse);
    expect(admission.commercialRedistributionOfficialized, isFalse);
    expect(admission.legallySelfContainedOfficialized, isFalse);
    expect(admission.paidApiCalled, isFalse);
    expect(admission.jobArchivalInvented, isFalse);
    expect(admission.quoteApplyStarted, isFalse);
    expect(admission.secretStoreInvented, isFalse);
    expect(admission.appGroupRuntimeInvented, isFalse);
  });
}
