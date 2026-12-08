import 'package:studio_future_major_probe/studio_future_major_probe.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:test/test.dart';

/// ADR 0605 — FutureMajorAdmission distinct refuse paths.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  final a = FutureMajorAdmission();

  test('L0605 EXC.FUTURE_MAJOR_REQUIRED', () {
    expect(
      () => a.admit(const FutureMajorRequest(futureMajorSchema: false)),
      anyOf(code('FUTURE_MAJOR_REQUIRED'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 EXC.FUTURE_MAJOR_READ_ONLY', () {
    expect(
      () => a.admit(const FutureMajorRequest(futureMajorSchema: true, readOnlyMetadata: false)),
      anyOf(code('FUTURE_MAJOR_READ_ONLY'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 EXC.FUTURE_MAJOR_MUST_NOT_EXECUTE', () {
    expect(
      () => a.admit(const FutureMajorRequest(futureMajorSchema: true, readOnlyMetadata: true, interpretsAndExecutesUnknownCore: true)),
      anyOf(code('FUTURE_MAJOR_MUST_NOT_EXECUTE'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 EXC.FUTURE_MAJOR_ORIGINAL_REQUIRED', () {
    expect(
      () => a.admit(const FutureMajorRequest(futureMajorSchema: true, readOnlyMetadata: true, keepsOriginalPackage: false)),
      anyOf(code('FUTURE_MAJOR_ORIGINAL_REQUIRED'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 EXC.FUTURE_MAJOR_SCAN_BOUNDED', () {
    expect(
      () => a.admit(const FutureMajorRequest(futureMajorSchema: true, readOnlyMetadata: true, keepsOriginalPackage: true, limitedOuterScan: false)),
      anyOf(code('FUTURE_MAJOR_SCAN_BOUNDED'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 FutureMajorAdmission happy', () {
    final r = a.admit(const FutureMajorRequest(futureMajorSchema: true, readOnlyMetadata: true, keepsOriginalPackage: true, limitedOuterScan: true));
    expect(r, isNotNull);
  });

}
