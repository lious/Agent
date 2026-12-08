import 'package:studio_license_execution_probe/studio_license_execution_probe.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:test/test.dart';

/// ADR 0604 — LicenseExecutionAdmission distinct refuse paths.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  final a = LicenseExecutionAdmission();

  test('L0604 EXC.LICENSE_EXECUTION_KIND_UNKNOWN', () {
    expect(
      () => a.admit(const LicenseExecutionRequest(
        kind: 'nope',
      )),
      code('LICENSE_EXECUTION_KIND_UNKNOWN'),
    );
  });

  test('L0604 EXC.LICENSE_GAP_NO_AUTO_SWITCH', () {
    expect(
      () => a.admit(const LicenseExecutionRequest(
        kind: 'licenseExecution', autoSwitchesModel: true,
      )),
      code('LICENSE_GAP_NO_AUTO_SWITCH'),
    );
  });

  test('L0604 EXC.HTTP_403_NOT_LICENSE_WARNING', () {
    expect(
      () => a.admit(const LicenseExecutionRequest(
        kind: 'licenseExecution', relabelsHttp403AsLicenseWarning: true,
      )),
      code('HTTP_403_NOT_LICENSE_WARNING'),
    );
  });

  test('L0604 EXC.LICENSE_FACT_NO_JOB_CANCEL', () {
    expect(
      () => a.admit(const LicenseExecutionRequest(
        kind: 'licenseExecution', licenseFactChangeCancelsRunningJob: true,
      )),
      code('LICENSE_FACT_NO_JOB_CANCEL'),
    );
  });

  test('L0604 EXC.LICENSE_FACT_NO_DROP_CANDIDATE', () {
    expect(
      () => a.admit(const LicenseExecutionRequest(
        kind: 'licenseExecution', licenseFactChangeDropsCandidates: true,
      )),
      code('LICENSE_FACT_NO_DROP_CANDIDATE'),
    );
  });

  test('L0604 EXC.LICENSE_FACT_NO_PAID_RETRY', () {
    expect(
      () => a.admit(const LicenseExecutionRequest(
        kind: 'licenseExecution', licenseFactChangeTriggersPaidRetry: true,
      )),
      code('LICENSE_FACT_NO_PAID_RETRY'),
    );
  });

  test('L0604 LicenseExecutionAdmission happy', () {
    final r = a.admit(const LicenseExecutionRequest(
      kind: 'licenseExecution',
    ));
    expect(r, isNotNull);
  });

}
