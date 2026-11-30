import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_unknown_extension_probe/studio_unknown_extension_probe.dart';
import 'package:test/test.dart';

/// Increment 4.31 official s1a leftover: when an old client
/// does not recognize an extension, that extension must be
/// presented read-only.
///
/// This file does not officialize I-058 WARNING_IS_NOT_HARD_BLOCK
/// or Increment 4.28. InversePatch kind stays restoreSnapshot.
/// Project user_version stays 9.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  test('an unrecognized extension must be presented read-only and must not be treated as writable', () {
    final admission = UnknownExtensionAdmission();

    final unknown = admission.admit(
      const UnknownExtensionRequest(kind: 'unknownExtensionReadOnly'),
    );
    expect(unknown.admitted, isTrue);
    expect(unknown.extensionRecognized, isFalse);
    expect(unknown.readOnly, isTrue);

    final recognized = admission.admit(
      const UnknownExtensionRequest(
        kind: 'unknownExtensionReadOnly',
        extensionRecognized: true,
      ),
    );
    expect(recognized.admitted, isTrue);
    expect(recognized.extensionRecognized, isTrue);
    expect(recognized.readOnly, isFalse);

    expect(
      () => admission.admit(
        const UnknownExtensionRequest(kind: 'unknown'),
      ),
      code('UNKNOWN_EXTENSION_KIND_UNKNOWN'),
    );
    expect(
      () => admission.admit(
        const UnknownExtensionRequest(
          kind: 'unknownExtensionReadOnly',
          treatsUnknownAsWritable: true,
        ),
      ),
      code('UNKNOWN_EXTENSION_MUST_BE_READ_ONLY'),
    );
  });

  test('WARNING_IS_NOT_HARD_BLOCK, OldAppPolicyAdmission, schema v10, typography, and FoundationApp stay closed', () {
    final admission = UnknownExtensionAdmission();
    expect(admission.userAssetSharingRequalified, isFalse);
    expect(admission.oldAppPolicyRequalified, isFalse);
    expect(admission.licenseExecutionRequalified, isFalse);
    expect(admission.releaseQualifierRequalified, isFalse);
    expect(admission.workbenchChromeRequalified, isFalse);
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
    expect(admission.trainingRuntimeInvented, isFalse);
    expect(admission.typographyRuntimeInvented, isFalse);
    expect(admission.realDeviceClaimed, isFalse);
    expect(admission.realDeviceQualificationInvented, isFalse);
    expect(admission.fundReconciliationOpened, isFalse);
    expect(admission.schemaV10Merged, isFalse);
    expect(admission.editProposalsInvented, isFalse);
    expect(admission.foundationAppRewritten, isFalse);
    expect(admission.i010Requalified, isFalse);
  });
}
