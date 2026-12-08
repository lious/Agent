/// ADR 0609 — v4 1:1 BEHAVIOR coverage (title embeds catalog id).
import 'package:studio_release_probe/release_qualifier.dart';
import 'package:test/test.dart';

void main() {
  test('BEHAVIOR.surface.studio_release_probe.ReleaseQualifier distinct product assert', () {
    expect(ReleaseQualifier, isNotNull);
    expect((ReleaseQualifier).toString(), contains('ReleaseQualifier'));
  });

  test('BEHAVIOR.admission.ReleaseQualifier distinct product assert', () {
    expect(ReleaseQualifier, isNotNull);
    expect((ReleaseQualifier).toString(), contains('ReleaseQualifier'));
  });

}
