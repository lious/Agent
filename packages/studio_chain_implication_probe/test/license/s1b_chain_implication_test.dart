import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_chain_implication_probe/studio_chain_implication_probe.dart';
import 'package:test/test.dart';

/// Increment 4.21 official s1b leftover: one component being
/// commercializable does not make a chained or composed
/// component, or the pipeline, commercializable.
///
/// This file does not officialize Increment 4.17
/// SharedObligationAdmission. InversePatch kind stays
/// restoreSnapshot. Project user_version stays 9.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  test('a commercializable component does not make a chained component or pipeline commercializable', () {
    final admission = ChainImplicationAdmission();
    for (final commercializable in [false, true]) {
      final receipt = admission.admit(
        ChainImplicationRequest(
          kind: 'chainImplication',
          componentCommercializable: commercializable,
        ),
      );
      expect(receipt.admitted, isTrue);
      expect(receipt.componentCommercializable, commercializable);
      expect(receipt.chainedComponentMadeCommercial, isFalse);
    }

    expect(
      () => admission.admit(const ChainImplicationRequest(kind: 'unknown')),
      code('CHAIN_IMPLICATION_KIND_UNKNOWN'),
    );
    expect(
      () => admission.admit(
        const ChainImplicationRequest(
          kind: 'chainImplication',
          componentCommercializable: true,
          treatsChainedComponentAsCommercial: true,
        ),
      ),
      code('COMPONENT_COMMERCIAL_DOES_NOT_MAKE_CHAIN_COMMERCIAL'),
    );
    expect(
      () => admission.admit(
        const ChainImplicationRequest(
          kind: 'chainImplication',
          treatsChainedComponentAsCommercial: true,
        ),
      ),
      code('COMPONENT_COMMERCIAL_DOES_NOT_MAKE_CHAIN_COMMERCIAL'),
    );
  });

  test('SharedObligationAdmission, CommercialUseContext, and paid APIs stay closed', () {
    final admission = ChainImplicationAdmission();
    expect(admission.sharedObligationRequalified, isFalse);
    expect(admission.operationImplicationRequalified, isFalse);
    expect(admission.licenseProvenanceRequalified, isFalse);
    expect(admission.personalRevenueObligationRequalified, isFalse);
    expect(admission.unknownDefaultRequalified, isFalse);
    expect(admission.restrictionDisclosureRequalified, isFalse);
    expect(admission.endUserExceptionRequalified, isFalse);
    expect(admission.publisherResponsibilityRequalified, isFalse);
    expect(admission.subjectClassificationRequalified, isFalse);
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
