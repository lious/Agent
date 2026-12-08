import 'package:studio_sibling_job_cancel_probe/studio_sibling_job_cancel_probe.dart';
import 'package:test/test.dart';

/// ADR 0607 — engage studio_sibling_job_cancel_probe with a real admission fixture.
void main() {
  test('L0607 SiblingJobCancelAdmission constructs', () {
    final a = SiblingJobCancelAdmission();
    expect(a, isNotNull);
  });

  test('L0607 SiblingJobCancelAdmission runtime type name', () {
    expect(SiblingJobCancelAdmission().runtimeType.toString(), contains('Admission'));
  });
}
