import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_subject_classification_probe/studio_subject_classification_probe.dart';
import 'package:test/test.dart';

/// Increment 4.13 official s1a leftover: free user-acquisition
/// must not automatically be treated as non-commercial, and
/// the end-user's own creative rights must be evaluated
/// separately from the operator's rights.
///
/// This file does not re-qualify Increment 3.35
/// LicenseProvenanceAdmission, Increment 4.11
/// OperationImplicationAdmission, Increment 4.12
/// LegalSelfContainedAdmission, or I-033 “不代表许可grant.”
/// InversePatch kind stays restoreSnapshot. Project
/// user_version stays 9.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  test('free acquisition is not automatically non-commercial, and creator and operator rights are evaluated separately', () {
    final admission = SubjectClassificationAdmission();
    final receipt = admission.admit(
      const SubjectClassificationRequest(kind: 'subjectClassification'),
    );
    expect(receipt.admitted, isTrue);
    expect(receipt.freeAcquisitionTreatedAsNonCommercial, isFalse);
    expect(receipt.creatorAndOperatorRightsEvaluatedSeparately, isTrue);

    expect(
      () => admission.admit(
        const SubjectClassificationRequest(kind: 'unknown'),
      ),
      code('SUBJECT_CLASSIFICATION_KIND_UNKNOWN'),
    );
    expect(
      () => admission.admit(
        const SubjectClassificationRequest(
          kind: 'unknown',
          treatsFreeAcquisitionAsNonCommercial: true,
        ),
      ),
      code('SUBJECT_CLASSIFICATION_KIND_UNKNOWN'),
    );
    expect(
      () => admission.admit(
        const SubjectClassificationRequest(
          kind: 'subjectClassification',
          treatsFreeAcquisitionAsNonCommercial: true,
        ),
      ),
      code('FREE_ACQUISITION_NOT_AUTOMATICALLY_NONCOMMERCIAL'),
    );
    expect(
      () => admission.admit(
        const SubjectClassificationRequest(
          kind: 'subjectClassification',
          mergesCreatorAndOperatorRights: true,
        ),
      ),
      code('CREATOR_AND_OPERATOR_RIGHTS_MUST_BE_SEPARATE'),
    );
  });

  test('LicenseProvenanceAdmission, OperationImplicationAdmission, LegalSelfContainedAdmission, I-033 grant, and paid APIs stay closed', () {
    final admission = SubjectClassificationAdmission();
    expect(admission.licenseProvenanceRequalified, isFalse);
    expect(admission.operationImplicationRequalified, isFalse);
    expect(admission.legalSelfContainedRequalified, isFalse);
    expect(admission.i033GrantRequalified, isFalse);
    expect(admission.crossAppRecheckRequalified, isFalse);
    expect(admission.paidApiCalled, isFalse);
    expect(admission.jobArchivalInvented, isFalse);
    expect(admission.quoteApplyStarted, isFalse);
    expect(admission.secretStoreInvented, isFalse);
    expect(admission.packingRuntimeInvented, isFalse);
    expect(admission.billingRuntimeInvented, isFalse);
  });
}
