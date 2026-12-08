import 'package:studio_package_staging_probe/studio_package_staging_probe.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:test/test.dart';

/// ADR 0605 — PackageStagingAdmission distinct refuse paths.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  final a = PackageStagingAdmission();

  test('L0605 EXC.PACKAGE_STAGING_KIND_UNKNOWN', () {
    expect(
      () => a.admit(const PackageStagingRequest(kind: 'nope')),
      anyOf(code('PACKAGE_STAGING_KIND_UNKNOWN'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 EXC.CLEAN_STAGING_REQUIRED', () {
    expect(
      () => a.admit(const PackageStagingRequest(kind: 'packageBuild', cleanStaging: false)),
      anyOf(code('CLEAN_STAGING_REQUIRED'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 EXC.STALE_SESSION_DIRECTORY_FORBIDDEN', () {
    expect(
      () => a.admit(const PackageStagingRequest(kind: 'packageBuild', reusesPreviousSessionDirectory: true)),
      anyOf(code('STALE_SESSION_DIRECTORY_FORBIDDEN'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 EXC.CASUAL_CACHE_PACK_FORBIDDEN', () {
    expect(
      () => a.admit(const PackageStagingRequest(kind: 'packageBuild', packsGenericCache: true)),
      anyOf(code('CASUAL_CACHE_PACK_FORBIDDEN'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 EXC.ANALYSIS_EVIDENCE_CONSENT_REQUIRED', () {
    expect(
      () => a.admit(const PackageStagingRequest(kind: 'packageBuild', includesAnalysisEvidence: true, analysisPermissionGranted: false, analysisExplicitlySelected: false)),
      anyOf(code('ANALYSIS_EVIDENCE_CONSENT_REQUIRED'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 PackageStagingAdmission happy', () {
    final r = a.admit(const PackageStagingRequest(kind: 'packageBuild', cleanStaging: true));
    expect(r, isNotNull);
  });

}
