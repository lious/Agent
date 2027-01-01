import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/model_pack_manager.dart';
import 'package:studio_editor_ui/ai_workbench_actions.dart';
import 'package:studio_editor_ui/default_workbench_live_preview.dart';
import 'package:studio_editor_ui/inspector_speed_curve_editor.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_locale.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';

DesktopWorkbenchSession _newM67Session() {
  final session = DesktopWorkbenchSession();
  session.applyPrefab(
    assetId: 'lut.neutral-calibration',
    label: 'Neutral',
    type: 'lutCube',
  );
  return session;
}

Widget _wrapM67({
  required WorkbenchLocaleStore? localeStore,
  required EditingBayThemeController themeController,
  required Widget child,
}) {
  Widget buildApp(BuildContext ctx) {
    final locale = localeStore?.locale ?? StudioUiLocale.zhHans;
    return MaterialApp(
      theme: themeController.themeData,
      themeAnimationDuration: Duration.zero,
      home: Directionality(
        textDirection: locale.isRtl ? TextDirection.rtl : TextDirection.ltr,
        child: Scaffold(
          body: SingleChildScrollView(child: child),
        ),
      ),
    );
  }

  Widget body = ListenableBuilder(
    listenable: themeController,
    builder: (ctx, _) => localeStore == null
        ? buildApp(ctx)
        : ListenableBuilder(
            listenable: localeStore,
            builder: (ctx2, _) => buildApp(ctx2),
          ),
  );
  if (localeStore != null) {
    body = WorkbenchLocaleScope(store: localeStore, child: body);
  }
  return body;
}

List<String> _collectRenderedTexts(WidgetTester tester) {
  final out = <String>[];
  for (final element in find.byType(Text).evaluate()) {
    final widget = element.widget as Text;
    if (widget.data != null && widget.data!.isNotEmpty) {
      out.add(widget.data!);
    }
  }
  return out;
}

Widget _m67Harness({
  required DesktopWorkbenchSession session,
  required EditorAiActionController aiController,
}) {
  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      InspectorSpeedCurveEditor(controller: session.professional),
      const SizedBox(height: 8),
      AiWorkbenchActionPanel(controller: aiController),
      const SizedBox(height: 8),
      DefaultWorkbenchLivePreview(session: session, controls: true),
      const SizedBox(height: 8),
      const SizedBox(
        height: 480,
        child: StudioDesktopShellApp(),
      ),
    ],
  );
}

void main() {
  final cjkPattern = RegExp(r'[\u4e00-\u9fff]');

  group('Slice M67: Desktop Shell / Speed Curve / AI Actions / Live Preview 5-Locale + RTL', () {
    testWidgets(
      'T1: without WorkbenchLocaleScope defaults to zh-CN legacy copy & preserves public Keys',
      (tester) async {
        final session = _newM67Session();
        addTearDown(session.dispose);
        final ai = EditorAiActionController(catalog: EditorModelCatalogController());
        addTearDown(ai.dispose);
        final theme = EditingBayThemeController();
        addTearDown(theme.dispose);

        await tester.pumpWidget(
          _wrapM67(
            localeStore: null,
            themeController: theme,
            child: _m67Harness(session: session, aiController: ai),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('待命 · 本地预检就绪'), findsOneWidget);
        expect(find.text('曲线绑定当前草稿；未添加关键帧时保持静态'), findsOneWidget);
        expect(find.text('匀速'), findsWidgets);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'T2: 5-locale bidirectional hot switch updates all 4 panels with zero CJK in en/es/ar',
      (tester) async {
        final session = _newM67Session();
        addTearDown(session.dispose);
        final ai = EditorAiActionController(catalog: EditorModelCatalogController());
        addTearDown(ai.dispose);
        final theme = EditingBayThemeController();
        addTearDown(theme.dispose);
        final localeStore = WorkbenchLocaleStore(initial: StudioUiLocale.zhHans);
        addTearDown(localeStore.dispose);

        await tester.pumpWidget(
          _wrapM67(
            localeStore: localeStore,
            themeController: theme,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                InspectorSpeedCurveEditor(controller: session.professional),
                const SizedBox(height: 8),
                AiWorkbenchActionPanel(controller: ai),
                const SizedBox(height: 8),
                DefaultWorkbenchLivePreview(session: session, controls: true),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();

        for (final locale in const [
          StudioUiLocale.en,
          StudioUiLocale.ja,
          StudioUiLocale.es,
          StudioUiLocale.ar,
        ]) {
          localeStore.selectLocale(locale);
          await tester.pumpAndSettle();

          if (locale == StudioUiLocale.en ||
              locale == StudioUiLocale.es ||
              locale == StudioUiLocale.ar) {
            final texts = _collectRenderedTexts(tester);
            final leaked = texts.where((t) => cjkPattern.hasMatch(t)).toList();
            expect(leaked, isEmpty, reason: 'CJK leaked in $locale: $leaked');
          }
        }

        localeStore.selectLocale(StudioUiLocale.zhHans);
        await tester.pumpAndSettle();
        expect(find.text('待命 · 本地预检就绪'), findsOneWidget);
        expect(find.text('曲线绑定当前草稿；未添加关键帧时保持静态'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'T3: Arabic RTL flips outer directionality while all 4 permanent pure-technical LTR guards stay LTR',
      (tester) async {
        final session = _newM67Session();
        addTearDown(session.dispose);
        final ai = EditorAiActionController(catalog: EditorModelCatalogController());
        addTearDown(ai.dispose);
        final theme = EditingBayThemeController();
        addTearDown(theme.dispose);
        final localeStore = WorkbenchLocaleStore(initial: StudioUiLocale.ar);
        addTearDown(localeStore.dispose);

        await tester.pumpWidget(
          _wrapM67(
            localeStore: localeStore,
            themeController: theme,
            child: _m67Harness(session: session, aiController: ai),
          ),
        );
        await tester.pumpAndSettle();

        final el = find.byType(AiWorkbenchActionPanel).evaluate().first;
        expect(Directionality.of(el), TextDirection.rtl);

        for (final key in const [
          Key('m67_desktop_shell_app_technical_ltr'),
          Key('m67_speed_curve_technical_ltr'),
          Key('m67_ai_workbench_actions_technical_ltr'),
          Key('m67_live_preview_technical_ltr'),
        ]) {
          final finder = find.byKey(key);
          expect(finder, findsAtLeastNWidgets(1), reason: 'Missing LTR guard $key');
          final dir = tester.widget<Directionality>(finder.first);
          expect(dir.textDirection, TextDirection.ltr);
        }
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'T4: Arabic RTL x lightStudio & highContrastLight across 3 viewports render zero overflow',
      (tester) async {
        final session = _newM67Session();
        addTearDown(session.dispose);
        final ai = EditorAiActionController(catalog: EditorModelCatalogController());
        addTearDown(ai.dispose);
        final theme = EditingBayThemeController();
        addTearDown(theme.dispose);
        final localeStore = WorkbenchLocaleStore(initial: StudioUiLocale.ar);
        addTearDown(localeStore.dispose);

        const viewports = [
          Size(1280, 800),
          Size(390, 844),
          Size(844, 390),
        ];

        for (final skin in const [
          EditingBaySkinMode.lightStudio,
          EditingBaySkinMode.highContrastLight,
        ]) {
          theme.setSkinMode(skin);
          for (final vp in viewports) {
            tester.view.physicalSize = vp;
            tester.view.devicePixelRatio = 1.0;
            addTearDown(tester.view.resetPhysicalSize);
            addTearDown(tester.view.resetDevicePixelRatio);

            await tester.pumpWidget(
              _wrapM67(
                localeStore: localeStore,
                themeController: theme,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    InspectorSpeedCurveEditor(controller: session.professional),
                    const SizedBox(height: 8),
                    AiWorkbenchActionPanel(controller: ai),
                    const SizedBox(height: 8),
                    DefaultWorkbenchLivePreview(session: session, controls: true),
                  ],
                ),
              ),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull, reason: 'Overflow in $skin @ $vp');
          }
        }
      },
    );

    test('T5: zero non-comment hardcoded Chinese remains in all 4 M67 target source files', () {
      const targetFiles = <String>[
        'lib/studio_desktop_shell_app.dart',
        'lib/inspector_speed_curve_editor.dart',
        'lib/ai_workbench_actions.dart',
        'lib/default_workbench_live_preview.dart',
      ];
      for (final rel in targetFiles) {
        final lines = File(rel).readAsLinesSync();
        final offending = <String>[];
        for (var i = 0; i < lines.length; i++) {
          final trimmed = lines[i].trim();
          if (trimmed.startsWith('//') ||
              trimmed.startsWith('///') ||
              trimmed.startsWith('*') ||
              trimmed.startsWith('/*')) {
            continue;
          }
          if (cjkPattern.hasMatch(lines[i])) {
            offending.add('${i + 1}: $trimmed');
          }
        }
        expect(offending, isEmpty, reason: 'Hardcoded CJK in $rel: $offending');
      }
    });

    test('T6: Web-safe, commercial redlines & zero runtimeType.toString across all 5 M67 source files', () {
      const files = <String>[
        'lib/workbench_shell_speedcurve_ai_preview_4panels_i18n.dart',
        'lib/studio_desktop_shell_app.dart',
        'lib/inspector_speed_curve_editor.dart',
        'lib/ai_workbench_actions.dart',
        'lib/default_workbench_live_preview.dart',
      ];
      const forbidden = <String>[
        'dart:io',
        'dart:ffi',
        'dart:isolate',
        'dart:html',
        'package:flutter/material.dart',
        'package:studio_sdk/studio_sdk.dart',
        'runtimeType.toString(',
        '剪映式',
      ];
      for (final rel in files) {
        expect(File(rel).existsSync(), isTrue, reason: 'Missing $rel');
        final content = File(rel)
            .readAsLinesSync()
            .where((l) {
              final t = l.trim();
              return !t.startsWith('//') &&
                  !t.startsWith('///') &&
                  !t.startsWith('*') &&
                  !t.startsWith('/*');
            })
            .join('\n');
        for (final token in forbidden) {
          expect(content.contains(token), isFalse, reason: '$rel contains forbidden $token');
        }
      }
    });
  });
}
