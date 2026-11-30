import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_distribution_compatibility_probe/studio_distribution_compatibility_probe.dart';
import 'package:test/test.dart';

/// Increment 4.16 official s1a leftover: D or R must declare
/// that App Store terms, link and source-code obligations,
/// and weight-redistribution compatibility were checked.
///
/// This file does not officialize “不因有API就推断获得自托管
/// 权利” (already complete under Increment 4.11
/// A_DOES_NOT_IMPLY_SELF_HOSTING). It does not invent a
/// store-terms runtime or claim store-release. InversePatch
/// kind stays restoreSnapshot. Project user_version stays 9.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

const _checked = DistributionCompatibilityRequest(
  kind: 'distributionCompatibility',
  operation: 'D',
  storeTermsChecked: true,
  linkSourceObligationsChecked: true,
  weightRedistributionChecked: true,
);

void main() {
  test('D or R is admitted only when store terms, link/source obligations, and weight redistribution were declared checked', () {
    final admission = DistributionCompatibilityAdmission();
    for (final operation in ['D', 'R']) {
      final receipt = admission.admit(
        DistributionCompatibilityRequest(
          kind: 'distributionCompatibility',
          operation: operation,
          storeTermsChecked: true,
          linkSourceObligationsChecked: true,
          weightRedistributionChecked: true,
        ),
      );
      expect(receipt.admitted, isTrue);
      expect(receipt.operation, operation);
      expect(receipt.storeTermsChecked, isTrue);
      expect(receipt.linkSourceObligationsChecked, isTrue);
      expect(receipt.weightRedistributionChecked, isTrue);
      expect(receipt.storeReleaseClaimed, isFalse);
    }

    expect(
      () => admission.admit(
        const DistributionCompatibilityRequest(
          kind: 'unknown',
          operation: 'D',
          storeTermsChecked: true,
          linkSourceObligationsChecked: true,
          weightRedistributionChecked: true,
        ),
      ),
      code('DISTRIBUTION_COMPATIBILITY_KIND_UNKNOWN'),
    );
    expect(
      () => admission.admit(
        const DistributionCompatibilityRequest(
          kind: 'distributionCompatibility',
          operation: 'A',
          storeTermsChecked: true,
          linkSourceObligationsChecked: true,
          weightRedistributionChecked: true,
        ),
      ),
      code('DISTRIBUTION_COMPATIBILITY_KIND_UNKNOWN'),
    );
    expect(
      () => admission.admit(
        const DistributionCompatibilityRequest(
          kind: 'distributionCompatibility',
          operation: 'D',
        ),
      ),
      code('STORE_TERMS_COMPATIBILITY_UNVERIFIED'),
    );
    expect(
      () => admission.admit(
        _checked.copyWith(linkSourceObligationsChecked: false),
      ),
      code('LINK_SOURCE_OBLIGATION_UNVERIFIED'),
    );
    expect(
      () => admission.admit(
        _checked.copyWith(weightRedistributionChecked: false),
      ),
      code('WEIGHT_REDISTRIBUTION_COMPATIBILITY_UNVERIFIED'),
    );
  });

  test('A_DOES_NOT_IMPLY_SELF_HOSTING, PublisherResponsibilityAdmission, I-033 grant, store-terms runtime, and paid APIs stay closed', () {
    final admission = DistributionCompatibilityAdmission();
    expect(admission.operationImplicationRequalified, isFalse);
    expect(admission.publisherResponsibilityRequalified, isFalse);
    expect(admission.subjectClassificationRequalified, isFalse);
    expect(admission.restrictionDisclosureRequalified, isFalse);
    expect(admission.i033GrantRequalified, isFalse);
    expect(admission.i058Requalified, isFalse);
    expect(admission.paidApiCalled, isFalse);
    expect(admission.jobArchivalInvented, isFalse);
    expect(admission.quoteApplyStarted, isFalse);
    expect(admission.secretStoreInvented, isFalse);
    expect(admission.packingRuntimeInvented, isFalse);
    expect(admission.billingRuntimeInvented, isFalse);
    expect(admission.commercialUseContextInvented, isFalse);
    expect(admission.storeTermsRuntimeInvented, isFalse);
    expect(admission.storeReleaseClaimed, isFalse);
  });
}

extension on DistributionCompatibilityRequest {
  DistributionCompatibilityRequest copyWith({
    bool? linkSourceObligationsChecked,
    bool? weightRedistributionChecked,
  }) {
    return DistributionCompatibilityRequest(
      kind: kind,
      operation: operation,
      storeTermsChecked: storeTermsChecked,
      linkSourceObligationsChecked:
          linkSourceObligationsChecked ?? this.linkSourceObligationsChecked,
      weightRedistributionChecked:
          weightRedistributionChecked ?? this.weightRedistributionChecked,
    );
  }
}
