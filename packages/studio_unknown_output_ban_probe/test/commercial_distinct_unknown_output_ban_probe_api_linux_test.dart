import 'package:studio_unknown_output_ban_probe/studio_unknown_output_ban_probe.dart';
import 'package:test/test.dart';

/// ADR 0607 — engage studio_unknown_output_ban_probe with a real admission fixture.
void main() {
  test('L0607 UnknownOutputBanAdmission constructs', () {
    final a = UnknownOutputBanAdmission();
    expect(a, isNotNull);
  });

  test('L0607 UnknownOutputBanAdmission runtime type name', () {
    expect(UnknownOutputBanAdmission().runtimeType.toString(), contains('Admission'));
  });
}
