import 'package:studio_contracts/studio_contracts.dart';

const publisherResponsibilityKinds = {'publisherResponsibility'};

final class PublisherResponsibilityRequest {
  const PublisherResponsibilityRequest({
    required this.kind,
    this.userInitiatedDownload = false,
    this.userDownloadExemptsPublisher = false,
  });

  /// `publisherResponsibility`.
  final String kind;

  /// True when the bytes were fetched by a user-initiated
  /// download.
  final bool userInitiatedDownload;

  /// True when the caller treats that user-initiated download
  /// as automatically exempting the publisher.
  final bool userDownloadExemptsPublisher;
}

final class PublisherResponsibilityReceipt {
  const PublisherResponsibilityReceipt({
    required this.admitted,
    required this.userInitiatedDownload,
    required this.publisherExemptedByUserDownload,
  });

  final bool admitted;
  final bool userInitiatedDownload;

  /// Always false. A user-initiated download does not
  /// automatically exempt the publisher.
  final bool publisherExemptedByUserDownload;
}

/// DEV-PURE s1a admission: a user-initiated download does not
/// automatically exempt the publisher from distribution
/// responsibility.
///
/// This does not re-qualify Increment 4.11
/// OperationImplicationAdmission (C does not imply H or D;
/// A does not imply self-hosting), Increment 4.13
/// SubjectClassificationAdmission, Increment 4.14
/// RestrictionDisclosureAdmission, or I-033
/// “不代表许可grant.” It does not officialize App Store term
/// checks, vendor-offer verification, or
/// “不因有API就推断获得自托管权利.” A paid API, packing
/// runtime, and CommercialUseContext evaluator are not
/// invented. I-013 stays partial. I-033
/// “真实资金对账仍未打开” is not cleared.
final class PublisherResponsibilityAdmission {
  bool operationImplicationRequalified = false;
  bool subjectClassificationRequalified = false;
  bool restrictionDisclosureRequalified = false;
  bool i033GrantRequalified = false;
  bool licenseProvenanceRequalified = false;
  bool legalSelfContainedRequalified = false;
  bool paidApiCalled = false;
  bool jobArchivalInvented = false;
  bool quoteApplyStarted = false;
  bool secretStoreInvented = false;
  bool packingRuntimeInvented = false;
  bool billingRuntimeInvented = false;
  bool commercialUseContextInvented = false;
  bool storeTermsRuntimeInvented = false;

  PublisherResponsibilityReceipt admit(
    PublisherResponsibilityRequest request,
  ) {
    if (!publisherResponsibilityKinds.contains(request.kind)) {
      throw const StudioException(
        'PUBLISHER_RESPONSIBILITY_KIND_UNKNOWN',
        'publication',
      );
    }
    if (request.userDownloadExemptsPublisher) {
      throw const StudioException(
        'USER_DOWNLOAD_DOES_NOT_EXEMPT_PUBLISHER',
        'publication',
      );
    }
    return PublisherResponsibilityReceipt(
      admitted: true,
      userInitiatedDownload: request.userInitiatedDownload,
      publisherExemptedByUserDownload: false,
    );
  }
}
