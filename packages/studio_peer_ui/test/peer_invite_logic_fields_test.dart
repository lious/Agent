import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_peer_ui/peer_invite_fields.dart';

void main() {
  testWidgets('invite logic fields expose fingerprint passcode and qr capacity',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PeerInviteLogicFields(
            fingerprint: 'abc123',
            passcode: '123456',
            qrFitsSingle: true,
            hostAddressKnown: true,
            qrPayloadPreview: '{"endpoint":"https://127.0.0.1/x"}',
            onPasscodeChanged: (_) {},
          ),
        ),
      ),
    );
    expect(find.byKey(const Key('peer-invite-fingerprint')), findsOneWidget);
    expect(find.byKey(const Key('peer-invite-passcode')), findsOneWidget);
    expect(find.byKey(const Key('peer-invite-qr-capacity')), findsOneWidget);
    expect(find.textContaining('完整证书指纹'), findsOneWidget);
    expect(find.textContaining('数字口令'), findsOneWidget);
  });
}
