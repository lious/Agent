import 'package:studio_image_document_graph_probe/studio_image_document_graph_probe.dart';
import 'package:test/test.dart';

/// ADR 0607 — engage studio_image_document_graph_probe with a real admission fixture.
void main() {
  test('L0607 ImageDocumentGraphAdmission constructs', () {
    final a = ImageDocumentGraphAdmission();
    expect(a, isNotNull);
  });

  test('L0607 ImageDocumentGraphAdmission runtime type name', () {
    expect(ImageDocumentGraphAdmission().runtimeType.toString(), contains('Admission'));
  });
}
