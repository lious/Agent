import 'package:studio_evidence_inheritance_probe/studio_evidence_inheritance_probe.dart';
import 'package:test/test.dart';

/// ADR 0607 — engage studio_evidence_inheritance_probe with a real admission fixture.
void main() {
  test('L0607 EvidenceInheritanceAdmission constructs', () {
    final a = EvidenceInheritanceAdmission();
    expect(a, isNotNull);
  });

  test('L0607 EvidenceInheritanceAdmission runtime type name', () {
    expect(EvidenceInheritanceAdmission().runtimeType.toString(), contains('Admission'));
  });
}
