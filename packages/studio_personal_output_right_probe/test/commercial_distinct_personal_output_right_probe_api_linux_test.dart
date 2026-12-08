import 'package:studio_personal_output_right_probe/studio_personal_output_right_probe.dart';
import 'package:test/test.dart';

/// ADR 0607 — engage studio_personal_output_right_probe with a real admission fixture.
void main() {
  test('L0607 PersonalOutputRightAdmission constructs', () {
    final a = PersonalOutputRightAdmission();
    expect(a, isNotNull);
  });

  test('L0607 PersonalOutputRightAdmission runtime type name', () {
    expect(PersonalOutputRightAdmission().runtimeType.toString(), contains('Admission'));
  });
}
