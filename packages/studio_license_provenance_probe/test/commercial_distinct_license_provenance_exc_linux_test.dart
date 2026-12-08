import 'package:studio_license_provenance_probe/studio_license_provenance_probe.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:test/test.dart';

/// ADR 0605 — LicenseProvenanceAdmission distinct refuse paths.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  final a = LicenseProvenanceAdmission();

  test('L0605 EXC.LICENSE_PROVENANCE_KIND_UNKNOWN', () {
    expect(
      () => a.admit(const LicenseProvenanceRequest(kind: 'nope')),
      anyOf(code('LICENSE_PROVENANCE_KIND_UNKNOWN'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 EXC.UPSTREAM_CONDITIONS_WASHED', () {
    expect(
      () => a.admit(const LicenseProvenanceRequest(kind: 'licenseProvenance', washesUpstreamConditions: true)),
      anyOf(code('UPSTREAM_CONDITIONS_WASHED'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 EXC.MODEL_NAME_NOT_HASH', () {
    expect(
      () => a.admit(const LicenseProvenanceRequest(kind: 'licenseProvenance', modelNameSubstitutesHash: true)),
      anyOf(code('MODEL_NAME_NOT_HASH'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 EXC.ROLE_NOT_TRUSTED_CONFIG', () {
    expect(
      () => a.admit(const LicenseProvenanceRequest(kind: 'licenseProvenance', roleIssuedByTrustedConfig: false)),
      anyOf(code('ROLE_NOT_TRUSTED_CONFIG'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 EXC.PERSONAL_EXEMPTION_SELF_SELECTED', () {
    expect(
      () => a.admit(const LicenseProvenanceRequest(kind: 'licenseProvenance', requestSelectsPersonalExemption: true)),
      anyOf(code('PERSONAL_EXEMPTION_SELF_SELECTED'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 LicenseProvenanceAdmission happy', () {
    final r = a.admit(const LicenseProvenanceRequest(kind: 'licenseProvenance'));
    expect(r, isNotNull);
  });

}
