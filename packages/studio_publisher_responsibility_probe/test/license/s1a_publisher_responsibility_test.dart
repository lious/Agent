import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_publisher_responsibility_probe/studio_publisher_responsibility_probe.dart';
import 'package:test/test.dart';

/// Increment 4.15 official s1a leftover: a user-initiated
/// download does not automatically exempt the publisher.
///
/// This file does not re-qualify Increment 4.11
/// OperationImplicationAdmission, Increment 4.13
/// SubjectClassificationAdmission, Increment 4.14
/// RestrictionDisclosureAdmission, or I-033
/// “不代表许可grant.” InversePatch kind stays
/// restoreSnapshot. Project user_version stays 9.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  test('a user-initiated download does not automatically exempt the publisher', () {
    final admission = PublisherResponsibilityAdmission();
    for (final userDownload in [false, true]) {
      final receipt = admission.admit(
        PublisherResponsibilityRequest(
          kind: 'publisherResponsibility',
          userInitiatedDownload: userDownload,
        ),
      );
      expect(receipt.admitted, isTrue);
      expect(receipt.userInitiatedDownload, userDownload);
      expect(receipt.publisherExemptedByUserDownload, isFalse);
    }

    expect(
      () => admission.admit(
        const PublisherResponsibilityRequest(kind: 'unknown'),
      ),
      code('PUBLISHER_RESPONSIBILITY_KIND_UNKNOWN'),
    );
    expect(
      () => admission.admit(
        const PublisherResponsibilityRequest(
          kind: 'unknown',
          userInitiatedDownload: true,
          userDownloadExemptsPublisher: true,
        ),
      ),
      code('PUBLISHER_RESPONSIBILITY_KIND_UNKNOWN'),
    );
    expect(
      () => admission.admit(
        const PublisherResponsibilityRequest(
          kind: 'publisherResponsibility',
          userInitiatedDownload: true,
          userDownloadExemptsPublisher: true,
        ),
      ),
      code('USER_DOWNLOAD_DOES_NOT_EXEMPT_PUBLISHER'),
    );
    expect(
      () => admission.admit(
        const PublisherResponsibilityRequest(
          kind: 'publisherResponsibility',
          userDownloadExemptsPublisher: true,
        ),
      ),
      code('USER_DOWNLOAD_DOES_NOT_EXEMPT_PUBLISHER'),
    );
  });

  test('OperationImplicationAdmission, SubjectClassificationAdmission, RestrictionDisclosureAdmission, I-033 grant, and paid APIs stay closed', () {
    final admission = PublisherResponsibilityAdmission();
    expect(admission.operationImplicationRequalified, isFalse);
    expect(admission.subjectClassificationRequalified, isFalse);
    expect(admission.restrictionDisclosureRequalified, isFalse);
    expect(admission.i033GrantRequalified, isFalse);
    expect(admission.licenseProvenanceRequalified, isFalse);
    expect(admission.legalSelfContainedRequalified, isFalse);
    expect(admission.paidApiCalled, isFalse);
    expect(admission.jobArchivalInvented, isFalse);
    expect(admission.quoteApplyStarted, isFalse);
    expect(admission.secretStoreInvented, isFalse);
    expect(admission.packingRuntimeInvented, isFalse);
    expect(admission.billingRuntimeInvented, isFalse);
    expect(admission.commercialUseContextInvented, isFalse);
    expect(admission.storeTermsRuntimeInvented, isFalse);
  });
}
