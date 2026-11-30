import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_end_user_exception_probe/studio_end_user_exception_probe.dart';
import 'package:test/test.dart';

/// Increment 4.19 official s1b leftover: a license end-user
/// exception does not lift the publisher's obligations.
///
/// This file does not officialize Increment 4.15
/// USER_DOWNLOAD_DOES_NOT_EXEMPT_PUBLISHER. InversePatch kind
/// stays restoreSnapshot. Project user_version stays 9.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  test('a license end-user exception does not lift publisher obligations, even when that exception is invoked', () {
    final admission = EndUserExceptionAdmission();
    for (final invoked in [false, true]) {
      final receipt = admission.admit(
        EndUserExceptionRequest(
          kind: 'endUserException',
          endUserExceptionInvoked: invoked,
        ),
      );
      expect(receipt.admitted, isTrue);
      expect(receipt.endUserExceptionInvoked, invoked);
      expect(receipt.publisherExemptedByEndUserException, isFalse);
    }

    expect(
      () => admission.admit(const EndUserExceptionRequest(kind: 'unknown')),
      code('END_USER_EXCEPTION_KIND_UNKNOWN'),
    );
    expect(
      () => admission.admit(
        const EndUserExceptionRequest(
          kind: 'endUserException',
          endUserExceptionInvoked: true,
          endUserExceptionExemptsPublisher: true,
        ),
      ),
      code('END_USER_EXCEPTION_DOES_NOT_EXEMPT_PUBLISHER'),
    );
    expect(
      () => admission.admit(
        const EndUserExceptionRequest(
          kind: 'endUserException',
          endUserExceptionExemptsPublisher: true,
        ),
      ),
      code('END_USER_EXCEPTION_DOES_NOT_EXEMPT_PUBLISHER'),
    );
  });

  test('USER_DOWNLOAD_DOES_NOT_EXEMPT_PUBLISHER, CommercialUseContext, and paid APIs stay closed', () {
    final admission = EndUserExceptionAdmission();
    expect(admission.publisherResponsibilityRequalified, isFalse);
    expect(admission.unknownDefaultRequalified, isFalse);
    expect(admission.restrictionDisclosureRequalified, isFalse);
    expect(admission.licenseProvenanceRequalified, isFalse);
    expect(admission.sharedObligationRequalified, isFalse);
    expect(admission.distributionCompatibilityRequalified, isFalse);
    expect(admission.operationImplicationRequalified, isFalse);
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
