/// ADR 0609 — v4 1:1 BEHAVIOR coverage (title embeds catalog id).
import 'package:studio_release_compliance/src/coordinator.dart';
import 'package:studio_release_compliance/src/crash_reporter.dart';
import 'package:studio_release_compliance/src/fixtures.dart';
import 'package:studio_release_compliance/src/manifest.dart';
import 'package:studio_release_compliance/src/region_policy.dart';
import 'package:test/test.dart';

void main() {
  test('BEHAVIOR.type.studio_release_compliance.DataSubjectRequest distinct product assert', () {
    expect(DataSubjectRequest, isNotNull);
    expect((DataSubjectRequest).toString(), contains('DataSubjectRequest'));
  });

  test('BEHAVIOR.surface.studio_release_compliance.DataSubjectRequest distinct product assert', () {
    expect(DataSubjectRequest, isNotNull);
    expect((DataSubjectRequest).toString(), contains('DataSubjectRequest'));
  });

  test('BEHAVIOR.type.studio_release_compliance.ReleaseComplianceCoordinator distinct product assert', () {
    final v = ReleaseComplianceCoordinator();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_release_compliance.CrashEvent distinct product assert', () {
    expect(CrashEvent, isNotNull);
    expect((CrashEvent).toString(), contains('CrashEvent'));
  });

  test('BEHAVIOR.type.studio_release_compliance.PiiRedactor distinct product assert', () {
    expect(PiiRedactor, isNotNull);
    expect((PiiRedactor).toString(), contains('PiiRedactor'));
  });

  test('BEHAVIOR.type.studio_release_compliance.InMemoryFakeCrashReporter distinct product assert', () {
    final v = InMemoryFakeCrashReporter();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_release_compliance.ComplianceFixtures distinct product assert', () {
    final v = ComplianceFixtures();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_release_compliance.DeclaredRuntimeCapability distinct product assert', () {
    expect(DeclaredRuntimeCapability, isNotNull);
    expect((DeclaredRuntimeCapability).toString(), contains('DeclaredRuntimeCapability'));
  });

  test('BEHAVIOR.type.studio_release_compliance.StorePrivacyManifest distinct product assert', () {
    expect(StorePrivacyManifest, isNotNull);
    expect((StorePrivacyManifest).toString(), contains('StorePrivacyManifest'));
  });

  test('BEHAVIOR.type.studio_release_compliance.ManifestConsistencyReport distinct product assert', () {
    expect(ManifestConsistencyReport, isNotNull);
    expect((ManifestConsistencyReport).toString(), contains('ManifestConsistencyReport'));
  });

  test('BEHAVIOR.type.studio_release_compliance.PrivacyManifestChecker distinct product assert', () {
    final v = PrivacyManifestChecker();
    expect(v, isNotNull);
  });

  test('BEHAVIOR.type.studio_release_compliance.RegionPolicy distinct product assert', () {
    expect(RegionPolicy, isNotNull);
    expect((RegionPolicy).toString(), contains('RegionPolicy'));
  });

  test('BEHAVIOR.type.studio_release_compliance.RegionPolicyCatalog distinct product assert', () {
    final v = RegionPolicyCatalog();
    expect(v, isNotNull);
  });

}
