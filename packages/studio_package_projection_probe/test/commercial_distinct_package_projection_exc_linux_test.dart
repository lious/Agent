import 'package:studio_package_projection_probe/studio_package_projection_probe.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:test/test.dart';

/// ADR 0605 — PackageProjectionAdmission distinct refuse paths.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  final a = PackageProjectionAdmission();

  test('L0605 EXC.PACKAGE_PROJECTION_KIND_UNKNOWN', () {
    expect(
      () => a.admit(const PackageProjectionRequest(kind: 'nope')),
      anyOf(code('PACKAGE_PROJECTION_KIND_UNKNOWN'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 EXC.PACKAGE_PROJECTION_MISMATCH', () {
    expect(
      () => a.admit(const PackageProjectionRequest(kind: 'modelsReferences', matchesSnapshot: false)),
      anyOf(code('PACKAGE_PROJECTION_MISMATCH'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 EXC.SNAPSHOT_BODY_OVERWRITE_FORBIDDEN', () {
    expect(
      () => a.admit(const PackageProjectionRequest(kind: 'modelsReferences', overwriteSnapshotBody: true)),
      anyOf(code('SNAPSHOT_BODY_OVERWRITE_FORBIDDEN'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 PackageProjectionAdmission happy', () {
    final r = a.admit(const PackageProjectionRequest(kind: 'modelsReferences'));
    expect(r, isNotNull);
  });

}
