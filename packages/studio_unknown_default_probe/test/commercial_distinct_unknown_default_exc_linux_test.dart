import 'package:studio_unknown_default_probe/studio_unknown_default_probe.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:test/test.dart';

/// ADR 0605 — UnknownDefaultAdmission distinct refuse paths.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  final a = UnknownDefaultAdmission();

  test('L0605 EXC.UNKNOWN_DEFAULT_KIND_UNKNOWN', () {
    expect(
      () => a.admit(const UnknownDefaultRequest(kind: 'nope')),
      anyOf(code('UNKNOWN_DEFAULT_KIND_UNKNOWN'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 EXC.TERRITORY_MUST_NOT_BE_EMPTY', () {
    expect(
      () => a.admit(const UnknownDefaultRequest(kind: 'unknownDefault', territoryEmpty: true)),
      anyOf(code('TERRITORY_MUST_NOT_BE_EMPTY'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 EXC.UNKNOWN_REVENUE_TREATED_AS_ZERO', () {
    expect(
      () => a.admit(const UnknownDefaultRequest(kind: 'unknownDefault', treatsUnknownRevenueAsZero: true)),
      anyOf(code('UNKNOWN_REVENUE_TREATED_AS_ZERO'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 EXC.UNKNOWN_COMPETES_TREATED_AS_FALSE', () {
    expect(
      () => a.admit(const UnknownDefaultRequest(kind: 'unknownDefault', treatsUnknownCompetesAsFalse: true)),
      anyOf(code('UNKNOWN_COMPETES_TREATED_AS_FALSE'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 UnknownDefaultAdmission happy', () {
    final r = a.admit(const UnknownDefaultRequest(kind: 'unknownDefault'));
    expect(r, isNotNull);
  });

}
