import 'package:studio_error_class_probe/studio_error_class_probe.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:test/test.dart';

/// ADR 0604 — ErrorClassAdmission distinct refuse paths.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  final a = ErrorClassAdmission();

  test('L0604 EXC.ERROR_CLASS_KIND_UNKNOWN', () {
    expect(
      () => a.admit(const ErrorClassRequest(
        kind: 'nope', actualClass: 'structural', reportedClass: 'structural',
      )),
      code('ERROR_CLASS_KIND_UNKNOWN'),
    );
  });

  test('L0604 EXC.ERROR_CLASS_UNKNOWN', () {
    expect(
      () => a.admit(const ErrorClassRequest(
        kind: 'errorReport', actualClass: 'weird', reportedClass: 'weird',
      )),
      code('ERROR_CLASS_UNKNOWN'),
    );
  });

  test('L0604 EXC.ERROR_CLASS_MISMATCH', () {
    expect(
      () => a.admit(const ErrorClassRequest(
        kind: 'errorReport', actualClass: 'structural', reportedClass: 'business',
      )),
      code('ERROR_CLASS_MISMATCH'),
    );
  });

  test('L0604 ErrorClassAdmission happy', () {
    final r = a.admit(const ErrorClassRequest(
      kind: 'errorReport', actualClass: 'structural', reportedClass: 'structural',
    ));
    expect(r, isNotNull);
  });

}
