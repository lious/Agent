import 'package:studio_varispeed_probe/studio_varispeed_probe.dart';
import 'package:test/test.dart';

/// ADR 0607 — engage studio_varispeed_probe with a real admission fixture.
void main() {
  test('L0607 VarispeedAdmission constructs', () {
    final a = VarispeedAdmission();
    expect(a, isNotNull);
  });

  test('L0607 VarispeedAdmission runtime type name', () {
    expect(VarispeedAdmission().runtimeType.toString(), contains('Admission'));
  });
}
