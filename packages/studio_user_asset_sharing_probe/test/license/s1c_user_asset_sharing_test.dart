import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_user_asset_sharing_probe/studio_user_asset_sharing_probe.dart';
import 'package:test/test.dart';

/// Increment 4.29 official s1c leftover: the 1C policy does
/// not grant sharing rights over user source materials,
/// portraits, or voice.
///
/// This file does not officialize the 1C allow_with_warning
/// default or Increment 3.32. InversePatch kind stays
/// restoreSnapshot. Project user_version stays 9.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  test('the 1C policy does not grant sharing rights over user source materials, portraits, or voice', () {
    final admission = UserAssetSharingAdmission();
    for (final invoked in [false, true]) {
      final receipt = admission.admit(
        UserAssetSharingRequest(
          kind: 'userAssetSharing',
          policyInvoked: invoked,
        ),
      );
      expect(receipt.admitted, isTrue);
      expect(receipt.policyInvoked, invoked);
      expect(receipt.sourceSharingGranted, isFalse);
      expect(receipt.portraitSharingGranted, isFalse);
      expect(receipt.voiceSharingGranted, isFalse);
    }

    expect(
      () => admission.admit(
        const UserAssetSharingRequest(kind: 'unknown'),
      ),
      code('USER_ASSET_SHARING_KIND_UNKNOWN'),
    );
    expect(
      () => admission.admit(
        const UserAssetSharingRequest(
          kind: 'userAssetSharing',
          policyInvoked: true,
          claimsGrantsSourceSharing: true,
        ),
      ),
      code('POLICY_DOES_NOT_GRANT_SOURCE_SHARING'),
    );
    expect(
      () => admission.admit(
        const UserAssetSharingRequest(
          kind: 'userAssetSharing',
          policyInvoked: true,
          claimsGrantsPortraitSharing: true,
        ),
      ),
      code('POLICY_DOES_NOT_GRANT_PORTRAIT_SHARING'),
    );
    expect(
      () => admission.admit(
        const UserAssetSharingRequest(
          kind: 'userAssetSharing',
          policyInvoked: true,
          claimsGrantsVoiceSharing: true,
        ),
      ),
      code('POLICY_DOES_NOT_GRANT_VOICE_SHARING'),
    );
  });

  test('allow_with_warning default, I-033 consent exemption, ADR 0229 packing, and typography stay closed', () {
    final admission = UserAssetSharingAdmission();
    expect(admission.licenseExecutionRequalified, isFalse);
    expect(admission.oldAppPolicyRequalified, isFalse);
    expect(admission.i033ConsentExemptRequalified, isFalse);
    expect(admission.i033GrantRequalified, isFalse);
    expect(admission.i053WarningExemptRequalified, isFalse);
    expect(admission.packingClusterReopened, isFalse);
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
    expect(admission.realDeviceClaimed, isFalse);
    expect(admission.realDeviceQualificationInvented, isFalse);
    expect(admission.fundReconciliationOpened, isFalse);
    expect(admission.typographyRuntimeInvented, isFalse);
    expect(admission.i010Requalified, isFalse);
  });
}
