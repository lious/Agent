import 'package:studio_legal_self_contained_probe/studio_legal_self_contained_probe.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:test/test.dart';

/// ADR 0604 — LegalSelfContainedAdmission distinct refuse paths.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  final a = LegalSelfContainedAdmission();

  test('L0604 EXC.LEGAL_SELF_CONTAINED_KIND_UNKNOWN', () {
    expect(
      () => a.admit(const LegalSelfContainedRequest(
        kind: 'nope', sourceCompleteness: 'complete',
      )),
      code('LEGAL_SELF_CONTAINED_KIND_UNKNOWN'),
    );
  });

  test('L0604 EXC.LEGAL_SELF_CONTAINED_FORBIDDEN', () {
    expect(
      () => a.admit(const LegalSelfContainedRequest(
        kind: 'legalSelfContainedLabel', sourceCompleteness: 'partial', claimsLegallySelfContained: true,
      )),
      code('LEGAL_SELF_CONTAINED_FORBIDDEN'),
    );
  });

  test('L0604 LegalSelfContainedAdmission happy', () {
    final r = a.admit(const LegalSelfContainedRequest(
      kind: 'legalSelfContainedLabel', sourceCompleteness: 'complete',
    ));
    expect(r, isNotNull);
  });

}
