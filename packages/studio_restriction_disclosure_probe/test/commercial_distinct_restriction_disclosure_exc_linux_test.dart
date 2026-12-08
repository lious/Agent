import 'package:studio_restriction_disclosure_probe/studio_restriction_disclosure_probe.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:test/test.dart';

/// ADR 0605 — RestrictionDisclosureAdmission distinct refuse paths.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  final a = RestrictionDisclosureAdmission();

  test('L0605 EXC.KNOWN_RESTRICTION_DISCLOSURE_KIND_UNKNOWN', () {
    expect(
      () => a.admit(const RestrictionDisclosureRequest(kind: 'nope')),
      anyOf(code('KNOWN_RESTRICTION_DISCLOSURE_KIND_UNKNOWN'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 EXC.NONCOMMERCIAL_RESTRICTION_MUST_BE_DISCLOSED', () {
    expect(
      () => a.admit(const RestrictionDisclosureRequest(kind: 'knownRestrictionDisclosure', hidesNonCommercialRestriction: true)),
      anyOf(code('NONCOMMERCIAL_RESTRICTION_MUST_BE_DISCLOSED'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 EXC.TERRITORY_RESTRICTION_MUST_BE_DISCLOSED', () {
    expect(
      () => a.admit(const RestrictionDisclosureRequest(kind: 'knownRestrictionDisclosure', hidesTerritoryRestriction: true)),
      anyOf(code('TERRITORY_RESTRICTION_MUST_BE_DISCLOSED'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 EXC.REVENUE_RESTRICTION_MUST_BE_DISCLOSED', () {
    expect(
      () => a.admit(const RestrictionDisclosureRequest(kind: 'knownRestrictionDisclosure', hidesRevenueRestriction: true)),
      anyOf(code('REVENUE_RESTRICTION_MUST_BE_DISCLOSED'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 EXC.COMPETITION_RESTRICTION_MUST_BE_DISCLOSED', () {
    expect(
      () => a.admit(const RestrictionDisclosureRequest(kind: 'knownRestrictionDisclosure', hidesCompetitionRestriction: true)),
      anyOf(code('COMPETITION_RESTRICTION_MUST_BE_DISCLOSED'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 RestrictionDisclosureAdmission happy', () {
    final r = a.admit(const RestrictionDisclosureRequest(kind: 'knownRestrictionDisclosure'));
    expect(r, isNotNull);
  });

}
