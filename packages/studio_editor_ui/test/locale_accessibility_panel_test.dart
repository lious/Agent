import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studio_editor_ui/locale_accessibility_panel.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';

Widget _host(
  EditorLocaleA11yController controller, {
  double textScale = 1.0,
}) {
  return MediaQuery(
    data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
    child: MaterialApp(
      theme: ThemeData(splashFactory: NoSplash.splashFactory),
      home: Scaffold(
        body: SingleChildScrollView(
          child: LocaleAccessibilityPanel(controller: controller),
        ),
      ),
    ),
  );
}

Future<void> _pump(
  WidgetTester tester,
  EditorLocaleA11yController controller, {
  double textScale = 1.0,
}) async {
  tester.view.physicalSize = const Size(800, 1600);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(_host(controller, textScale: textScale));
}

void main() {
  testWidgets('panel shows the planned i18n/a11y honesty badge', (tester) async {
    final controller = EditorLocaleA11yController();
    addTearDown(controller.dispose);
    await _pump(tester, controller);
    await tester.tap(find.byKey(const Key('locale-accessibility-panel')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('i055-honesty-badge')), findsOneWidget);
    expect(
      find.text('code-layer i18n/a11y / I-055 remains planned'),
      findsOneWidget,
    );
    expect(controller.i055Claimed, isFalse);
    expect(controller.marketedLanguageQualityClaimed, isFalse);
  });

  testWidgets('Arabic and RTL preview flip the panel Directionality', (
    tester,
  ) async {
    final controller = EditorLocaleA11yController();
    addTearDown(controller.dispose);
    await _pump(tester, controller);
    await tester.tap(find.byKey(const Key('locale-accessibility-panel')));
    await tester.pumpAndSettle();
    expect(controller.textDirection, TextDirection.ltr);
    await tester.ensureVisible(find.byKey(const Key('i055-locale-ar')));
    await tester.tap(find.byKey(const Key('i055-locale-ar')));
    await tester.pump();
    expect(controller.locale, StudioUiLocale.ar);
    expect(controller.textDirection, TextDirection.rtl);
    expect(find.text('تخطيط من اليمين إلى اليسار مفعّل'), findsOneWidget);
    final directionality = tester.widget<Directionality>(
      find
          .descendant(
            of: find.byType(LocaleAccessibilityPanel),
            matching: find.byType(Directionality),
          )
          .first,
    );
    expect(directionality.textDirection, TextDirection.rtl);
  });

  testWidgets('semantics and live region announce play/pause', (tester) async {
    final controller = EditorLocaleA11yController();
    addTearDown(controller.dispose);
    final handle = tester.ensureSemantics();
    await _pump(tester, controller);
    await tester.tap(find.byKey(const Key('locale-accessibility-panel')));
    await tester.pumpAndSettle();
    expect(
      find.bySemanticsLabel(RegExp('Language and accessibility')),
      findsWidgets,
    );
    await tester.ensureVisible(find.byKey(const Key('i055-play-pause')));
    await tester.tap(find.byKey(const Key('i055-play-pause')));
    await tester.pump();
    expect(find.byKey(const Key('a11y-live-region')), findsOneWidget);
    expect(find.text('Playback started'), findsOneWidget);
    expect(controller.liveAnnouncement, 'Playback started');
    expect(
      tester.getSemantics(find.byKey(const Key('a11y-live-region'))).label,
      contains('Playback started'),
    );
    handle.dispose();
  });

  testWidgets('keyboard shortcuts trigger play/pause and locale cycling', (
    tester,
  ) async {
    final controller = EditorLocaleA11yController();
    addTearDown(controller.dispose);
    await _pump(tester, controller);
    await tester.tap(find.byKey(const Key('locale-accessibility-panel')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('a11y-shortcut-scope')));
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(controller.coordinator.playing, isTrue);
    expect(
      controller.coordinator.shortcuts.invoked,
      contains(EditorShortcut.playPause),
    );
    await tester.sendKeyDownEvent(LogicalKeyboardKey.control);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shift);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyL);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shift);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.control);
    await tester.pump();
    expect(controller.locale, StudioUiLocale.zhHans);
  });

  testWidgets('1.5x and 2.0x text scale do not overflow the panel', (
    tester,
  ) async {
    for (final scale in const [1.5, 2.0]) {
      final controller = EditorLocaleA11yController();
      addTearDown(controller.dispose);
      await _pump(tester, controller, textScale: scale);
      await tester.tap(find.byKey(const Key('locale-accessibility-panel')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('i055-honesty-badge')), findsOneWidget);
    }
  });
}
