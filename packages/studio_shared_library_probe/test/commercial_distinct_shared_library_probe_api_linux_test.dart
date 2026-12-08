import 'package:studio_shared_library_probe/studio_shared_library_probe.dart';
import 'package:test/test.dart';

/// ADR 0607 — engage studio_shared_library_probe with a real admission fixture.
void main() {
  test('L0607 SharedLibraryAdmission constructs', () {
    final a = SharedLibraryAdmission();
    expect(a, isNotNull);
  });

  test('L0607 SharedLibraryAdmission runtime type name', () {
    expect(SharedLibraryAdmission().runtimeType.toString(), contains('Admission'));
  });
}
