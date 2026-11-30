import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_evidence_inheritance_probe/studio_evidence_inheritance_probe.dart';
import 'package:test/test.dart';

/// Increment 4.23 official s1b leftover: a later or derived
/// version does not automatically inherit a prior version's
/// license evidence, even when both are pinned by file hash.
///
/// This file does not officialize Increment 3.35
/// MODEL_NAME_NOT_HASH. InversePatch kind stays
/// restoreSnapshot. Project user_version stays 9.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  test('a later or derived version does not inherit prior-version evidence, even when pinned by hash', () {
    final admission = EvidenceInheritanceAdmission();
    for (final pinned in [false, true]) {
      final receipt = admission.admit(
        EvidenceInheritanceRequest(
          kind: 'evidenceInheritance',
          pinnedByHash: pinned,
        ),
      );
      expect(receipt.admitted, isTrue);
      expect(receipt.pinnedByHash, pinned);
      expect(receipt.priorVersionEvidenceInherited, isFalse);
    }

    expect(
      () => admission.admit(const EvidenceInheritanceRequest(kind: 'unknown')),
      code('EVIDENCE_INHERITANCE_KIND_UNKNOWN'),
    );
    expect(
      () => admission.admit(
        const EvidenceInheritanceRequest(
          kind: 'evidenceInheritance',
          pinnedByHash: true,
          inheritsPriorVersionEvidence: true,
        ),
      ),
      code('PRIOR_VERSION_EVIDENCE_NOT_INHERITED'),
    );
    expect(
      () => admission.admit(
        const EvidenceInheritanceRequest(
          kind: 'evidenceInheritance',
          inheritsPriorVersionEvidence: true,
        ),
      ),
      code('PRIOR_VERSION_EVIDENCE_NOT_INHERITED'),
    );
  });

  test('MODEL_NAME_NOT_HASH, CommercialUseContext, and paid APIs stay closed', () {
    final admission = EvidenceInheritanceAdmission();
    expect(admission.licenseProvenanceRequalified, isFalse);
    expect(admission.localNoncommercialRequalified, isFalse);
    expect(admission.sharedObligationRequalified, isFalse);
    expect(admission.subjectClassificationRequalified, isFalse);
    expect(admission.chainImplicationRequalified, isFalse);
    expect(admission.operationImplicationRequalified, isFalse);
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
  });
}
