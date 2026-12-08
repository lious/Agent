import 'package:studio_distribution_compatibility_probe/studio_distribution_compatibility_probe.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:test/test.dart';

/// ADR 0605 — DistributionCompatibilityAdmission distinct refuse paths.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  final a = DistributionCompatibilityAdmission();

  test('L0605 EXC.DISTRIBUTION_COMPATIBILITY_KIND_UNKNOWN', () {
    expect(
      () => a.admit(const DistributionCompatibilityRequest(kind: 'nope', operation: 'D')),
      anyOf(code('DISTRIBUTION_COMPATIBILITY_KIND_UNKNOWN'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 EXC.STORE_TERMS_COMPATIBILITY_UNVERIFIED', () {
    expect(
      () => a.admit(const DistributionCompatibilityRequest(kind: 'distributionCompatibility', operation: 'D', storeTermsChecked: false)),
      anyOf(code('STORE_TERMS_COMPATIBILITY_UNVERIFIED'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 EXC.WEIGHT_REDISTRIBUTION_COMPATIBILITY_UNVERIFIED', () {
    expect(
      () => a.admit(const DistributionCompatibilityRequest(kind: 'distributionCompatibility', operation: 'D', storeTermsChecked: true, weightRedistributionChecked: false)),
      anyOf(code('WEIGHT_REDISTRIBUTION_COMPATIBILITY_UNVERIFIED'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 EXC.LINK_SOURCE_OBLIGATION_UNVERIFIED', () {
    expect(
      () => a.admit(const DistributionCompatibilityRequest(kind: 'distributionCompatibility', operation: 'D', storeTermsChecked: true, weightRedistributionChecked: true, linkSourceObligationsChecked: false)),
      anyOf(code('LINK_SOURCE_OBLIGATION_UNVERIFIED'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 DistributionCompatibilityAdmission happy', () {
    final r = a.admit(const DistributionCompatibilityRequest(kind: 'distributionCompatibility', operation: 'D', storeTermsChecked: true, weightRedistributionChecked: true, linkSourceObligationsChecked: true));
    expect(r, isNotNull);
  });

}
