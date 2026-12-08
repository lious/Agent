import 'package:studio_unknown_extension_pin_probe/studio_unknown_extension_pin_probe.dart';
import 'package:test/test.dart';

/// ADR 0607 — engage studio_unknown_extension_pin_probe with a real admission fixture.
void main() {
  test('L0607 UnknownExtensionPinAdmission constructs', () {
    final a = UnknownExtensionPinAdmission();
    expect(a, isNotNull);
  });

  test('L0607 UnknownExtensionPinAdmission runtime type name', () {
    expect(UnknownExtensionPinAdmission().runtimeType.toString(), contains('Admission'));
  });
}
