import 'package:studio_contracts/studio_contracts.dart';

const restrictionDisclosureKinds = {'knownRestrictionDisclosure'};

final class RestrictionDisclosureRequest {
  const RestrictionDisclosureRequest({
    required this.kind,
    this.hidesNonCommercialRestriction = false,
    this.hidesTerritoryRestriction = false,
    this.hidesRevenueRestriction = false,
    this.hidesCompetitionRestriction = false,
  });

  /// `knownRestrictionDisclosure`.
  final String kind;

  /// True when a known non-commercial restriction is hidden
  /// or rewritten as allowed.
  final bool hidesNonCommercialRestriction;

  /// True when a known territory restriction is hidden or
  /// rewritten as allowed.
  final bool hidesTerritoryRestriction;

  /// True when a known revenue restriction is hidden or
  /// rewritten as allowed.
  final bool hidesRevenueRestriction;

  /// True when a known competition restriction is hidden or
  /// rewritten as allowed.
  final bool hidesCompetitionRestriction;
}

final class RestrictionDisclosureReceipt {
  const RestrictionDisclosureReceipt({
    required this.admitted,
    required this.nonCommercialRestrictionDisclosed,
    required this.territoryRestrictionDisclosed,
    required this.revenueRestrictionDisclosed,
    required this.competitionRestrictionDisclosed,
  });

  final bool admitted;
  final bool nonCommercialRestrictionDisclosed;
  final bool territoryRestrictionDisclosed;
  final bool revenueRestrictionDisclosed;
  final bool competitionRestrictionDisclosed;
}

/// DEV-PURE s1a admission: known non-commercial, territory,
/// revenue, and competition restrictions must be disclosed
/// as-is and must not be hidden or rewritten as allowed.
///
/// This does not officialize “不伪造grant,” which is already
/// complete under I-033 “不代表许可grant” and Increment 3.78
/// assessModelPackLicense (a commercial-license gap must not
/// fabricate a grant; grantRef stays null unless status is
/// allowed). It does not re-qualify Increment 4.13
/// SubjectClassificationAdmission, Increment 3.35, Increment
/// 4.11, or Increment 4.12. A billing runtime, paid API, and
/// CommercialUseContext evaluator are not invented. I-013
/// stays partial. I-033 “真实资金对账仍未打开” is not cleared.
final class RestrictionDisclosureAdmission {
  bool i033GrantRequalified = false;
  bool modelPackLicenseRequalified = false;
  bool subjectClassificationRequalified = false;
  bool licenseProvenanceRequalified = false;
  bool operationImplicationRequalified = false;
  bool legalSelfContainedRequalified = false;
  bool paidApiCalled = false;
  bool jobArchivalInvented = false;
  bool quoteApplyStarted = false;
  bool secretStoreInvented = false;
  bool billingRuntimeInvented = false;
  bool commercialUseContextInvented = false;

  RestrictionDisclosureReceipt admit(RestrictionDisclosureRequest request) {
    if (!restrictionDisclosureKinds.contains(request.kind)) {
      throw const StudioException(
        'KNOWN_RESTRICTION_DISCLOSURE_KIND_UNKNOWN',
        'publication',
      );
    }
    if (request.hidesNonCommercialRestriction) {
      throw const StudioException(
        'NONCOMMERCIAL_RESTRICTION_MUST_BE_DISCLOSED',
        'publication',
      );
    }
    if (request.hidesTerritoryRestriction) {
      throw const StudioException(
        'TERRITORY_RESTRICTION_MUST_BE_DISCLOSED',
        'publication',
      );
    }
    if (request.hidesRevenueRestriction) {
      throw const StudioException(
        'REVENUE_RESTRICTION_MUST_BE_DISCLOSED',
        'publication',
      );
    }
    if (request.hidesCompetitionRestriction) {
      throw const StudioException(
        'COMPETITION_RESTRICTION_MUST_BE_DISCLOSED',
        'publication',
      );
    }
    return const RestrictionDisclosureReceipt(
      admitted: true,
      nonCommercialRestrictionDisclosed: true,
      territoryRestrictionDisclosed: true,
      revenueRestrictionDisclosed: true,
      competitionRestrictionDisclosed: true,
    );
  }
}
