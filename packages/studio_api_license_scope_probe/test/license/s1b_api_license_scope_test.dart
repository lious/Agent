import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_api_license_scope_probe/studio_api_license_scope_probe.dart';
import 'package:test/test.dart';

/// Increment 4.25 official s1b leftover: an API license
/// for one model does not transfer to other weight packs.
///
/// This file does not officialize Increment 4.11
/// A_DOES_NOT_IMPLY_SELF_HOSTING. InversePatch kind stays
/// restoreSnapshot. Project user_version stays 9.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  test('an API license for one model does not transfer to other weight packs', () {
    final admission = ApiLicenseScopeAdmission();
    for (final claimed in [false, true]) {
      final receipt = admission.admit(
        ApiLicenseScopeRequest(
          kind: 'apiLicenseScope',
          sourceHasApiLicense: claimed,
        ),
      );
      expect(receipt.admitted, isTrue);
      expect(receipt.sourceHasApiLicense, claimed);
      expect(receipt.transferredToOtherWeights, isFalse);
    }

    expect(
      () => admission.admit(
        const ApiLicenseScopeRequest(kind: 'unknown'),
      ),
      code('API_LICENSE_SCOPE_KIND_UNKNOWN'),
    );
    expect(
      () => admission.admit(
        const ApiLicenseScopeRequest(
          kind: 'apiLicenseScope',
          sourceHasApiLicense: true,
          transfersToOtherWeights: true,
        ),
      ),
      code('API_LICENSE_DOES_NOT_TRANSFER_TO_OTHER_WEIGHTS'),
    );
  });

  test('A_DOES_NOT_IMPLY_SELF_HOSTING, paid APIs, and prior admissions stay closed', () {
    final admission = ApiLicenseScopeAdmission();
    expect(admission.operationImplicationRequalified, isFalse);
    expect(admission.personalExceptionScopeRequalified, isFalse);
    expect(admission.evidenceInheritanceRequalified, isFalse);
    expect(admission.licenseProvenanceRequalified, isFalse);
    expect(admission.localNoncommercialRequalified, isFalse);
    expect(admission.sharedObligationRequalified, isFalse);
    expect(admission.subjectClassificationRequalified, isFalse);
    expect(admission.chainImplicationRequalified, isFalse);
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
    expect(admission.trainingRuntimeInvented, isFalse);
    expect(admission.realDeviceClaimed, isFalse);
  });
}
