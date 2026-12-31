import 'dart:io';
import 'dart:ui' show Tristate;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/locale_accessibility_panel.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';

void main() {
  Widget wrapPanel(EditorLocaleA11yController controller) {
    return MaterialApp(
      theme: EditingBayTokens.themeData(),
      home: Scaffold(
        body: SingleChildScrollView(
          child: LocaleAccessibilityPanel(controller: controller),
        ),
      ),
    );
  }

  Future<void> expandPanel(WidgetTester tester) async {
    await tester.tap(find.byKey(LocaleAccessibilityPanel.panelKey));
    await tester.pumpAndSettle();
  }

  group('Slice M44: LocaleAccessibilityPanel CapCut dark & a11y polish', () {
    testWidgets(
      'T1: static public Keys, factories, antiAlias Material shell & 3 liveRegions',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final controller = EditorLocaleA11yController();
        addTearDown(controller.dispose);

        final semantics = tester.ensureSemantics();
        await tester.pumpWidget(wrapPanel(controller));
        await expandPanel(tester);

        expect(
          LocaleAccessibilityPanel.panelKey,
          const Key('locale-accessibility-panel'),
        );
        expect(
          LocaleAccessibilityPanel.shortcutScopeKey,
          const Key('a11y-shortcut-scope'),
        );
        expect(
          LocaleAccessibilityPanel.honestyBadgeKey,
          const Key('i055-honesty-badge'),
        );
        expect(
          LocaleAccessibilityPanel.rtlIndicatorKey,
          const Key('i055-rtl-indicator'),
        );
        expect(
          LocaleAccessibilityPanel.liveRegionKey,
          const Key('a11y-live-region'),
        );
        expect(
          LocaleAccessibilityPanel.rtlPreviewKey,
          const Key('i055-rtl-preview'),
        );
        expect(
          LocaleAccessibilityPanel.highContrastKey,
          const Key('i055-high-contrast'),
        );
        expect(
          LocaleAccessibilityPanel.reduceMotionKey,
          const Key('i055-reduce-motion'),
        );
        expect(
          LocaleAccessibilityPanel.playPauseKey,
          const Key('i055-play-pause'),
        );
        expect(
          LocaleAccessibilityPanel.exportStatusKey,
          const Key('i055-export-status'),
        );
        expect(
          LocaleAccessibilityPanel.shortcutCheatsheetKey,
          const Key('i055-shortcut-cheatsheet'),
        );
        expect(
          LocaleAccessibilityPanel.localeKeyFor(StudioUiLocale.zhHans),
          const Key('i055-locale-zh-Hans'),
        );
        expect(
          LocaleAccessibilityPanel.textScaleKeyFor(1.5),
          const Key('i055-text-scale-1.5'),
        );

        final panelMaterials = tester
            .widgetList<Material>(
              find.descendant(
                of: find.byType(LocaleAccessibilityPanel),
                matching: find.byType(Material),
              ),
            )
            .where((m) => m.clipBehavior == Clip.antiAlias);
        expect(panelMaterials, isNotEmpty);

        for (final key in const <Key>[
          LocaleAccessibilityPanel.honestyBadgeKey,
          LocaleAccessibilityPanel.rtlIndicatorKey,
          LocaleAccessibilityPanel.liveRegionKey,
        ]) {
          final finder = find.byKey(key);
          expect(finder, findsOneWidget);
          final data = tester.getSemantics(finder).getSemanticsData();
          expect(
            data.flagsCollection.isLiveRegion,
            isTrue,
            reason: 'Expected liveRegion=true on $key',
          );
        }

        semantics.dispose();
      },
    );

    testWidgets(
      'T2: locale, text-scale, toggle & transport buttons expose MergeSemantics, button/enabled/selected & >=48x48dp',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final controller = EditorLocaleA11yController();
        addTearDown(controller.dispose);

        final semantics = tester.ensureSemantics();
        await tester.pumpWidget(wrapPanel(controller));
        await expandPanel(tester);

        final zhFinder = find.byKey(
          LocaleAccessibilityPanel.localeKeyFor(StudioUiLocale.zhHans),
        );
        final rtlPreviewFinder = find.byKey(
          LocaleAccessibilityPanel.rtlPreviewKey,
        );
        final scaleFinder = find.byKey(
          LocaleAccessibilityPanel.textScaleKeyFor(1.5),
        );
        final playPauseFinder = find.byKey(
          LocaleAccessibilityPanel.playPauseKey,
        );
        final exportStatusFinder = find.byKey(
          LocaleAccessibilityPanel.exportStatusKey,
        );

        for (final finder in <Finder>[
          zhFinder,
          rtlPreviewFinder,
          scaleFinder,
          playPauseFinder,
          exportStatusFinder,
        ]) {
          expect(finder, findsOneWidget);
          expect(
            find.ancestor(of: finder, matching: find.byType(MergeSemantics)),
            findsAtLeastNWidgets(1),
          );
          final size = tester.getSize(finder);
          expect(size.width, greaterThanOrEqualTo(EditingBayTokens.minTouch));
          expect(size.height, greaterThanOrEqualTo(EditingBayTokens.minTouch));
          final data = tester.getSemantics(finder).getSemanticsData();
          expect(data.flagsCollection.isButton, isTrue);
          expect(data.flagsCollection.isEnabled, Tristate.isTrue);
        }

        expect(
          tester.getSemantics(zhFinder).getSemanticsData().flagsCollection.isSelected,
          Tristate.isFalse,
        );
        await tester.ensureVisible(zhFinder);
        await tester.tap(zhFinder);
        await tester.pump();

        expect(controller.locale, StudioUiLocale.zhHans);
        expect(
          tester.getSemantics(zhFinder).getSemanticsData().flagsCollection.isSelected,
          Tristate.isTrue,
        );

        semantics.dispose();
      },
    );

    test(
      'T3: 6 permanentHonestyLocks & zero-clock buildDeterministicLocaleA11ySummary idempotence',
      () {
        final controller = EditorLocaleA11yController();
        addTearDown(controller.dispose);

        expect(
          LocaleAccessibilityPanel.permanentHonestyLocks,
          equals(const <String>[
            'i055Claimed=false',
            'marketedLanguageQualityClaimed=false',
            'burnsCaptionsIntoFrame=false',
            'directRtcAvailable=false',
            'verifiedOnCloudLinuxOnly=true',
            'sixPlatformVerified=false',
          ]),
        );

        final first =
            LocaleAccessibilityPanel.buildDeterministicLocaleA11ySummary(
          controller,
        );
        final second =
            LocaleAccessibilityPanel.buildDeterministicLocaleA11ySummary(
          controller,
        );
        expect(first, equals(second));
        for (final lock in LocaleAccessibilityPanel.permanentHonestyLocks) {
          expect(first, contains(lock));
        }
        expect(first, contains(controller.locale.bcp47));
      },
    );

    testWidgets(
      'T4: three viewports (1280x800, 390x844, 844x390) zero overflow & zero modals',
      (tester) async {
        for (final size in const <Size>[
          Size(1280, 800),
          Size(390, 844),
          Size(844, 390),
        ]) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;

          final controller = EditorLocaleA11yController();
          await tester.pumpWidget(wrapPanel(controller));
          await expandPanel(tester);

          expect(tester.takeException(), isNull);
          expect(
            find.byKey(LocaleAccessibilityPanel.panelKey),
            findsOneWidget,
          );
          expect(find.byType(Dialog), findsNothing);
          expect(find.byType(AlertDialog), findsNothing);
          expect(find.byType(SimpleDialog), findsNothing);
          controller.dispose();
        }

        tester.view.reset();
      },
    );

    test(
      'T5: static Web-safe, 5-import limit, redline, Clip.antiAlias & 6 honesty locks guard',
      () {
        final file = File('lib/locale_accessibility_panel.dart');
        expect(file.existsSync(), isTrue);
        final src = file.readAsStringSync();
        final codeLines = src
            .split('\n')
            .where((line) => !line.trimLeft().startsWith('//'))
            .join('\n');

        final importLines = src
            .split('\n')
            .where((line) => line.trimLeft().startsWith('import '))
            .toList();
        expect(importLines.length, 5);

        final panelIdx = src.indexOf('class LocaleAccessibilityPanel');
        expect(panelIdx, greaterThan(0));
        final panelSection = src.substring(panelIdx);
        expect(panelSection.contains('Color(0x'), isFalse);

        for (final forbidden in const <String>[
          'dart:io',
          'dart:ffi',
          'dart:isolate',
          'dart:html',
          'package:flutter/material.dart',
          'package:studio_sdk/studio_sdk.dart',
          'DateTime.now',
          'Timer.',
          'showDialog',
          'AlertDialog',
          'SimpleDialog',
          'showModalBottomSheet',
        ]) {
          expect(
            codeLines.contains(forbidden),
            isFalse,
            reason: 'Forbidden token found in code: $forbidden',
          );
        }

        expect(codeLines.contains('Clip.antiAlias'), isTrue);
        expect(codeLines.contains('MergeSemantics'), isTrue);
        expect(codeLines.contains('liveRegion: true'), isTrue);
        expect(codeLines.contains('permanentHonestyLocks'), isTrue);
        expect(codeLines.contains('i055Claimed=false'), isTrue);
        expect(codeLines.contains('burnsCaptionsIntoFrame=false'), isTrue);
      },
    );
  });
}
