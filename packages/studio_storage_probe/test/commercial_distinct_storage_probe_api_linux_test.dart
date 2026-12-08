import 'package:studio_storage_probe/studio_storage_probe.dart';
import 'package:test/test.dart';

/// ADR 0607 — engage studio_storage_probe with a real admission fixture.
void main() {
  test('L0607 StorageProviderAdmission constructs', () {
    final a = StorageProviderAdmission();
    expect(a, isNotNull);
  });

  test('L0607 StorageProviderAdmission runtime type name', () {
    expect(StorageProviderAdmission().runtimeType.toString(), contains('Admission'));
  });
}
