import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_editor_ui/play_presentation_host.dart';
import 'package:studio_play/studio_play.dart';

void main() {
  test('explicit register maps paired device and pairing alone does not', () {
    final session = PlaySession.crew(
      id: 'crew-1',
      namespace: Namespace('studio', 'local', 'play'),
      hostPersonId: 'host',
      hostDeviceId: 'host-device',
    );
    session.addPerson(id: 'gm', label: 'GM');
    final controller = PlayPresentationController(
      session: session,
      kind: PlayPresentationKind.crew,
    );
    addTearDown(controller.dispose);
    expect(session.scopesForRegisteredDevice('peer-device'), isNull);

    controller.registerPairedPeerAsPlayDevice(
      deviceId: 'peer-device',
      personId: 'gm',
    );
    expect(session.scopesForRegisteredDevice('peer-device'), isNotNull);
  });

  testWidgets('register button disabled without paired device id', (tester) async {
    final controller = PlayPresentationController(kind: PlayPresentationKind.crew);
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: PlayPresentationHostPage(
          controller: controller,
          onBack: () {},
        ),
      ),
    );

    expect(find.byKey(const Key('play-host-register-paired-device')), findsOneWidget);
    final button = tester.widget<OutlinedButton>(
      find.byKey(const Key('play-host-register-paired-device-button')),
    );
    expect(button.onPressed, isNull);
    expect(find.textContaining('未登记时机密玩法不推送'), findsOneWidget);
  });
}
