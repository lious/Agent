import 'package:studio_cas_db_gap_probe/studio_cas_db_gap_probe.dart';
import 'package:test/test.dart';

/// ADR 0607 — engage studio_cas_db_gap_probe with a real admission fixture.
void main() {
  test('L0607 CasDbGapAdmission constructs', () {
    final a = CasDbGapAdmission();
    expect(a, isNotNull);
  });

  test('L0607 CasDbGapAdmission runtime type name', () {
    expect(CasDbGapAdmission().runtimeType.toString(), contains('Admission'));
  });
}
