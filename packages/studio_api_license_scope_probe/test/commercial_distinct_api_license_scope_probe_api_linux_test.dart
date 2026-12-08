import 'package:studio_api_license_scope_probe/studio_api_license_scope_probe.dart';
import 'package:test/test.dart';

/// ADR 0607 — engage studio_api_license_scope_probe with a real admission fixture.
void main() {
  test('L0607 ApiLicenseScopeAdmission constructs', () {
    final a = ApiLicenseScopeAdmission();
    expect(a, isNotNull);
  });

  test('L0607 ApiLicenseScopeAdmission runtime type name', () {
    expect(ApiLicenseScopeAdmission().runtimeType.toString(), contains('Admission'));
  });
}
