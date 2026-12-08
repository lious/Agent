import 'package:studio_consent_revocation_probe/studio_consent_revocation_probe.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:test/test.dart';

/// ADR 0604 — ConsentRevocationAdmission distinct refuse paths.
Matcher code(String c) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', c));

void main() {
  final a = ConsentRevocationAdmission();

  test('L0604 EXC.CONSENT_REVOCATION_KIND_UNKNOWN', () {
    expect(
      () => a.admit(const ConsentRevocationRequest(
        kind: 'nope',
      )),
      code('CONSENT_REVOCATION_KIND_UNKNOWN'),
    );
  });

  test('L0604 EXC.CONSENT_REVOCATION_STILL_IMMEDIATE', () {
    expect(
      () => a.admit(const ConsentRevocationRequest(
        kind: 'consentRevocationImmediacy', defersPortraitVoiceOrPrivacyRevocation: true,
      )),
      code('CONSENT_REVOCATION_STILL_IMMEDIATE'),
    );
  });

  test('L0604 ConsentRevocationAdmission happy', () {
    final r = a.admit(const ConsentRevocationRequest(
      kind: 'consentRevocationImmediacy',
    ));
    expect(r, isNotNull);
  });

}
