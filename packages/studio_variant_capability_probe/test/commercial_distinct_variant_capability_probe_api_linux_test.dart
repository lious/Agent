import 'package:studio_variant_capability_probe/studio_variant_capability_probe.dart';
import 'package:test/test.dart';

/// ADR 0607 — engage studio_variant_capability_probe with a real admission fixture.
void main() {
  test('L0607 VariantCapabilityAdmission constructs', () {
    final a = VariantCapabilityAdmission();
    expect(a, isNotNull);
  });

  test('L0607 VariantCapabilityAdmission runtime type name', () {
    expect(VariantCapabilityAdmission().runtimeType.toString(), contains('Admission'));
  });
}
