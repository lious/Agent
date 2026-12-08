import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_end_user_exception_probe/studio_end_user_exception_probe.dart';
import 'package:test/test.dart';

Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  final a = EndUserExceptionAdmission();
  test('L0604 EXC.END_USER_EXCEPTION_KIND_UNKNOWN', () {
    expect(
      () => a.admit(const EndUserExceptionRequest(kind: 'nope')),
      code('END_USER_EXCEPTION_KIND_UNKNOWN'),
    );
  });
  test('L0604 EXC.END_USER_EXCEPTION_DOES_NOT_EXEMPT_PUBLISHER', () {
    expect(
      () => a.admit(const EndUserExceptionRequest(
        kind: 'endUserException',
        endUserExceptionInvoked: true,
        endUserExceptionExemptsPublisher: true,
      )),
      code('END_USER_EXCEPTION_DOES_NOT_EXEMPT_PUBLISHER'),
    );
  });
  test('L0604 EndUserExceptionAdmission happy', () {
    final r = a.admit(const EndUserExceptionRequest(kind: 'endUserException'));
    expect(r.admitted, isTrue);
    expect(r.publisherExemptedByEndUserException, isFalse);
  });
}
