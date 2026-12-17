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
            publicInvitePayload: '{"endpoint":"https://127.0.0.1/x"}',
            onPasscodeChanged: (_) {},
            onLookupPasscode: () => lookedUp = true,
          ),
        ),
      ),
    );
    expect(find.byKey(const Key('peer-invite-fingerprint')), findsOneWidget);
    expect(find.byKey(const Key('peer-invite-passcode')), findsOneWidget);
    expect(find.byKey(const Key('peer-invite-qr-capacity')), findsOneWidget);
    expect(find.byKey(const Key('peer-invite-public-payload')), findsOneWidget);
    expect(find.byKey(const Key('peer-invite-copy-payload')), findsOneWidget);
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

  testWidgets('public invite payload is selectable; no address means honest gate',
      (tester) async {
    const payload =
        '{"schemaVersion":"1.0.0","endpoint":"https://127.0.0.1:9/studio/peer/v1","fingerprint":"abc"}';
    var lookedUp = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PeerInviteLogicFields(
            fingerprint: 'abc',
            passcode: '123456',
            qrFitsSingle: true,
            hostAddressKnown: false,
            fingerprintConfirmed: true,
            publicInvitePayload: payload,
            onPasscodeChanged: (_) {},
            onLookupPasscode: () => lookedUp = true,
          ),
        ),
      ),
    );
    expect(find.byKey(const Key('peer-invite-public-payload')), findsOneWidget);
    expect(find.textContaining('请先通过二维码、引导连接、发现或粘贴邀请'), findsOneWidget);
    await tester.tap(find.byKey(const Key('peer-invite-passcode-lookup')));
    await tester.pump();
    expect(lookedUp, isFalse);
  });
}
