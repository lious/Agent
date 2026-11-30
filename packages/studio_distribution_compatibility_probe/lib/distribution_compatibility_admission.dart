import 'package:studio_contracts/studio_contracts.dart';

const distributionCompatibilityKinds = {'distributionCompatibility'};
const distributionOperations = {'D', 'R'};

final class DistributionCompatibilityRequest {
  const DistributionCompatibilityRequest({
    required this.kind,
    required this.operation,
    this.storeTermsChecked = false,
    this.linkSourceObligationsChecked = false,
    this.weightRedistributionChecked = false,
  });

  /// `distributionCompatibility`.
  final String kind;

  /// s1a operation: only D (in-app weight distribution) or
  /// R (derived-weight redistribution).
  final String operation;

  /// True when App Store terms compatibility was checked.
  /// This flag is a declared check, not a store-terms runtime
  /// or a store-release claim.
  final bool storeTermsChecked;

  /// True when link and source-code obligations were checked.
  final bool linkSourceObligationsChecked;

  /// True when weight-redistribution compatibility was checked.
  final bool weightRedistributionChecked;
}

final class DistributionCompatibilityReceipt {
  const DistributionCompatibilityReceipt({
    required this.admitted,
    required this.operation,
    required this.storeTermsChecked,
    required this.linkSourceObligationsChecked,
    required this.weightRedistributionChecked,
    required this.storeReleaseClaimed,
  });

  final bool admitted;
  final String operation;
  final bool storeTermsChecked;
  final bool linkSourceObligationsChecked;
  final bool weightRedistributionChecked;

  /// Always false. A declared compatibility check is not a
  /// store-release acceptance.
  final bool storeReleaseClaimed;
}

/// DEV-PURE s1a admission: D or R is admitted only when App
/// Store terms, link and source-code obligations, and weight
/// redistribution compatibility were declared checked. This
/// does not evaluate those terms, invent a store-terms
/// runtime, or claim store-release acceptance.
///
/// This does not officialize “不因有API就推断获得自托管权利”
/// (already complete under Increment 4.11
/// A_DOES_NOT_IMPLY_SELF_HOSTING). It does not re-qualify
/// Increment 4.15 PublisherResponsibilityAdmission,
/// Increment 4.13, Increment 4.14, or I-033
/// “不代表许可grant.” A paid API, packing runtime, and
/// CommercialUseContext evaluator are not invented. I-013
/// stays partial. I-033 “真实资金对账仍未打开” is not
/// cleared.
final class DistributionCompatibilityAdmission {
  bool operationImplicationRequalified = false;
  bool publisherResponsibilityRequalified = false;
  bool subjectClassificationRequalified = false;
  bool restrictionDisclosureRequalified = false;
  bool i033GrantRequalified = false;
  bool i058Requalified = false;
  bool paidApiCalled = false;
  bool jobArchivalInvented = false;
  bool quoteApplyStarted = false;
  bool secretStoreInvented = false;
  bool packingRuntimeInvented = false;
  bool billingRuntimeInvented = false;
  bool commercialUseContextInvented = false;
  bool storeTermsRuntimeInvented = false;
  bool storeReleaseClaimed = false;

  DistributionCompatibilityReceipt admit(
    DistributionCompatibilityRequest request,
  ) {
    if (!distributionCompatibilityKinds.contains(request.kind) ||
        !distributionOperations.contains(request.operation)) {
      throw const StudioException(
        'DISTRIBUTION_COMPATIBILITY_KIND_UNKNOWN',
        'publication',
      );
    }
    if (!request.storeTermsChecked) {
      throw const StudioException(
        'STORE_TERMS_COMPATIBILITY_UNVERIFIED',
        'publication',
      );
    }
    if (!request.linkSourceObligationsChecked) {
      throw const StudioException(
        'LINK_SOURCE_OBLIGATION_UNVERIFIED',
        'publication',
      );
    }
    if (!request.weightRedistributionChecked) {
      throw const StudioException(
        'WEIGHT_REDISTRIBUTION_COMPATIBILITY_UNVERIFIED',
        'publication',
      );
    }
    return DistributionCompatibilityReceipt(
      admitted: true,
      operation: request.operation,
      storeTermsChecked: true,
      linkSourceObligationsChecked: true,
      weightRedistributionChecked: true,
      storeReleaseClaimed: false,
    );
  }
}
