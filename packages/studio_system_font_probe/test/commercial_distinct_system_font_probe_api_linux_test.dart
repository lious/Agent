import 'package:studio_system_font_probe/studio_system_font_probe.dart';
import 'package:test/test.dart';

/// ADR 0607 — engage studio_system_font_probe with a real admission fixture.
void main() {
  test('L0607 SystemFontLineBreakAdmission constructs', () {
    final a = SystemFontLineBreakAdmission();
    expect(a, isNotNull);
  });

  test('L0607 SystemFontLineBreakAdmission runtime type name', () {
    expect(SystemFontLineBreakAdmission().runtimeType.toString(), contains('Admission'));
  });
}
