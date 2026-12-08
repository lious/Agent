import 'package:studio_archive_space_probe/studio_archive_space_probe.dart';
import 'package:test/test.dart';

/// ADR 0607 — engage studio_archive_space_probe with a real admission fixture.
void main() {
  test('L0607 ArchiveSpaceAdmission constructs', () {
    final a = ArchiveSpaceAdmission();
    expect(a, isNotNull);
  });

  test('L0607 ArchiveSpaceAdmission runtime type name', () {
    expect(ArchiveSpaceAdmission().runtimeType.toString(), contains('Admission'));
  });
}
