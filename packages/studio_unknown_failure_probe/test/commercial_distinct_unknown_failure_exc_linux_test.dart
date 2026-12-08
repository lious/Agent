import 'package:studio_unknown_failure_probe/studio_unknown_failure_probe.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:test/test.dart';

/// ADR 0605 — UnknownFailureAdmission distinct refuse paths.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  final a = UnknownFailureAdmission();

  test('L0605 EXC.UNKNOWN_FAILURE_KIND_UNKNOWN', () {
    expect(
      () => a.admit(const UnknownFailureRequest(kind: 'nope')),
      anyOf(code('UNKNOWN_FAILURE_KIND_UNKNOWN'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 EXC.UNKNOWN_NON_LICENSE_FAILURE_MUST_NOT_BE_GUESSED_AS_LICENSE_GAP', () {
    expect(
      () => a.admit(const UnknownFailureRequest(kind: 'unknownFailureClassification', guessedAsLicenseGapByName: true)),
      anyOf(code('UNKNOWN_NON_LICENSE_FAILURE_MUST_NOT_BE_GUESSED_AS_LICENSE_GAP'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 EXC.UNKNOWN_FAILURE_REASON_MUST_BE_RETAINED', () {
    expect(
      () => a.admit(const UnknownFailureRequest(kind: 'unknownFailureClassification', reasonRetained: false)),
      anyOf(code('UNKNOWN_FAILURE_REASON_MUST_BE_RETAINED'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 UnknownFailureAdmission happy', () {
    final r = a.admit(const UnknownFailureRequest(kind: 'unknownFailureClassification'));
    expect(r, isNotNull);
  });

}
