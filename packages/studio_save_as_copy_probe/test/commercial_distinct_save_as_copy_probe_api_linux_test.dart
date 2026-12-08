import 'package:studio_save_as_copy_probe/studio_save_as_copy_probe.dart';
import 'package:test/test.dart';

/// ADR 0607 — engage studio_save_as_copy_probe with a real admission fixture.
void main() {
  test('L0607 SaveAsCopyAdmission constructs', () {
    final a = SaveAsCopyAdmission();
    expect(a, isNotNull);
  });

  test('L0607 SaveAsCopyAdmission runtime type name', () {
    expect(SaveAsCopyAdmission().runtimeType.toString(), contains('Admission'));
  });
}
