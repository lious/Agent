import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/closed_items_entry_shell.dart';
import 'package:studio_editor_ui/desktop_interaction.dart' as ix;
import 'package:studio_editor_ui/phase7_model_runtime_settings.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/web_responsive_status_banner.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_model_runtime/studio_model_runtime.dart' as runtime;

Widget _wrap(Widget child, {double width = 1280, double height = 800}) {
  return MaterialApp(
    theme: EditingBayTokens.themeData(),
    home: Scaffold(
      body: SizedBox(width: width, height: height, child: child),
    ),
  );
}

void main() {
  test(
    'T1: TargetPlatform.windows resolves to StudioPlatformUxKind.windowsDesktop and maps cleanly across all 3 switches',
    () {
      final profile = StudioPlatformUxProfile.resolve(
        targetPlatform: TargetPlatform.windows,
        isWeb: false,
        width: 1280,
      );
      expect(profile.kind, equals(StudioPlatformUxKind.windowsDesktop));
      expect(
        profile.interactionPlatform,
        equals(ix.DesktopInteractionPlatform.windows),
      );
      expect(profile.usesMetaModifier, isFalse);
      expect(profile.primaryModifierLabel, equals('Ctrl'));
      expect(profile.windowControlsOnTrailingEdge, isTrue);
      expect(profile.isWebHost, isFalse);
      expect(profile.showWebBrowserDraftBanner, isFalse);
      expect(profile.showLocalDraftDirectory, isTrue);
      expect(profile.showLocalModelAndHardwareCapabilities, isTrue);
      expect(profile.platformDisplayLabel, equals('Windows 桌面'));

      // Verify macOS keeps leading window controls & Meta modifier.
      final macProfile = StudioPlatformUxProfile.resolve(
        targetPlatform: TargetPlatform.macOS,
        isWeb: false,
        width: 1280,
      );
      expect(macProfile.kind, equals(StudioPlatformUxKind.macOSDesktop));
      expect(macProfile.usesMetaModifier, isTrue);
      expect(macProfile.windowControlsOnTrailingEdge, isFalse);

      // Verify phase7_model_runtime_settings & closed_items_entry_shell switches.
      expect(
        studioPlatformForUx(StudioPlatformUxKind.windowsDesktop),
        equals(runtime.StudioPlatform.windows),
      );
      expect(
        ClosedItemsPlatformX.fromUx(StudioPlatformUxKind.windowsDesktop),
        equals(ClosedItemsPlatform.windows),
      );
      expect(
        ClosedItemsPlatformX.fromProfile(profile),
        equals(ClosedItemsPlatform.windows),
      );
    },
  );

  testWidgets(
    'T2: Web wide/narrow/compact viewports preserve IndexedDB banner and render inline expandable WebResponsiveStatusBanner >=48dp with zero overflow',
    (tester) async {
      final webWide = StudioPlatformUxProfile.resolve(
        targetPlatform: TargetPlatform.linux,
        isWeb: true,
        width: 1280,
      );
      expect(webWide.kind, equals(StudioPlatformUxKind.webDesktop));
      expect(webWide.isWebHost, isTrue);
      expect(webWide.showWebBrowserDraftBanner, isTrue);
      expect(webWide.draftStorageLabel, equals('浏览器草稿（IndexedDB）'));

      final webCompact = StudioPlatformUxProfile.resolve(
        targetPlatform: TargetPlatform.linux,
        isWeb: true,
        width: 390,
      );
      expect(webCompact.kind, equals(StudioPlatformUxKind.mobileCompact));
      expect(webCompact.isWebHost, isTrue);
      expect(webCompact.showWebBrowserDraftBanner, isTrue);
      expect(webCompact.showBottomNavigation, isTrue);
      expect(webCompact.useLargeTouchCtas, isTrue);
      expect(webCompact.draftStorageLabel, equals('浏览器草稿（IndexedDB）'));
      expect(webCompact.platformDisplayLabel, equals('Web 紧凑视口'));

      addTearDown(tester.view.reset);
      for (final viewport in const [
        Size(390, 844),
        Size(800, 600),
        Size(1280, 800),
      ]) {
        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = viewport;
        final profile = StudioPlatformUxProfile.resolve(
          targetPlatform: TargetPlatform.linux,
          isWeb: true,
          width: viewport.width,
        );
        await tester.pumpWidget(
          _wrap(
            WebResponsiveStatusBanner(
              key: ValueKey('banner-${viewport.width.toInt()}'),
              profile: profile,
              viewportWidth: viewport.width,
            ),
            width: viewport.width,
            height: viewport.height,
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('web-responsive-status-banner')),
          findsOneWidget,
        );
        expect(find.textContaining('浏览器草稿（IndexedDB）'), findsOneWidget);

        final toggle = find.byKey(const Key('web-responsive-banner-toggle'));
        expect(toggle, findsOneWidget);
        final size = tester.getSize(toggle);
        expect(size.width, greaterThanOrEqualTo(48.0));
        expect(size.height, greaterThanOrEqualTo(48.0));

        await tester.tap(toggle);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('web-responsive-banner-details')),
          findsOneWidget,
        );
        expect(find.textContaining('未完成六端真机验收'), findsOneWidget);

        await tester.tap(toggle);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('web-responsive-banner-details')),
          findsNothing,
        );
        expect(tester.takeException(), isNull);
      }
    },
  );

  testWidgets(
    'T3: Desktop native profiles (macOS/Windows/Linux) render SizedBox.shrink for WebResponsiveStatusBanner',
    (tester) async {
      for (final kind in const [
        StudioPlatformUxKind.macOSDesktop,
        StudioPlatformUxKind.windowsDesktop,
        StudioPlatformUxKind.linuxDesktop,
      ]) {
        final profile = StudioPlatformUxProfile.forKind(kind);
        expect(profile.showWebBrowserDraftBanner, isFalse);
        await tester.pumpWidget(
          _wrap(
            WebResponsiveStatusBanner(profile: profile, viewportWidth: 1280),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('web-responsive-status-banner')),
          findsNothing,
        );
        expect(tester.takeException(), isNull);
      }
    },
  );
}
