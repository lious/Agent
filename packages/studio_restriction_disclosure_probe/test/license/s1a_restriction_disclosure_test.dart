import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_restriction_disclosure_probe/studio_restriction_disclosure_probe.dart';
import 'package:test/test.dart';

/// Increment 4.14 official s1a leftover: known non-commercial,
/// territory, revenue, and competition restrictions must be
/// disclosed as-is.
///
/// This file does not officialize “不伪造grant” (already
/// complete under I-033 “不代表许可grant” and Increment 3.78
/// assessModelPackLicense). It does not re-qualify Increment
/// 4.13, Increment 3.35, Increment 4.11, or Increment 4.12.
/// InversePatch kind stays restoreSnapshot. Project
/// user_version stays 9.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  test('known non-commercial, territory, revenue, and competition restrictions must be disclosed as-is', () {
    final admission = RestrictionDisclosureAdmission();
    final receipt = admission.admit(
      const RestrictionDisclosureRequest(kind: 'knownRestrictionDisclosure'),
    );
    expect(receipt.admitted, isTrue);
    expect(receipt.nonCommercialRestrictionDisclosed, isTrue);
    expect(receipt.territoryRestrictionDisclosed, isTrue);
    expect(receipt.revenueRestrictionDisclosed, isTrue);
    expect(receipt.competitionRestrictionDisclosed, isTrue);

    expect(
      () => admission.admit(
        const RestrictionDisclosureRequest(kind: 'unknown'),
      ),
      code('KNOWN_RESTRICTION_DISCLOSURE_KIND_UNKNOWN'),
    );
    expect(
      () => admission.admit(
        const RestrictionDisclosureRequest(
          kind: 'unknown',
          hidesTerritoryRestriction: true,
        ),
      ),
      code('KNOWN_RESTRICTION_DISCLOSURE_KIND_UNKNOWN'),
    );
    expect(
      () => admission.admit(
        const RestrictionDisclosureRequest(
          kind: 'knownRestrictionDisclosure',
          hidesNonCommercialRestriction: true,
        ),
      ),
      code('NONCOMMERCIAL_RESTRICTION_MUST_BE_DISCLOSED'),
    );
    expect(
      () => admission.admit(
        const RestrictionDisclosureRequest(
          kind: 'knownRestrictionDisclosure',
          hidesTerritoryRestriction: true,
        ),
      ),
      code('TERRITORY_RESTRICTION_MUST_BE_DISCLOSED'),
    );
    expect(
      () => admission.admit(
        const RestrictionDisclosureRequest(
          kind: 'knownRestrictionDisclosure',
          hidesRevenueRestriction: true,
        ),
      ),
      code('REVENUE_RESTRICTION_MUST_BE_DISCLOSED'),
    );
    expect(
      () => admission.admit(
        const RestrictionDisclosureRequest(
          kind: 'knownRestrictionDisclosure',
          hidesCompetitionRestriction: true,
        ),
      ),
      code('COMPETITION_RESTRICTION_MUST_BE_DISCLOSED'),
    );
  });

  test('I-033 grant wording, Increment 3.78 assessModelPackLicense, SubjectClassificationAdmission, and paid APIs stay closed', () {
    final admission = RestrictionDisclosureAdmission();
    expect(admission.i033GrantRequalified, isFalse);
    expect(admission.modelPackLicenseRequalified, isFalse);
    expect(admission.subjectClassificationRequalified, isFalse);
    expect(admission.licenseProvenanceRequalified, isFalse);
    expect(admission.operationImplicationRequalified, isFalse);
    expect(admission.legalSelfContainedRequalified, isFalse);
    expect(admission.paidApiCalled, isFalse);
    expect(admission.jobArchivalInvented, isFalse);
    expect(admission.quoteApplyStarted, isFalse);
    expect(admission.secretStoreInvented, isFalse);
    expect(admission.billingRuntimeInvented, isFalse);
    expect(admission.commercialUseContextInvented, isFalse);
  });
}
