import 'package:studio_web_publication_probe/studio_web_publication_probe.dart';
import 'package:test/test.dart';

/// ADR 0607 — engage studio_web_publication_probe with a real admission fixture.
void main() {
  test('L0607 WebPublicationAdmission constructs', () {
    final a = WebPublicationAdmission();
    expect(a, isNotNull);
  });

  test('L0607 WebPublicationAdmission runtime type name', () {
    expect(WebPublicationAdmission().runtimeType.toString(), contains('Admission'));
  });
}
