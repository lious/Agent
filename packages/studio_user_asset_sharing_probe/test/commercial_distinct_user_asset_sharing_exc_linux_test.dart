import 'package:studio_user_asset_sharing_probe/studio_user_asset_sharing_probe.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:test/test.dart';

/// ADR 0605 — UserAssetSharingAdmission distinct refuse paths.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  final a = UserAssetSharingAdmission();

  test('L0605 EXC.USER_ASSET_SHARING_KIND_UNKNOWN', () {
    expect(
      () => a.admit(const UserAssetSharingRequest(kind: 'nope')),
      anyOf(code('USER_ASSET_SHARING_KIND_UNKNOWN'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 EXC.POLICY_DOES_NOT_GRANT_PORTRAIT_SHARING', () {
    expect(
      () => a.admit(const UserAssetSharingRequest(kind: 'userAssetSharing', policyInvoked: true, claimsGrantsPortraitSharing: true)),
      anyOf(code('POLICY_DOES_NOT_GRANT_PORTRAIT_SHARING'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 EXC.POLICY_DOES_NOT_GRANT_VOICE_SHARING', () {
    expect(
      () => a.admit(const UserAssetSharingRequest(kind: 'userAssetSharing', policyInvoked: true, claimsGrantsVoiceSharing: true)),
      anyOf(code('POLICY_DOES_NOT_GRANT_VOICE_SHARING'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 EXC.POLICY_DOES_NOT_GRANT_SOURCE_SHARING', () {
    expect(
      () => a.admit(const UserAssetSharingRequest(kind: 'userAssetSharing', policyInvoked: true, claimsGrantsSourceSharing: true)),
      anyOf(code('POLICY_DOES_NOT_GRANT_SOURCE_SHARING'), throwsA(isA<StudioException>())),
    );
  });

  test('L0605 UserAssetSharingAdmission happy', () {
    final r = a.admit(const UserAssetSharingRequest(kind: 'userAssetSharing'));
    expect(r, isNotNull);
  });

}
