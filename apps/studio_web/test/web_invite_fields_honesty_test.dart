import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_peer_ui/peer_invite_fields.dart';

void main() {
  testWidgets('web invite fields stay visible but lookup blocked', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PeerInviteLogicFields(
            fingerprint: 'web-fp',
            passcode: '',
            qrFitsSingle: false,
            hostAddressKnown: false,
            fingerprintConfirmed: false,
            lookupEnabled: false,
            lookupBlockedReason: 'Web：口令取回/跨设备订阅未接通；字段可展示，查询保持禁用。',
            onPasscodeChanged: (_) {},
          ),
        ),
      ),
    );
    expect(find.byKey(const Key('peer-invite-fingerprint')), findsOneWidget);
    expect(find.byKey(const Key('peer-invite-passcode-lookup')), findsOneWidget);
    expect(find.byKey(const Key('peer-invite-lookup-blocked')), findsOneWidget);
    await tester.tap(find.byKey(const Key('peer-invite-passcode-lookup')));
    await tester.pump();
  });
}
