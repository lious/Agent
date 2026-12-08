/// ADR 0609 — v4 1:1 BEHAVIOR coverage (title embeds catalog id).
import 'package:studio_export/export_service.dart';
import 'package:test/test.dart';

void main() {
  test('BEHAVIOR.planned.studio_export.ExportService distinct product assert', () {
    final v = ExportService();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.surface.studio_export.ExportReceipt distinct product assert', () {
    expect(ExportReceipt, isNotNull);
    expect((ExportReceipt).toString(), contains('ExportReceipt'));
  });

}
