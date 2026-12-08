import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_release_probe/studio_release_probe.dart';
import 'package:test/test.dart';

/// ADR 0603 — ReleaseQualifier distinct refuse paths.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  test('L0603 EXC.FEATURE_UNVERIFIED preview displayedAsSupported', () {
    final q = ReleaseQualifier(
      features: const [
        ReleaseFeature(
          id: 'web-encode',
          status: FeatureStatus.unverified,
          displayedAsSupported: true,
        ),
      ],
    );
    expect(() => q.preview(), code('FEATURE_UNVERIFIED'));
  });

  test('L0603 EXC.FEATURE_UNVERIFIED markUnverifiedAsSupported', () {
    final q = ReleaseQualifier(
      features: const [
        ReleaseFeature(id: 'f1', status: FeatureStatus.unverified),
      ],
    );
    expect(() => q.markUnverifiedAsSupported('f1'), code('FEATURE_UNVERIFIED'));
  });

  test('L0603 EXC.OPTIONAL_NOT_FORCED', () {
    final q = ReleaseQualifier(
      features: const [
        ReleaseFeature(id: 'opt', status: FeatureStatus.deferredOptional),
      ],
    );
    expect(() => q.forceOptionalOnline('opt'), code('OPTIONAL_NOT_FORCED'));
  });

  test('L0603 EXC.V022_GATE_UNMET store release', () {
    final q = ReleaseQualifier(
      features: const [],
      v022Met: false,
      i053Complete: true,
    );
    expect(() => q.submitPaidStoreRelease(), code('V022_GATE_UNMET'));
  });

  test('L0603 EXC.I053_REQUIRED store release', () {
    final q = ReleaseQualifier(
      features: const [],
      v022Met: true,
      i053Complete: false,
    );
    expect(() => q.submitPaidStoreRelease(), code('I053_REQUIRED'));
  });

  test('L0603 EXC.FIXTURES_UNQUALIFIED', () {
    final q = ReleaseQualifier(
      features: const [],
      realFixturesAllPassed: false,
    );
    expect(() => q.claimRealFixturesAllPassed(), code('FIXTURES_UNQUALIFIED'));
  });

  test('L0603 EXC.WARNING_IS_NOT_HARD_BLOCK', () {
    final q = ReleaseQualifier(features: const []);
    expect(() => q.treatLicenseWarningAsHardBlock(), code('WARNING_IS_NOT_HARD_BLOCK'));
  });

  test('L0603 EXC.WARNING_DOES_NOT_EXEMPT', () {
    final q = ReleaseQualifier(features: const []);
    expect(() => q.treatLicenseWarningAsV022Exemption(), code('WARNING_DOES_NOT_EXEMPT'));
  });

  test('L0603 EXC.FEATURE_NOT_IMPLEMENTED i055', () {
    final q = ReleaseQualifier(features: const []);
    expect(() => q.startI055(), code('FEATURE_NOT_IMPLEMENTED'));
  });

  test('L0603 ReleaseQualifier preview verified ok', () {
    final q = ReleaseQualifier(
      features: const [
        ReleaseFeature(
          id: 'core',
          status: FeatureStatus.verified,
          displayedAsSupported: true,
        ),
      ],
    );
    final b = q.preview();
    expect(b.storeReleaseAccepted, isFalse);
  });
}
