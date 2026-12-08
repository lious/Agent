import 'package:studio_weight_license_scope_probe/studio_weight_license_scope_probe.dart';
import 'package:test/test.dart';

/// ADR 0607 — engage studio_weight_license_scope_probe with a real admission fixture.
void main() {
  test('L0607 WeightLicenseScopeAdmission constructs', () {
    final a = WeightLicenseScopeAdmission();
    expect(a, isNotNull);
  });

  test('L0607 WeightLicenseScopeAdmission runtime type name', () {
    expect(WeightLicenseScopeAdmission().runtimeType.toString(), contains('Admission'));
  });
}
