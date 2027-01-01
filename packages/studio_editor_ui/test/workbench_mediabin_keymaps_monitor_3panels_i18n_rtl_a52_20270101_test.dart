import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/desktop_interaction.dart';
import 'package:studio_editor_ui/media_bin_panel.dart';
import 'package:studio_editor_ui/professional_keymaps.dart';
import 'package:studio_editor_ui/professional_workbench_controller.dart';
import 'package:studio_editor_ui/program_compositor_monitor.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_locale.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';
import 'package:studio_media_cache/studio_media_cache.dart' show ProxyMode;

final RegExp _cjkRe = RegExp(r'[\u4e00-\u9fff]');

List<String> _collectTexts(WidgetTester tester) {
  final out = <String>[];
  for (final e in find.byType(Text).evaluate()) {
    final w = e.widget as Text;
    final data = w.data;
    if (data != null && data.isNotEmpty) out.add(data);
  }
  return out;
}

Widget _wrap({
  required Widget child,
  WorkbenchLocaleStore? localeStore,
  EditingBayThemeController? themeController,
}) {
  final effectiveTheme =
      themeController ??
      EditingBayThemeController(
        initial: const EditingBayThemePreferences(
          skinMode: EditingBaySkinMode.darkPro,
          accentPreset: EditingBayAccentPreset.iceBlue,
        ),
      );
  Widget inner = EditingBayTheme(
    child: SingleChildScrollView(child: child),
  );
  if (localeStore != null) {
    inner = WorkbenchLocaleScope(
      store: localeStore,
      child: AnimatedBuilder(
        animation: localeStore,
        builder: (context, _) => Directionality(
          textDirection: localeStore.chromeDirection,
          child: EditingBayTheme(
            child: SingleChildScrollView(child: child),
          ),
        ),
      ),
    );
  }
  return MaterialApp(
    theme: effectiveTheme.themeData,
    home: Scaffold(body: inner),
  );
}

Widget _buildThreePanels({
  required DesktopWorkbenchSession session,
  required ProfessionalWorkbenchController proController,
}) {
  return Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SizedBox(
        height: 280,
        child: MediaBinPanel(session: session),
      ),
      ProgramCompositorMonitor(
        session: session,
        height: 160,
      ),
      ProfessionalKeymapsInlinePanel(
        controller: proController,
        platform: DesktopInteractionPlatform.linux,
      ),
    ],
  );
}

void main() {
  group(
    'Slice A52: MediaBin / ProfessionalKeymaps / ProgramCompositorMonitor 5-Locale + RTL',
    () {
      testWidgets(
        'T1: without WorkbenchLocaleScope defaults to zh-CN legacy copy & preserves public Keys',
        (tester) async {
          final session = DesktopWorkbenchSession();
          final pro = ProfessionalWorkbenchController(session);
          await tester.pumpWidget(
            _wrap(
              child: _buildThreePanels(session: session, proController: pro),
            ),
          );
          await tester.pumpAndSettle();

          expect(find.byKey(MediaBinPanel.panelKey), findsOneWidget);
          expect(find.byKey(const Key('program-compositor-frame')), findsOneWidget);
          expect(find.byKey(const Key('program-compositor-status')), findsOneWidget);
          expect(find.byKey(const Key('pro-keymap-inline-panel')), findsOneWidget);
          expect(find.byKey(const Key('pro-keymap-presets')), findsOneWidget);

          expect(proxyLabel(ProxyMode.original), '原片');
          expect(proxyLabel(ProxyMode.half), '1/2 代理');
          expect(proxyLabel(ProxyMode.quarter), '1/4 代理');
          expect(find.text('快捷键方案'), findsOneWidget);
          expect(find.textContaining('节目合成器未接 native CPU'), findsOneWidget);
        },
      );

      testWidgets(
        'T2: 5-locale bidirectional hot switch updates all 3 panels & live monitor/keymap status with zero CJK in en/es/ar',
        (tester) async {
          final store = WorkbenchLocaleStore(initial: StudioUiLocale.zhHans);
          final session = DesktopWorkbenchSession();
          final pro = ProfessionalWorkbenchController(session);

          await tester.pumpWidget(
            _wrap(
              localeStore: store,
              child: _buildThreePanels(session: session, proController: pro),
            ),
          );
          await tester.pumpAndSettle();

          // Open first action editor and trigger an invalid reserved key error (F12)
          final editButtons = find.byWidgetPredicate(
            (w) =>
                w.key is ValueKey<String> &&
                (w.key! as ValueKey<String>).value.startsWith('pro-keymap-edit-'),
          );
          expect(editButtons, findsWidgets);
          await tester.ensureVisible(editButtons.first);
          await tester.tap(editButtons.first);
          await tester.pumpAndSettle();

          await tester.ensureVisible(find.byKey(const Key('pro-keymap-mod-primary')));
          await tester.tap(find.byKey(const Key('pro-keymap-mod-primary')));
          await tester.pumpAndSettle();
          final keyDropdown = tester.widget<DropdownButton<String>>(
            find.byKey(const Key('pro-keymap-key-select')),
          );
          keyDropdown.onChanged?.call('Q');
          await tester.pumpAndSettle();
          await tester.ensureVisible(find.byKey(const Key('pro-keymap-apply')));
          await tester.tap(find.byKey(const Key('pro-keymap-apply')));
          await tester.pumpAndSettle();
          expect(find.byKey(const Key('pro-keymap-edit-error')), findsOneWidget);

          for (final locale in const [
            StudioUiLocale.en,
            StudioUiLocale.ja,
            StudioUiLocale.es,
            StudioUiLocale.ar,
            StudioUiLocale.zhHans,
          ]) {
            store.selectLocale(locale);
            await tester.pumpAndSettle();

            final texts = _collectTexts(tester);
            if (locale == StudioUiLocale.en ||
                locale == StudioUiLocale.es ||
                locale == StudioUiLocale.ar) {
              final cjkHits = texts.where(_cjkRe.hasMatch).toList();
              expect(
                cjkHits,
                isEmpty,
                reason: 'Zero CJK allowed in ${locale.name}, found: $cjkHits',
              );
            }
            if (locale == StudioUiLocale.en) {
              expect(find.text('Keymap Presets'), findsOneWidget);
              expect(
                find.byKey(const Key('pro-keymap-edit-error')),
                findsOneWidget,
              );
              final errText =
                  (tester.widget(find.byKey(const Key('pro-keymap-edit-error')))
                          as Text)
                      .data!;
              expect(_cjkRe.hasMatch(errText), isFalse);
              expect(errText, contains('Q'));
            }
          }
        },
      );

      testWidgets(
        'T3: Arabic RTL flips outer directionality while 3 permanent pure-technical LTR guards stay LTR',
        (tester) async {
          final store = WorkbenchLocaleStore(initial: StudioUiLocale.ar);
          final session = DesktopWorkbenchSession();
          final pro = ProfessionalWorkbenchController(session);

          await tester.pumpWidget(
            _wrap(
              localeStore: store,
              child: _buildThreePanels(session: session, proController: pro),
            ),
          );
          await tester.pumpAndSettle();

          final outerDir = Directionality.of(
            tester.element(find.byKey(MediaBinPanel.panelKey)),
          );
          expect(outerDir, TextDirection.rtl);

          for (final keyName in const [
            'a52_media_bin_technical_ltr',
            'a52_program_monitor_technical_ltr',
            'a52_professional_keymaps_technical_ltr',
          ]) {
            final finder = find.byKey(Key(keyName));
            expect(finder, findsOneWidget, reason: 'Missing LTR guard $keyName');
            final dirWidget = tester.widget<Directionality>(finder);
            expect(dirWidget.textDirection, TextDirection.ltr);
            final childTexts = find
                .descendant(of: finder, matching: find.byType(Text))
                .evaluate()
                .map((e) => (e.widget as Text).data ?? '')
                .toList();
            expect(childTexts, isNotEmpty);
            for (final t in childTexts) {
              expect(_cjkRe.hasMatch(t), isFalse);
              expect(RegExp(r'[\u0600-\u06FF]').hasMatch(t), isFalse);
            }
          }
        },
      );

      testWidgets(
        'T4: Arabic RTL x lightStudio & highContrastLight across 3 viewports render zero overflow',
        (tester) async {
          for (final skin in const [
            EditingBaySkinMode.lightStudio,
            EditingBaySkinMode.highContrastLight,
          ]) {
            for (final size in const [
              Size(390, 844),
              Size(768, 900),
              Size(1280, 900),
            ]) {
              tester.view.physicalSize = size;
              tester.view.devicePixelRatio = 1.0;
              addTearDown(tester.view.resetPhysicalSize);
              addTearDown(tester.view.resetDevicePixelRatio);

              final store = WorkbenchLocaleStore(initial: StudioUiLocale.ar);
              final tc = EditingBayThemeController(
                initial: EditingBayThemePreferences(
                  skinMode: skin,
                  accentPreset: EditingBayAccentPreset.iceBlue,
                ),
              );
              final session = DesktopWorkbenchSession();
              final pro = ProfessionalWorkbenchController(session);

              await tester.pumpWidget(
                _wrap(
                  localeStore: store,
                  themeController: tc,
                  child: _buildThreePanels(
                    session: session,
                    proController: pro,
                  ),
                ),
              );
              await tester.pumpAndSettle();
              expect(tester.takeException(), isNull);
            }
          }
        },
      );

      test(
        'T5: zero non-comment hardcoded Chinese remains in all 3 A52 target source files',
        () {
          for (final rel in const [
            'lib/media_bin_panel.dart',
            'lib/program_compositor_monitor.dart',
            'lib/professional_keymaps.dart',
          ]) {
            final file = File(rel);
            expect(file.existsSync(), isTrue, reason: 'Missing $rel');
            final hits = <String>[];
            final lines = file.readAsLinesSync();
            for (var i = 0; i < lines.length; i++) {
              final s = lines[i].trim();
              if (s.isEmpty ||
                  s.startsWith('//') ||
                  s.startsWith('///') ||
                  s.startsWith('/*') ||
                  s.startsWith('*')) {
                continue;
              }
              if (_cjkRe.hasMatch(s)) {
                hits.add('L${i + 1}: $s');
              }
            }
            expect(
              hits,
              isEmpty,
              reason: '$rel still has non-comment CJK:\n${hits.join('\n')}',
            );
          }
        },
      );

      test(
        'T6: Web-safe, commercial redlines & zero runtimeType.toString across all 4 A52 source files',
        () {
          final forbiddenCommon = <String>[
            'dart:io',
            'dart:ffi',
            'dart:isolate',
            'dart:html',
            'package:flutter/material.dart',
            'package:studio_editor_ui/studio_editor_ui.dart',
            'package:studio_sdk/studio_sdk.dart',
            'runtimeType.toString()',
            '剪映式',
          ];
          for (final rel in const [
            'lib/workbench_mediabin_keymaps_monitor_3panels_i18n.dart',
            'lib/media_bin_panel.dart',
            'lib/program_compositor_monitor.dart',
            'lib/professional_keymaps.dart',
          ]) {
            final file = File(rel);
            expect(file.existsSync(), isTrue, reason: 'Missing $rel');
            final nonComment = file
                .readAsLinesSync()
                .where((l) {
                  final s = l.trim();
                  return s.isNotEmpty &&
                      !s.startsWith('//') &&
                      !s.startsWith('///') &&
                      !s.startsWith('/*') &&
                      !s.startsWith('*');
                })
                .join('\n');
            for (final token in forbiddenCommon) {
              expect(
                nonComment.contains(token),
                isFalse,
                reason: '$rel contains forbidden token: $token',
              );
            }
          }
        },
      );
    },
  );
}
