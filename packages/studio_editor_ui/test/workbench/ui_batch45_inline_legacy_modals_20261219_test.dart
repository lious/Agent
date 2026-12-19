import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_media_cache/studio_media_cache.dart';
import 'package:studio_editor_ui/media_bin_panel.dart';
import 'package:studio_editor_ui/professional_keymaps.dart';
import 'package:studio_editor_ui/professional_workbench_panels.dart';
import 'package:studio_editor_ui/settings_capability_center.dart';
import 'package:studio_editor_ui/shell_panel_host.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_session.dart';

MediaBinEntry _sampleMedia(String path) => MediaBinEntry(
  source: MediaCacheSource(
    assetId: 'asset-$path',
    sourceHash: 'b' * 64,
    uri: path,
    durationUs: 1000000,
  ),
  name: path.split('/').last,
  type: MediaBinType.video,
);

void main() {
  group('UI Batch 45: inline legacy modals and 390x844 adaptation', () {
    testWidgets(
      'T1: caption export preview renders inline without AlertDialog on 390x844 with >=48dp close',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        session.professional.set('primaryText', '你好世界');

        await tester.pumpWidget(
          MaterialApp(
            home: EditingBayTheme(
              child: Scaffold(
                body: ProfessionalInspector(
                  controller: session.professional,
                  tab: '动态字幕',
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final srtBtn = find.byKey(const Key('pro-caption-export-srt'));
        await tester.ensureVisible(srtBtn);
        await tester.tap(srtBtn);
        await tester.pumpAndSettle();

        expect(find.byType(AlertDialog), findsNothing);
        expect(
          find.byKey(const Key('pro-caption-export-preview-inline')),
          findsOneWidget,
        );
        expect(find.textContaining('你好世界'), findsWidgets);

        final closeBtn = find.byKey(
          const Key('pro-caption-export-preview-close'),
        );
        expect(closeBtn, findsOneWidget);
        final closeSize = tester.getSize(closeBtn);
        expect(closeSize.width, greaterThanOrEqualTo(48));
        expect(closeSize.height, greaterThanOrEqualTo(48));

        await tester.tap(closeBtn);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('pro-caption-export-preview-inline')),
          findsNothing,
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'T2: MediaBinPanel path input renders inline without AlertDialog on 390x844 and preserves keys',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);

        await tester.pumpWidget(
          MaterialApp(
            home: EditingBayTheme(
              child: Scaffold(
                body: MediaBinPanel(
                  session: session,
                  probe: (uri) async => _sampleMedia(uri),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('media-bin-import')));
        await tester.pumpAndSettle();

        expect(find.byType(AlertDialog), findsNothing);
        expect(
          find.byKey(const Key('media-path-inline-card')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('media-path-field')), findsOneWidget);

        final confirmBtn = find.byKey(const Key('media-path-confirm'));
        final confirmSize = tester.getSize(confirmBtn);
        expect(confirmSize.width, greaterThanOrEqualTo(48));
        expect(confirmSize.height, greaterThanOrEqualTo(48));

        await tester.enterText(
          find.byKey(const Key('media-path-field')),
          '/clips/intro.mp4',
        );
        await tester.tap(confirmBtn);
        await tester.pumpAndSettle();

        expect(session.media, hasLength(1));
        expect(session.media.single.source.uri, '/clips/intro.mp4');
        expect(find.byKey(const Key('media-path-inline-card')), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'T3: SettingsCapabilityCenter & showSettingsCapabilityCenter adapt to 390x844 and embed keymaps inline',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        final profile = StudioPlatformUxProfile.forKind(
          StudioPlatformUxKind.linuxDesktop,
        );
        final controllers = ShellPanelControllers();

        await tester.pumpWidget(
          MaterialApp(
            home: EditingBayTheme(
              child: Scaffold(
                body: SettingsCapabilityCenter(
                  profile: profile,
                  controllers: controllers,
                  professional: session.professional,
                  onClose: () {},
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('settings-capability-center')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);

        final keymapBtn = find.byKey(const Key('pro-keymap-settings'));
        expect(keymapBtn, findsOneWidget);
        expect(tester.getSize(keymapBtn).height, greaterThanOrEqualTo(48));
        await tester.tap(keymapBtn);
        await tester.pumpAndSettle();

        expect(find.byType(AlertDialog), findsNothing);
        expect(
          find.byKey(const Key('pro-keymap-inline-panel')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('pro-keymap-presets')), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'T4: showSettingsCapabilityCenter and showProfessionalQueue adapt cleanly on 390x844 with zero overflow',
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        final profile = StudioPlatformUxProfile.forKind(
          StudioPlatformUxKind.linuxDesktop,
        );
        final controllers = ShellPanelControllers();

        await tester.pumpWidget(
          MaterialApp(
            home: EditingBayTheme(
              child: Scaffold(
                body: SingleChildScrollView(
                  child: Column(
                    children: [
                      ProfessionalKeymapsInlinePanel(
                        controller: session.professional,
                        platform: profile.interactionPlatform,
                      ),
                      Builder(
                        builder: (context) => ElevatedButton(
                          key: const Key('open-settings-dialog-btn'),
                          onPressed: () => showSettingsCapabilityCenter(
                            context: context,
                            profile: profile,
                            controllers: controllers,
                          ),
                          child: const Text('Settings'),
                        ),
                      ),
                      Builder(
                        builder: (context) => ElevatedButton(
                          key: const Key('open-queue-btn'),
                          onPressed: () => showProfessionalQueue(
                            context,
                            session.professional,
                          ),
                          child: const Text('Queue'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('pro-keymap-inline-panel')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);

        await tester.ensureVisible(find.byKey(const Key('open-settings-dialog-btn')));
        await tester.tap(find.byKey(const Key('open-settings-dialog-btn')));
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('settings-capability-center')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);

        await tester.tap(find.byKey(const Key('settings-close')));
        await tester.pumpAndSettle();

        await tester.ensureVisible(find.byKey(const Key('open-queue-btn')));
        await tester.tap(find.byKey(const Key('open-queue-btn')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('pro-queue-capability')), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
