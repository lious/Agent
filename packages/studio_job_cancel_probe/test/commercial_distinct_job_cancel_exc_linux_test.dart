import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_job_cancel_probe/studio_job_cancel_probe.dart';
import 'package:test/test.dart';

Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  final a = JobCancelAdmission();
  test('L0604 EXC.JOB_CANCEL_KIND_UNKNOWN', () {
    expect(
      () => a.admit(const JobCancelRequest(
        kind: 'nope',
        userEditsCommitted: true,
      )),
      code('JOB_CANCEL_KIND_UNKNOWN'),
    );
  });
  test('L0604 EXC.USER_EDITS_MUST_BE_RETAINED', () {
    expect(
      () => a.admit(const JobCancelRequest(
        kind: 'exportJob',
        userEditsCommitted: true,
        undoesCommittedUserEdits: true,
      )),
      code('USER_EDITS_MUST_BE_RETAINED'),
    );
  });
  test('L0604 JobCancelAdmission happy export', () {
    final r = a.admit(const JobCancelRequest(
      kind: 'exportJob',
      userEditsCommitted: true,
    ));
    expect(r.cancelled, isTrue);
    expect(r.userEditsRetained, isTrue);
  });
  test('L0604 JobCancelAdmission happy cloudGeneration', () {
    final r = a.admit(const JobCancelRequest(
      kind: 'cloudGeneration',
      userEditsCommitted: false,
    ));
    expect(r.cancelled, isTrue);
  });
}
