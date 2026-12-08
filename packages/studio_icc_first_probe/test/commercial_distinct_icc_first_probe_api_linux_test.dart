import 'package:studio_icc_first_probe/studio_icc_first_probe.dart';
import 'package:test/test.dart';

/// ADR 0607 — engage studio_icc_first_probe with a real admission fixture.
void main() {
  test('L0607 IccFirstAdmission constructs', () {
    final a = IccFirstAdmission();
    expect(a, isNotNull);
  });

  test('L0607 IccFirstAdmission runtime type name', () {
    expect(IccFirstAdmission().runtimeType.toString(), contains('Admission'));
  });
}
