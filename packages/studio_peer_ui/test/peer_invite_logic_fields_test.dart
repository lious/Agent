import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_peer_ui/peer_invite_fields.dart';

void main() {
  testWidgets('invite logic fields expose fingerprint passcode qr and lookup',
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
            fingerprintConfirmed: true,
            qrPayloadPreview: '{"endpoint":"https://127.0.0.1/x"}',
            onPasscodeChanged: (_) {},
            onLookupPasscode: () => lookedUp = true,
          ),
        ),
      ),
    );
    expect(find.byKey(const Key('peer-invite-fingerprint')), findsOneWidget);
    expect(find.byKey(const Key('peer-invite-passcode')), findsOneWidget);
    expect(find.byKey(const Key('peer-invite-qr-capacity')), findsOneWidget);
    expect(find.byKey(const Key('peer-invite-passcode-lookup')), findsOneWidget);
    await tester.tap(find.byKey(const Key('peer-invite-passcode-lookup')));
    await tester.pump();
    expect(lookedUp, isTrue);
  });

  testWidgets('lookup stays disabled until fingerprint confirmed', (tester) async {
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
  });
}
