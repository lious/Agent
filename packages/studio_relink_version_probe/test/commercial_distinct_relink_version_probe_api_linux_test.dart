import 'package:studio_relink_version_probe/studio_relink_version_probe.dart';
import 'package:test/test.dart';

/// ADR 0607 — engage studio_relink_version_probe with a real admission fixture.
void main() {
  test('L0607 RelinkVersionAdmission constructs', () {
    final a = RelinkVersionAdmission();
    expect(a, isNotNull);
  });

  test('L0607 RelinkVersionAdmission runtime type name', () {
    expect(RelinkVersionAdmission().runtimeType.toString(), contains('Admission'));
  });
}
