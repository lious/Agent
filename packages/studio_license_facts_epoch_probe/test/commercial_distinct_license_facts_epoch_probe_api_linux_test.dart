import 'package:studio_license_facts_epoch_probe/studio_license_facts_epoch_probe.dart';
import 'package:test/test.dart';

/// ADR 0607 — engage studio_license_facts_epoch_probe with a real admission fixture.
void main() {
  test('L0607 LicenseFactsEpochAdmission constructs', () {
    final a = LicenseFactsEpochAdmission();
    expect(a, isNotNull);
  });

  test('L0607 LicenseFactsEpochAdmission runtime type name', () {
    expect(LicenseFactsEpochAdmission().runtimeType.toString(), contains('Admission'));
  });
}
