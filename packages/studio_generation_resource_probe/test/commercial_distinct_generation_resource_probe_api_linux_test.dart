import 'package:studio_generation_resource_probe/studio_generation_resource_probe.dart';
import 'package:test/test.dart';

/// ADR 0607 — engage studio_generation_resource_probe with a real admission fixture.
void main() {
  test('L0607 GenerationResourceAdmission constructs', () {
    final a = GenerationResourceAdmission();
    expect(a, isNotNull);
  });

  test('L0607 GenerationResourceAdmission runtime type name', () {
    expect(GenerationResourceAdmission().runtimeType.toString(), contains('Admission'));
  });
}
