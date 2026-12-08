import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studio_editor_ui/creation_drafts.dart';
import 'package:studio_editor_ui/device_pairing_panel.dart';
import 'package:studio_editor_ui/shell_panel_host.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';

void main() {
  test('linux and macOS profiles enable cross-device handoff', () {
    expect(
      StudioPlatformUxProfile.forKind(StudioPlatformUxKind.linuxDesktop)
          .showCrossDeviceHandoff,
      isTrue,
    );
    expect(
      StudioPlatformUxProfile.forKind(StudioPlatformUxKind.macOSDesktop)
          .showCrossDeviceHandoff,
      isTrue,
    );
    expect(
      StudioPlatformUxProfile.forKind(StudioPlatformUxKind.webDesktop)
          .showCrossDeviceHandoff,
      isTrue,
    );
  });

  testWidgets('desktop shell exposes home play entries and routes to host',
      (tester) async {
    await tester.pumpWidget(
      StudioDesktopShellApp(
        kindOverride: StudioPlatformUxKind.linuxDesktop,
        drafts: CreationDraftsController(seed: const []),
        initialWidth: 1280,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('creation-hub-handoff')), findsOneWidget);
    expect(find.byKey(const Key('creation-hub-crew-play')), findsOneWidget);
    expect(find.byKey(const Key('creation-hub-mystery-play')), findsOneWidget);

    await tester.tap(find.byKey(const Key('creation-hub-crew-play')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('play-crew-host')), findsOneWidget);
    expect(find.byKey(const Key('play-host-persistence')), findsOneWidget);
    expect(find.textContaining('尚未持久'), findsOneWidget);

    await tester.tap(find.byKey(const Key('play-host-back')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('creation-hub-mystery-play')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('play-mystery-host')), findsOneWidget);
  });

  testWidgets('handoff opens settings device pairing entry', (tester) async {
    await tester.pumpWidget(
      StudioDesktopShellApp(
        kindOverride: StudioPlatformUxKind.linuxDesktop,
        drafts: CreationDraftsController(seed: const []),
        initialWidth: 1280,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('creation-hub-handoff')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('settings-capability-center')), findsOneWidget);
    expect(find.byKey(const Key('settings-entry-devicePairing')), findsOneWidget);
  });

  test('settings device pairing entry builds panel', () {
    final controllers = ShellPanelControllers(pairingIsWeb: true);
    final panel = controllers.buildPanel(StudioFeatureEntry.devicePairing);
    expect(panel, isA<DevicePairingPanel>());
  });

  test('shell collab defaults mark memory port until rebound', () {
    final controllers = ShellPanelControllers();
    expect(controllers.usesMemoryCollabPort, isTrue);
  });
}
