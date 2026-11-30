import 'package:studio_contracts/studio_contracts.dart';

const subjectClassificationKinds = {'subjectClassification'};

final class SubjectClassificationRequest {
  const SubjectClassificationRequest({
    required this.kind,
    this.treatsFreeAcquisitionAsNonCommercial = false,
    this.mergesCreatorAndOperatorRights = false,
  });

  /// `subjectClassification`.
  final String kind;

  /// True when free user-acquisition is automatically treated
  /// as a non-commercial use.
  final bool treatsFreeAcquisitionAsNonCommercial;

  /// True when the end-user's own creative rights and the
  /// operator's rights are evaluated as a single assessment.
  final bool mergesCreatorAndOperatorRights;
}

final class SubjectClassificationReceipt {
  const SubjectClassificationReceipt({
    required this.admitted,
    required this.freeAcquisitionTreatedAsNonCommercial,
    required this.creatorAndOperatorRightsEvaluatedSeparately,
  });

  final bool admitted;
  final bool freeAcquisitionTreatedAsNonCommercial;
  final bool creatorAndOperatorRightsEvaluatedSeparately;
}

/// DEV-PURE s1a admission: free user-acquisition must not
/// automatically be treated as non-commercial, and the
/// end-user's own creative rights must be evaluated separately
/// from the operator's rights.
///
/// This does not re-qualify Increment 3.35
/// LicenseProvenanceAdmission (trusted-config role issuance
/// and PERSONAL_EXEMPTION_SELF_SELECTED), Increment 4.11
/// OperationImplicationAdmission, Increment 4.12
/// LegalSelfContainedAdmission, or I-033 “不代表许可grant.”
/// A paid API, billing runtime, and job-archival coordinator
/// are not invented. I-013 stays partial. I-033
/// “真实资金对账仍未打开” is not cleared.
final class SubjectClassificationAdmission {
  bool licenseProvenanceRequalified = false;
  bool operationImplicationRequalified = false;
  bool legalSelfContainedRequalified = false;
  bool i033GrantRequalified = false;
  bool crossAppRecheckRequalified = false;
  bool paidApiCalled = false;
  bool jobArchivalInvented = false;
  bool quoteApplyStarted = false;
  bool secretStoreInvented = false;
  bool packingRuntimeInvented = false;
  bool billingRuntimeInvented = false;

  SubjectClassificationReceipt admit(SubjectClassificationRequest request) {
    if (!subjectClassificationKinds.contains(request.kind)) {
      throw const StudioException(
        'SUBJECT_CLASSIFICATION_KIND_UNKNOWN',
        'publication',
      );
    }
    if (request.treatsFreeAcquisitionAsNonCommercial) {
      throw const StudioException(
        'FREE_ACQUISITION_NOT_AUTOMATICALLY_NONCOMMERCIAL',
        'publication',
      );
    }
    if (request.mergesCreatorAndOperatorRights) {
      throw const StudioException(
        'CREATOR_AND_OPERATOR_RIGHTS_MUST_BE_SEPARATE',
        'publication',
      );
    }
    return const SubjectClassificationReceipt(
      admitted: true,
      freeAcquisitionTreatedAsNonCommercial: false,
      creatorAndOperatorRightsEvaluatedSeparately: true,
    );
  }
}
