import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_audio_dsp/studio_audio_dsp.dart';
import 'package:studio_editor_ui/audio_loudness_limiter_panel.dart';
import 'package:studio_editor_ui/creation_drafts.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';

Future<void> _pumpShell(
  WidgetTester tester, {
  StudioDesktopRoute route = StudioDesktopRoute.workbench,
  CreationDraftsController? drafts,
}) async {
  const size = Size(1400, 900);
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  await tester.binding.setSurfaceSize(size);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    StudioDesktopShellApp(
      kindOverride: StudioPlatformUxKind.linuxDesktop,
      initialRoute: route,
      initialWidth: size.width,
      drafts: drafts,
    ),
  );
  await tester.pump();
}

void main() {
  testWidgets(
    'inspector mixer tab embeds AudioLoudnessLimiterPanel with honest badge and keeps default export limiter off',
    (tester) async {
      await _pumpShell(tester, route: StudioDesktopRoute.workbench);

      await tester.tap(find.byKey(const Key('pro-tab-混音')));
      await tester.pump();

      expect(find.byKey(const Key('pro-inspector-混音')), findsOneWidget);
      final panelFinder = find.byKey(const Key('audio-loudness-limiter-panel'));
      expect(panelFinder, findsOneWidget);

      await tester.ensureVisible(panelFinder);
      await tester.tap(panelFinder);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('loudness-dsp-badge')), findsOneWidget);
      expect(
        find.text('code-layer DSP / V-024 and I-060 remain planned'),
        findsOneWidget,
      );

      final panel = tester.widget<AudioLoudnessLimiterPanel>(
        find.byType(AudioLoudnessLimiterPanel),
      );
      expect(panel.controller.defaultExportUsesLimiter, isFalse);
      expect(panel.controller.v024Claimed, isFalse);
      expect(panel.controller.i060Claimed, isFalse);
      expect(const OfficialLimiterAdvancedDspGate().isQualified, isFalse);
    },
  );

  testWidgets(
    'drawer audioLoudness and inspector mixer tab share the exact same EditorLoudnessMeterController instance',
    (tester) async {
      await _pumpShell(tester, route: StudioDesktopRoute.workbench);

      // Open drawer audioLoudness first.
      await tester.tap(
        find.byKey(const Key('workbench-drawer-tab-audioLoudness')),
      );
      await tester.pump();
      expect(find.byKey(const Key('audio-loudness-limiter-panel')), findsOneWidget);

      final drawerPanel = tester.widget<AudioLoudnessLimiterPanel>(
        find.byType(AudioLoudnessLimiterPanel),
      );
      final drawerController = drawerPanel.controller;

      // Expand panel in drawer and change ceiling + preset.
      await tester.tap(find.byKey(const Key('audio-loudness-limiter-panel')));
      await tester.pumpAndSettle();
      final ceilingBtn = find.byKey(const Key('loudness-ceiling--2.0'));
      await tester.ensureVisible(ceilingBtn);
      await tester.pumpAndSettle();
      await tester.tap(ceilingBtn);
      await tester.pump();
      expect(drawerController.ceilingDbTp, -2.0);

      // Switch to inspector mixer tab and verify same controller & synced state.
      await tester.tap(find.byKey(const Key('pro-tab-混音')));
      await tester.pump();
      final mixerPanel = tester.widget<AudioLoudnessLimiterPanel>(
        find.byType(AudioLoudnessLimiterPanel),
      );
      expect(identical(mixerPanel.controller, drawerController), isTrue);
      expect(mixerPanel.controller.ceilingDbTp, -2.0);

      // Change ceiling via controller in mixer context and switch back to drawer.
      mixerPanel.controller.setCeiling(-0.5);
      await tester.pump();
      await tester.tap(
        find.byKey(const Key('workbench-drawer-tab-audioLoudness')),
      );
      await tester.pump();
      final drawerPanelAfter = tester.widget<AudioLoudnessLimiterPanel>(
        find.byType(AudioLoudnessLimiterPanel),
      );
      expect(identical(drawerPanelAfter.controller, drawerController), isTrue);
      expect(drawerPanelAfter.controller.ceilingDbTp, -0.5);
    },
  );

  testWidgets(
    'creation-hub-tool-audio shortcut remains unchanged and reaches audioLoudness drawer',
    (tester) async {
      final drafts = CreationDraftsController(
        seed: const [],
        clock: () => DateTime(2026, 12, 17, 21),
      );
      addTearDown(drafts.dispose);
      await _pumpShell(
        tester,
        route: StudioDesktopRoute.hub,
        drafts: drafts,
      );

      await tester.tap(find.byKey(const Key('creation-hub-tool-audio')));
      await tester.pump();

      expect(find.byKey(const Key('desktop-workbench-shell')), findsOneWidget);
      expect(
        find.byKey(const Key('workbench-drawer-tab-audioLoudness')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('audio-loudness-limiter-panel')), findsOneWidget);
    },
  );
}
