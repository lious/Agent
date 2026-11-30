import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_local_noncommercial_probe/studio_local_noncommercial_probe.dart';
import 'package:test/test.dart';

/// Increment 4.22 official s1b leftover: a local or on-device
/// run is not automatically non-commercial.
///
/// This file does not officialize Increment 4.17
/// SharedObligationAdmission or Increment 4.13
/// FREE_ACQUISITION_NOT_AUTOMATICALLY_NONCOMMERCIAL.
/// InversePatch kind stays restoreSnapshot. Project
/// user_version stays 9.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  test('a local or on-device run is not automatically non-commercial', () {
    final admission = LocalNoncommercialAdmission();
    for (final local in [false, true]) {
      final receipt = admission.admit(
        LocalNoncommercialRequest(
          kind: 'localNoncommercial',
          runsLocally: local,
        ),
      );
      expect(receipt.admitted, isTrue);
      expect(receipt.runsLocally, local);
      expect(receipt.localTreatedAsNonCommercial, isFalse);
    }

    expect(
      () => admission.admit(const LocalNoncommercialRequest(kind: 'unknown')),
      code('LOCAL_NONCOMMERCIAL_KIND_UNKNOWN'),
    );
    expect(
      () => admission.admit(
        const LocalNoncommercialRequest(
          kind: 'localNoncommercial',
          runsLocally: true,
          treatsLocalAsNonCommercial: true,
        ),
      ),
      code('LOCAL_DOES_NOT_MEAN_NONCOMMERCIAL'),
    );
    expect(
      () => admission.admit(
        const LocalNoncommercialRequest(
          kind: 'localNoncommercial',
          treatsLocalAsNonCommercial: true,
        ),
      ),
      code('LOCAL_DOES_NOT_MEAN_NONCOMMERCIAL'),
    );
  });

  test('SharedObligationAdmission, FREE_ACQUISITION_NOT_AUTOMATICALLY_NONCOMMERCIAL, and paid APIs stay closed', () {
    final admission = LocalNoncommercialAdmission();
    expect(admission.subjectClassificationRequalified, isFalse);
    expect(admission.sharedObligationRequalified, isFalse);
    expect(admission.chainImplicationRequalified, isFalse);
    expect(admission.operationImplicationRequalified, isFalse);
    expect(admission.licenseProvenanceRequalified, isFalse);
    expect(admission.personalRevenueObligationRequalified, isFalse);
    expect(admission.unknownDefaultRequalified, isFalse);
    expect(admission.restrictionDisclosureRequalified, isFalse);
    expect(admission.endUserExceptionRequalified, isFalse);
    expect(admission.publisherResponsibilityRequalified, isFalse);
    expect(admission.i033GrantRequalified, isFalse);
    expect(admission.paidApiCalled, isFalse);
    expect(admission.jobArchivalInvented, isFalse);
    expect(admission.quoteApplyStarted, isFalse);
    expect(admission.secretStoreInvented, isFalse);
    expect(admission.packingRuntimeInvented, isFalse);
    expect(admission.billingRuntimeInvented, isFalse);
    expect(admission.commercialUseContextInvented, isFalse);
    expect(admission.storeTermsRuntimeInvented, isFalse);
    expect(admission.storeReleaseClaimed, isFalse);
    expect(admission.affiliateRevenueAggregated, isFalse);
  });
}
