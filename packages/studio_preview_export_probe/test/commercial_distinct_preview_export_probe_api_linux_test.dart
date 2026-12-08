import 'package:studio_preview_export_probe/studio_preview_export_probe.dart';
import 'package:test/test.dart';

/// ADR 0607 — engage studio_preview_export_probe with a real admission fixture.
void main() {
  test('L0607 PreviewExportConsistencyAdmission constructs', () {
    final a = PreviewExportConsistencyAdmission();
    expect(a, isNotNull);
  });

  test('L0607 PreviewExportConsistencyAdmission runtime type name', () {
    expect(PreviewExportConsistencyAdmission().runtimeType.toString(), contains('Admission'));
  });
}
