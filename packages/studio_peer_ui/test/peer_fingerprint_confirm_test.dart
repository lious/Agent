import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_peer_ui/peer_invite_fields.dart';

void main() {
  test('any 64-char string is not confirmed without expected guide/invite fp',
      () {
    const typed =
        'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
    expect(typed.length, 64);
    expect(
      peerFingerprintConfirmed(typed: typed, expected: ''),
      isFalse,
    );
  });

  test('confirmation requires exact match to known expected fingerprint', () {
    const expected =
        '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef';
    expect(
      peerFingerprintConfirmed(typed: expected, expected: expected),
      isTrue,
    );
    expect(
      peerFingerprintConfirmed(
        typed:
            'ffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff',
        expected: expected,
      ),
      isFalse,
    );
  });

  testWidgets(
      'passcode lookup button stays disabled until fingerprintConfirmed',
      (tester) async {
    var lookedUp = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PeerInviteLogicFields(
            fingerprint: 'abc123',
            passcode: '123456',
            qrFitsSingle: true,
            hostAddressKnown: true,
            fingerprintConfirmed: false,
            onPasscodeChanged: (_) {},
            onLookupPasscode: () => lookedUp = true,
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('peer-invite-passcode-lookup')));
    await tester.pump();
    expect(lookedUp, isFalse);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PeerInviteLogicFields(
            fingerprint:
                '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef',
            passcode: '123456',
            qrFitsSingle: true,
            hostAddressKnown: true,
            fingerprintConfirmed: true,
            onPasscodeChanged: (_) {},
            onLookupPasscode: () => lookedUp = true,
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('peer-invite-passcode-lookup')));
    await tester.pump();
    expect(lookedUp, isTrue);
  });
}
