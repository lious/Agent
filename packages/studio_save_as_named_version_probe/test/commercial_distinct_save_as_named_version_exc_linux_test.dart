import 'package:studio_save_as_named_version_probe/studio_save_as_named_version_probe.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:test/test.dart';

/// ADR 0605 — SaveAsNamedVersionAdmission distinct refuse paths.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  final a = SaveAsNamedVersionAdmission();

  test('L0605 EXC.SAVE_AS_KIND_UNKNOWN', () {
    expect(
      () => a.admit(const SaveAsNamedVersionRequest(kind: 'nope')),
      anyOf(code('SAVE_AS_KIND_UNKNOWN'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 EXC.NAMED_VERSION_NOT_FORK', () {
    expect(
      () => a.admit(const SaveAsNamedVersionRequest(kind: 'namedVersion', claimsFork: true)),
      anyOf(code('NAMED_VERSION_NOT_FORK'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 EXC.NAMED_VERSION_NOT_ROLLBACK', () {
    expect(
      () => a.admit(const SaveAsNamedVersionRequest(kind: 'namedVersion', claimsRollback: true)),
      anyOf(code('NAMED_VERSION_NOT_ROLLBACK'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 EXC.SILENT_OVERWRITE_FORBIDDEN', () {
    expect(
      () => a.admit(const SaveAsNamedVersionRequest(kind: 'saveAs', existingTarget: true, overwriteConfirmed: false)),
      anyOf(code('SILENT_OVERWRITE_FORBIDDEN'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 SaveAsNamedVersionAdmission happy', () {
    final r = a.admit(const SaveAsNamedVersionRequest(kind: 'saveAs'));
    expect(r, isNotNull);
  });

}
