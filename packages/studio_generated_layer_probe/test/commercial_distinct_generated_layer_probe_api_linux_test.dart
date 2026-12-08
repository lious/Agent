import 'package:studio_generated_layer_probe/studio_generated_layer_probe.dart';
import 'package:test/test.dart';

/// ADR 0607 — engage studio_generated_layer_probe with a real admission fixture.
void main() {
  test('L0607 GeneratedOutputAdmission constructs', () {
    final a = GeneratedOutputAdmission();
    expect(a, isNotNull);
  });

  test('L0607 GeneratedOutputAdmission runtime type name', () {
    expect(GeneratedOutputAdmission().runtimeType.toString(), contains('Admission'));
  });
}
