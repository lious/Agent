import 'package:studio_downmix_probe/studio_downmix_probe.dart';
import 'package:test/test.dart';

/// ADR 0607 — engage studio_downmix_probe with a real admission fixture.
void main() {
  test('L0607 DownmixAdmission constructs', () {
    final a = DownmixAdmission();
    expect(a, isNotNull);
  });

  test('L0607 DownmixAdmission runtime type name', () {
    expect(DownmixAdmission().runtimeType.toString(), contains('Admission'));
  });
}
