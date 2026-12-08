import 'package:studio_personal_revenue_obligation_probe/studio_personal_revenue_obligation_probe.dart';
import 'package:test/test.dart';

/// ADR 0607 — engage studio_personal_revenue_obligation_probe with a real admission fixture.
void main() {
  test('L0607 PersonalRevenueObligationAdmission constructs', () {
    final a = PersonalRevenueObligationAdmission();
    expect(a, isNotNull);
  });

  test('L0607 PersonalRevenueObligationAdmission runtime type name', () {
    expect(PersonalRevenueObligationAdmission().runtimeType.toString(), contains('Admission'));
  });
}
