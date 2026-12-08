import 'package:studio_original_placeholder_probe/studio_original_placeholder_probe.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:test/test.dart';

/// ADR 0604 — OriginalPlaceholderAdmission distinct refuse paths.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  final a = OriginalPlaceholderAdmission();

  test('L0604 EXC.ORIGINAL_RECOVERY_KIND_UNKNOWN', () {
    expect(
      () => a.admit(const OriginalPlaceholderRequest(
        kind: 'nope',
      )),
      code('ORIGINAL_RECOVERY_KIND_UNKNOWN'),
    );
  });

  test('L0604 EXC.PLACEHOLDER_ORIGINAL_FORBIDDEN', () {
    expect(
      () => a.admit(const OriginalPlaceholderRequest(
        kind: 'original', replaceWithPlaceholder: true,
      )),
      code('PLACEHOLDER_ORIGINAL_FORBIDDEN'),
    );
  });

  test('L0604 OriginalPlaceholderAdmission happy cache', () {
    final r = a.admit(const OriginalPlaceholderRequest(
      kind: 'cache',
    ));
    expect(r, isNotNull);
  });

}
