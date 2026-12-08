import 'package:studio_old_app_policy_probe/studio_old_app_policy_probe.dart';
import 'package:test/test.dart';

/// ADR 0607 — engage studio_old_app_policy_probe with a real admission fixture.
void main() {
  test('L0607 OldAppPolicyAdmission constructs', () {
    final a = OldAppPolicyAdmission();
    expect(a, isNotNull);
  });

  test('L0607 OldAppPolicyAdmission runtime type name', () {
    expect(OldAppPolicyAdmission().runtimeType.toString(), contains('Admission'));
  });
}
