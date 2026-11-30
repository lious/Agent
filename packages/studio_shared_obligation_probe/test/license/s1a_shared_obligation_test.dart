import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_shared_obligation_probe/studio_shared_obligation_probe.dart';
import 'package:test/test.dart';

/// Increment 4.17 official s1a leftover: itemized SBOM / rights
/// verification for code, weights, VAE, tokenizer, phonemizer,
/// voice library, training data, and reference material, and
/// retention of public license text, NOTICE, modification
/// notice, attribution, and AUP.
///
/// This file does not officialize Increment 3.35
/// UPSTREAM_CONDITIONS_WASHED or the Increment 4.08
/// package-public-license-info contract. InversePatch kind
/// stays restoreSnapshot. Project user_version stays 9.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

const _retained = SharedObligationRequest(
  kind: 'sharedObligation',
  componentKind: 'weights',
  rightsVerified: true,
  licenseRetained: true,
  noticeRetained: true,
  modificationNoticeRetained: true,
  attributionRetained: true,
  aupRetained: true,
);

void main() {
  test('each itemized component is admitted only when rights were verified and license, NOTICE, modification notice, attribution, and AUP were retained', () {
    final admission = SharedObligationAdmission();
    for (final component in sharedObligationComponents) {
      final receipt = admission.admit(
        SharedObligationRequest(
          kind: 'sharedObligation',
          componentKind: component,
          rightsVerified: true,
          licenseRetained: true,
          noticeRetained: true,
          modificationNoticeRetained: true,
          attributionRetained: true,
          aupRetained: true,
        ),
      );
      expect(receipt.admitted, isTrue);
      expect(receipt.componentKind, component);
      expect(receipt.rightsVerified, isTrue);
      expect(receipt.licenseRetained, isTrue);
      expect(receipt.noticeRetained, isTrue);
      expect(receipt.modificationNoticeRetained, isTrue);
      expect(receipt.attributionRetained, isTrue);
      expect(receipt.aupRetained, isTrue);
      expect(receipt.privateContractBodyStored, isFalse);
    }

    expect(
      () => admission.admit(
        const SharedObligationRequest(
          kind: 'unknown',
          componentKind: 'weights',
          rightsVerified: true,
          licenseRetained: true,
          noticeRetained: true,
          modificationNoticeRetained: true,
          attributionRetained: true,
          aupRetained: true,
        ),
      ),
      code('SHARED_OBLIGATION_KIND_UNKNOWN'),
    );
    expect(
      () => admission.admit(
        const SharedObligationRequest(
          kind: 'sharedObligation',
          componentKind: 'font',
          rightsVerified: true,
          licenseRetained: true,
          noticeRetained: true,
          modificationNoticeRetained: true,
          attributionRetained: true,
          aupRetained: true,
        ),
      ),
      code('SHARED_OBLIGATION_KIND_UNKNOWN'),
    );
    expect(
      () => admission.admit(
        const SharedObligationRequest(
          kind: 'sharedObligation',
          componentKind: 'weights',
        ),
      ),
      code('COMPONENT_RIGHTS_UNVERIFIED'),
    );
    expect(
      () => admission.admit(_retained.copyWith(licenseRetained: false)),
      code('LICENSE_TEXT_NOT_RETAINED'),
    );
    expect(
      () => admission.admit(_retained.copyWith(noticeRetained: false)),
      code('NOTICE_NOT_RETAINED'),
    );
    expect(
      () => admission.admit(
        _retained.copyWith(modificationNoticeRetained: false),
      ),
      code('MODIFICATION_NOTICE_NOT_RETAINED'),
    );
    expect(
      () => admission.admit(_retained.copyWith(attributionRetained: false)),
      code('ATTRIBUTION_NOT_RETAINED'),
    );
    expect(
      () => admission.admit(_retained.copyWith(aupRetained: false)),
      code('AUP_NOT_RETAINED'),
    );
  });

  test('UPSTREAM_CONDITIONS_WASHED, package-public-license-info, packing, secret-store, and paid APIs stay closed', () {
    final admission = SharedObligationAdmission();
    expect(admission.licenseProvenanceRequalified, isFalse);
    expect(admission.packagePublicLicenseRequalified, isFalse);
    expect(admission.outputAssuranceRequalified, isFalse);
    expect(admission.distributionCompatibilityRequalified, isFalse);
    expect(admission.operationImplicationRequalified, isFalse);
    expect(admission.publisherResponsibilityRequalified, isFalse);
    expect(admission.subjectClassificationRequalified, isFalse);
    expect(admission.restrictionDisclosureRequalified, isFalse);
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
  });
}

extension on SharedObligationRequest {
  SharedObligationRequest copyWith({
    bool? licenseRetained,
    bool? noticeRetained,
    bool? modificationNoticeRetained,
    bool? attributionRetained,
    bool? aupRetained,
  }) {
    return SharedObligationRequest(
      kind: kind,
      componentKind: componentKind,
      rightsVerified: rightsVerified,
      licenseRetained: licenseRetained ?? this.licenseRetained,
      noticeRetained: noticeRetained ?? this.noticeRetained,
      modificationNoticeRetained:
          modificationNoticeRetained ?? this.modificationNoticeRetained,
      attributionRetained: attributionRetained ?? this.attributionRetained,
      aupRetained: aupRetained ?? this.aupRetained,
    );
  }
}
