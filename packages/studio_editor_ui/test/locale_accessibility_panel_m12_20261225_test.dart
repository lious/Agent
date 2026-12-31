import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studio_editor_ui/locale_accessibility_panel.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';

Widget _host(
  EditorLocaleA11yController controller, {
  double textScale = 1.0,
}) {
  return MediaQuery(
    data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
    child: MaterialApp(
      theme: EditingBayTokens.themeData(),
      home: EditingBayTheme(
        child: Scaffold(
          body: SingleChildScrollView(
            child: LocaleAccessibilityPanel(controller: controller),
          ),
        ),
      ),
    ),
  );
}

Future<void> _pumpViewport(
  WidgetTester tester,
  EditorLocaleA11yController controller, {
  Size size = const Size(1280, 800),
  double textScale = 1.0,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(_host(controller, textScale: textScale));
  await tester.tap(find.byKey(const Key('locale-accessibility-panel')));
  await tester.pumpAndSettle();
}

Color? _buttonBackground(WidgetTester tester, Key key) {
  final button = tester.widget<OutlinedButton>(find.byKey(key));
  return button.style?.backgroundColor?.resolve(const <WidgetState>{});
}

void main() {
  group('Slice M12: LocaleAccessibilityPanel dark hierarchy & >=48dp touch', () {
    testWidgets(
      'T1: all 11 interactive buttons meet >=48x48dp touch target minimum',
      (tester) async {
        final controller = EditorLocaleA11yController();
        addTearDown(controller.dispose);
        await _pumpViewport(tester, controller, size: const Size(1280, 1400));

        final buttonKeys = <Key>[
          for (final locale in StudioUiLocale.values)
            Key('i055-locale-${locale.bcp47}'),
          const Key('i055-rtl-preview'),
          for (final scale in A11yPreferences.textScaleStops)
            Key('i055-text-scale-$scale'),
          const Key('i055-play-pause'),
          const Key('i055-export-status'),
        ];
        expect(buttonKeys.length, 11);

        for (final key in buttonKeys) {
          final finder = find.byKey(key);
          expect(finder, findsOneWidget, reason: 'Missing button $key');
          final size = tester.getSize(finder);
          expect(
            size.width,
            greaterThanOrEqualTo(EditingBayTokens.minTouch),
            reason: '$key width ${size.width} < 48dp',
          );
          expect(
            size.height,
            greaterThanOrEqualTo(EditingBayTokens.minTouch),
            reason: '$key height ${size.height} < 48dp',
          );
        }
      },
    );

    testWidgets(
      'T2: active locale, text scale, RTL preview, and play state highlight with accent and update inline with zero dialogs',
      (tester) async {
        final controller = EditorLocaleA11yController();
        addTearDown(controller.dispose);
        await _pumpViewport(tester, controller, size: const Size(1280, 1400));

        expect(
          _buttonBackground(tester, const Key('i055-locale-en')),
          const Color(EditingBayTokens.accent),
        );
        expect(
          _buttonBackground(tester, const Key('i055-locale-zh-Hans')),
          const Color(EditingBayTokens.surfaceRaised),
        );
        expect(
          _buttonBackground(tester, const Key('i055-text-scale-1.0')),
          const Color(EditingBayTokens.accent),
        );
        expect(
          _buttonBackground(tester, const Key('i055-text-scale-1.5')),
          const Color(EditingBayTokens.surfaceRaised),
        );
        expect(
          _buttonBackground(tester, const Key('i055-rtl-preview')),
          const Color(EditingBayTokens.surfaceRaised),
        );
        expect(
          _buttonBackground(tester, const Key('i055-play-pause')),
          const Color(EditingBayTokens.surfaceRaised),
        );

        await tester.ensureVisible(find.byKey(const Key('i055-locale-zh-Hans')));
        await tester.tap(find.byKey(const Key('i055-locale-zh-Hans')));
        await tester.pump();
        expect(
          _buttonBackground(tester, const Key('i055-locale-zh-Hans')),
          const Color(EditingBayTokens.accent),
        );
        expect(
          _buttonBackground(tester, const Key('i055-locale-en')),
          const Color(EditingBayTokens.surfaceRaised),
        );

        await tester.ensureVisible(find.byKey(const Key('i055-text-scale-1.5')));
        await tester.tap(find.byKey(const Key('i055-text-scale-1.5')));
        await tester.pump();
        expect(
          _buttonBackground(tester, const Key('i055-text-scale-1.5')),
          const Color(EditingBayTokens.accent),
        );

        await tester.ensureVisible(find.byKey(const Key('i055-rtl-preview')));
        await tester.tap(find.byKey(const Key('i055-rtl-preview')));
        await tester.pump();
        expect(
          _buttonBackground(tester, const Key('i055-rtl-preview')),
          const Color(EditingBayTokens.accent),
        );

        await tester.ensureVisible(find.byKey(const Key('i055-play-pause')));
        await tester.tap(find.byKey(const Key('i055-play-pause')));
        await tester.pump();
        expect(
          _buttonBackground(tester, const Key('i055-play-pause')),
          const Color(EditingBayTokens.accent),
        );

        expect(find.byType(AlertDialog), findsNothing);
        expect(find.byType(Dialog), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'T3: I-055 honesty locks, themeOr contract, and live region remain intact',
      (tester) async {
        final controller = EditorLocaleA11yController();
        addTearDown(controller.dispose);
        final base = EditingBayTokens.themeData();
        expect(controller.themeOr(base).brightness, Brightness.dark);
        controller.setHighContrast(true);
        expect(
          controller.themeOr(base).colorScheme.primary,
          const Color(0xFF000000),
        );
        controller.setHighContrast(false);

        await _pumpViewport(tester, controller, size: const Size(1280, 1400));
        expect(find.byKey(const Key('i055-honesty-badge')), findsOneWidget);
        expect(controller.i055Claimed, isFalse);
        expect(controller.marketedLanguageQualityClaimed, isFalse);

        await tester.ensureVisible(find.byKey(const Key('i055-export-status')));
        await tester.tap(find.byKey(const Key('i055-export-status')));
        await tester.pump();
        expect(find.byKey(const Key('a11y-live-region')), findsOneWidget);
        expect(controller.liveAnnouncement, isNotNull);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'T4: three viewports (1280x800, 390x844, 844x390) with 1.5x/2.0x textScale and RTL render with zero overflow',
      (tester) async {
        const cases = <(Size, double)>[
          (Size(1280, 800), 1.0),
          (Size(390, 844), 1.5),
          (Size(390, 844), 2.0),
          (Size(844, 390), 1.5),
        ];

        for (final (viewport, scale) in cases) {
          final controller = EditorLocaleA11yController();
          addTearDown(controller.dispose);
          controller.selectLocale(StudioUiLocale.ar);

          tester.view.physicalSize = viewport;
          tester.view.devicePixelRatio = 1.0;
          await tester.pumpWidget(_host(controller, textScale: scale));
          await tester.tap(find.byKey(const Key('locale-accessibility-panel')));
          await tester.pumpAndSettle();

          expect(
            tester.takeException(),
            isNull,
            reason: 'Overflow or exception at $viewport scale=$scale',
          );
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump();
        }
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      },
    );

    test(
      'T5: static Web-safe and UI redline guard on locale_accessibility_panel.dart',
      () {
        final source = File(
          'lib/locale_accessibility_panel.dart',
        ).readAsStringSync();
        expect(source, isNot(contains("import 'dart:io'")));
        expect(source, isNot(contains('dart:ffi')));
        expect(source, isNot(contains('dart:isolate')));
        expect(source, isNot(contains('dart:html')));
        expect(source, isNot(contains('package:flutter/material.dart')));
        expect(source, isNot(contains('package:studio_sdk/studio_sdk.dart')));
        expect(source, isNot(contains('showDialog')));
        expect(source, isNot(contains('AlertDialog')));
        expect(source, isNot(contains('SimpleDialog')));
        expect(source, isNot(contains('showModalBottomSheet')));
        expect(source, isNot(contains('Timer.')));
        expect(source, isNot(contains('DateTime.now')));

        final panelStart = source.indexOf('class LocaleAccessibilityPanel');
        expect(panelStart, greaterThan(0));
        final panelSection = source.substring(panelStart);
        expect(panelSection, isNot(contains('Color(0x')));
        expect(panelSection, contains('EditingBayTokens.minTouch'));
        expect(panelSection, contains('EditingBayPalette.of(context)'));
      expect(panelSection, contains('palette.accent'));
        expect(panelSection, contains('runSpacing:'));
      },
    );
  });
}
