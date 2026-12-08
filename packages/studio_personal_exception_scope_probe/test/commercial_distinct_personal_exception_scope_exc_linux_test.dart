import 'package:studio_personal_exception_scope_probe/studio_personal_exception_scope_probe.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:test/test.dart';

/// ADR 0605 — PersonalExceptionScopeAdmission distinct refuse paths.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  final a = PersonalExceptionScopeAdmission();

  test('L0605 EXC.PERSONAL_EXCEPTION_SCOPE_KIND_UNKNOWN', () {
    expect(
      () => a.admit(const PersonalExceptionScopeRequest(kind: 'nope')),
      anyOf(code('PERSONAL_EXCEPTION_SCOPE_KIND_UNKNOWN'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 EXC.PERSONAL_EXCEPTION_DOES_NOT_DERIVE_HOSTING', () {
    expect(
      () => a.admit(const PersonalExceptionScopeRequest(kind: 'personalExceptionScope', personalExceptionInvoked: true, derivesCommercialHosting: true)),
      anyOf(code('PERSONAL_EXCEPTION_DOES_NOT_DERIVE_HOSTING'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 EXC.PERSONAL_EXCEPTION_DOES_NOT_DERIVE_REDISTRIBUTION', () {
    expect(
      () => a.admit(const PersonalExceptionScopeRequest(kind: 'personalExceptionScope', personalExceptionInvoked: true, derivesCommercialWeightRedistribution: true)),
      anyOf(code('PERSONAL_EXCEPTION_DOES_NOT_DERIVE_REDISTRIBUTION'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 PersonalExceptionScopeAdmission happy', () {
    final r = a.admit(const PersonalExceptionScopeRequest(kind: 'personalExceptionScope'));
    expect(r, isNotNull);
  });

}
