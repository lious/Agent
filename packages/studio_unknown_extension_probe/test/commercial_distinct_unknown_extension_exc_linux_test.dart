import 'package:studio_unknown_extension_probe/studio_unknown_extension_probe.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:test/test.dart';

/// ADR 0604 — UnknownExtensionAdmission distinct refuse paths.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  final a = UnknownExtensionAdmission();

  test('L0604 EXC.UNKNOWN_EXTENSION_KIND_UNKNOWN', () {
    expect(
      () => a.admit(const UnknownExtensionRequest(
        kind: 'nope',
      )),
      code('UNKNOWN_EXTENSION_KIND_UNKNOWN'),
    );
  });

  test('L0604 EXC.UNKNOWN_EXTENSION_MUST_BE_READ_ONLY', () {
    expect(
      () => a.admit(const UnknownExtensionRequest(
        kind: 'unknownExtensionReadOnly', extensionRecognized: false, treatsUnknownAsWritable: true,
      )),
      code('UNKNOWN_EXTENSION_MUST_BE_READ_ONLY'),
    );
  });

  test('L0604 UnknownExtensionAdmission happy', () {
    final r = a.admit(const UnknownExtensionRequest(
      kind: 'unknownExtensionReadOnly', extensionRecognized: true,
    ));
    expect(r, isNotNull);
  });

}
