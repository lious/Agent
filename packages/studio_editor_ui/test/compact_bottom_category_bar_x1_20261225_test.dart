import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/compact_workbench_drawer.dart';
import 'package:studio_editor_ui/creation_drafts.dart';
import 'package:studio_editor_ui/desktop_workbench_shell.dart';
import 'package:studio_editor_ui/shell_panel_host.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_session.dart';

Widget _wrapShell({
  required Size size,
  required DesktopWorkbenchSession session,
  required CreationDraftsController drafts,
  required ShellPanelControllers controllers,
  required StudioPlatformUxProfile profile,
  VoidCallback? onOpenSettings,
}) {
  return MaterialApp(
    theme: EditingBayTokens.themeData(),
    home: MediaQuery(
      data: MediaQueryData(size: size),
      child: Scaffold(
        body: SizedBox(
          width: size.width,
          height: size.height,
          child: DesktopWorkbenchShell(
            session: session,
            drafts: drafts,
            profile: profile,
            controllers: controllers,
            onBackToHub: () {},
            onOpenSettings: onOpenSettings ?? () {},
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets(
    'X1-T1: portrait 390x844 mounts 6 CapCut categories plus inspector/export/settings with >=48x48dp targets and zero overflow',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final session = DesktopWorkbenchSession();
      final drafts = CreationDraftsController();
      final controllers = ShellPanelControllers();
      addTearDown(controllers.dispose);

      await tester.pumpWidget(
        _wrapShell(
          size: const Size(390, 844),
          session: session,
          drafts: drafts,
          controllers: controllers,
          profile: StudioPlatformUxProfile.resolve(
            kindOverride: StudioPlatformUxKind.mobileCompact,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(CompactWorkbenchBottomBar), findsOneWidget);
      final scrollFinder = find.byKey(
        const Key('compact-bottom-category-scroll'),
      );
      expect(scrollFinder, findsOneWidget);

      final allKeys = <Key>[
        for (final cat in CompactBottomCategory.values) Key(cat.keyName),
        const Key('compact-bottom-inspector-drawer-btn'),
        const Key('compact-bottom-export-btn'),
        const Key('compact-bottom-settings-btn'),
      ];
      expect(CompactBottomCategory.values.length, 6);

      for (final key in allKeys) {
        final finder = find.byKey(key);
        expect(finder, findsOneWidget, reason: 'missing $key');
        await tester.ensureVisible(finder);
        await tester.pumpAndSettle();
        final sz = tester.getSize(finder);
        expect(
          sz.width,
          greaterThanOrEqualTo(48.0),
          reason: '$key width ${sz.width} < 48',
        );
        expect(
          sz.height,
          greaterThanOrEqualTo(48.0),
          reason: '$key height ${sz.height} < 48',
        );
      }

      expect(find.byType(AlertDialog), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'X1-T2: tapping CapCut categories opens inline drawer with synced title/inspectorTab, switches in place, and re-tapping collapses',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final session = DesktopWorkbenchSession();
      final drafts = CreationDraftsController();
      final controllers = ShellPanelControllers();
      addTearDown(controllers.dispose);

      await tester.pumpWidget(
        _wrapShell(
          size: const Size(390, 844),
          session: session,
          drafts: drafts,
          controllers: controllers,
          profile: StudioPlatformUxProfile.resolve(
            kindOverride: StudioPlatformUxKind.mobileCompact,
          ),
        ),
      );
      await tester.pumpAndSettle();

      const expectedTabs = <CompactBottomCategory, String>{
        CompactBottomCategory.edit: '',
        CompactBottomCategory.audio: '混音',
        CompactBottomCategory.text: '动态字幕',
        CompactBottomCategory.sticker: '品牌',
        CompactBottomCategory.effects: '调色',
        CompactBottomCategory.transitions: '动效',
      };

      for (final entry in expectedTabs.entries) {
        final btn = find.byKey(Key(entry.key.keyName));
        await tester.ensureVisible(btn);
        await tester.pumpAndSettle();
        await tester.tap(btn);
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('compact-inspector-drawer')),
          findsOneWidget,
        );
        expect(
          find.text('检查器 · ${entry.key.label}'),
          findsOneWidget,
          reason: 'drawer title for ${entry.key.label}',
        );
        expect(session.professional.inspectorTab, entry.value);
      }

      // Re-tap currently active category (transitions) -> collapses drawer.
      final activeBtn = find.byKey(
        Key(CompactBottomCategory.transitions.keyName),
      );
      await tester.ensureVisible(activeBtn);
      await tester.pumpAndSettle();
      await tester.tap(activeBtn);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('compact-inspector-drawer')), findsNothing);
      expect(find.byType(AlertDialog), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'X1-T3: landscape 844x390 mounts compact single-row bottom category bar, opens/switches/closes drawer with >=48dp targets and zero overflow',
    (tester) async {
      tester.view.physicalSize = const Size(844, 390);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final session = DesktopWorkbenchSession();
      final drafts = CreationDraftsController();
      final controllers = ShellPanelControllers();
      addTearDown(controllers.dispose);

      await tester.pumpWidget(
        _wrapShell(
          size: const Size(844, 390),
          session: session,
          drafts: drafts,
          controllers: controllers,
          profile: StudioPlatformUxProfile.resolve(
            kindOverride: StudioPlatformUxKind.mobileCompact,
          ),
        ),
      );
      await tester.pumpAndSettle();

      final barFinder = find.byKey(const Key('compact-workbench-bottom-bar'));
      expect(barFinder, findsOneWidget);
      // Landscape uses single-row compact height (<= 60dp) to preserve preview space.
      expect(tester.getSize(barFinder).height, lessThanOrEqualTo(60.0));

      for (final key in <Key>[
        for (final cat in CompactBottomCategory.values) Key(cat.keyName),
        const Key('compact-bottom-inspector-drawer-btn'),
        const Key('compact-bottom-export-btn'),
        const Key('compact-bottom-settings-btn'),
      ]) {
        final finder = find.byKey(key);
        expect(finder, findsOneWidget);
        await tester.ensureVisible(finder);
        await tester.pumpAndSettle();
        final sz = tester.getSize(finder);
        expect(sz.width, greaterThanOrEqualTo(48.0));
        expect(sz.height, greaterThanOrEqualTo(48.0));
      }

      // Open Audio category drawer in landscape and verify clamped height & zero overflow.
      await tester.tap(find.byKey(Key(CompactBottomCategory.audio.keyName)));
      await tester.pumpAndSettle();
      final drawerFinder = find.byKey(const Key('compact-inspector-drawer'));
      expect(drawerFinder, findsOneWidget);
      final drawerHeight = tester.getSize(drawerFinder).height;
      expect(drawerHeight, greaterThanOrEqualTo(160.0));
      expect(drawerHeight, lessThanOrEqualTo(260.0));
      expect(session.professional.inspectorTab, '混音');

      // Switch to Text category in landscape.
      await tester.tap(find.byKey(Key(CompactBottomCategory.text.keyName)));
      await tester.pumpAndSettle();
      expect(session.professional.inspectorTab, '动态字幕');

      // Close drawer via close button.
      await tester.tap(
        find.byKey(const Key('compact-inspector-drawer-close')),
      );
      await tester.pumpAndSettle();
      expect(drawerFinder, findsNothing);
      expect(find.byType(AlertDialog), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  test(
    'X1-T4: static UI redline guard on compact_workbench_drawer.dart (Web-safe, zero Material/dialogs/hardcoded colors/DateTime.now/Timer)',
    () {
      final src = File('lib/compact_workbench_drawer.dart').readAsStringSync();
      final forbidden = <String, RegExp>{
        'dart:io': RegExp(r'dart:io'),
        'dart:ffi': RegExp(r'dart:ffi'),
        'dart:isolate': RegExp(r'dart:isolate'),
        'dart:html': RegExp(r'dart:html'),
        'flutter/material.dart': RegExp(r'package:flutter/material\.dart'),
        'studio_sdk.dart': RegExp(r'package:studio_sdk/studio_sdk\.dart'),
        'showDialog': RegExp(r'\bshowDialog\b'),
        'AlertDialog': RegExp(r'\bAlertDialog\b'),
        'showModalBottomSheet': RegExp(r'\bshowModalBottomSheet\b'),
        'Color(0x': RegExp(r'Color\(0x'),
        'DateTime.now': RegExp(r'DateTime\.now'),
        'Timer.': RegExp(r'\bTimer\.'),
        'art_reachability_surfaces': RegExp(r'art_reachability_surfaces'),
        'professional_workbench_panels': RegExp(
          r'professional_workbench_panels',
        ),
      };
      for (final entry in forbidden.entries) {
        expect(
          entry.value.hasMatch(src),
          isFalse,
          reason: 'Forbidden token ${entry.key} found in compact_workbench_drawer.dart',
        );
      }
    },
  );
}
