import 'package:studio_pressure_probe/studio_pressure_probe.dart';
import 'package:test/test.dart';

/// ADR 0607 — engage studio_pressure_probe with a real admission fixture.
void main() {
  test('L0607 PressureAdmission constructs', () {
    final a = PressureAdmission();
    expect(a, isNotNull);
  });

  test('L0607 PressureAdmission runtime type name', () {
    expect(PressureAdmission().runtimeType.toString(), contains('Admission'));
  });
}
