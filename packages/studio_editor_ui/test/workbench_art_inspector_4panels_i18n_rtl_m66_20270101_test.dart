import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/art_reachability_surfaces.dart';
import 'package:studio_editor_ui/inspector_section_accordion.dart';
import 'package:studio_editor_ui/prefab_shell_wiring.dart';
import 'package:studio_editor_ui/studio_workbench_models.dart';
import 'package:studio_editor_ui/studio_workbench_inspector.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_locale.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';
import 'package:studio_prefab_assets/studio_prefab_assets.dart';

Widget _wrapM66({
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

/// Collects rendered Text strings owned by M66's 4 target files (excluding
/// descendants of `PrefabAssetBrowser`, which lives in external package
/// `packages/studio_prefab_assets/lib/prefab_preview.dart` outside M66 scope).
List<String> _collectRenderedTexts(WidgetTester tester) {
  final out = <String>[];
  for (final element in find.byType(Text).evaluate()) {
    var insideExternalBrowser = false;
    element.visitAncestorElements((ancestor) {
      if (ancestor.widget is PrefabAssetBrowser) {
        insideExternalBrowser = true;
        return false;
      }
      return true;
    });
    if (insideExternalBrowser) continue;
    final widget = element.widget as Text;
    if (widget.data != null && widget.data!.isNotEmpty) {
      out.add(widget.data!);
    }
  }
  return out;
}

Widget _m66Harness(StudioWorkbenchController wbController) {
  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SizedBox(
        height: 420,
        child: Preview3dToolPage(onBack: () {}),
      ),
      SizedBox(
        height: 360,
        child: WorkbenchPrefabMediaPane(onApply: (_) {}),
      ),
      SizedBox(
        height: 420,
        child: WorkbenchInspector(controller: wbController),
      ),
      InspectorSectionAccordion(
        groups: const [
          InspectorSectionGroup(
            id: 'motion',
            title: 'Motion',
            keywords: ['motion', 'transform'],
            children: [SizedBox(height: 24, child: Text('motion.value'))],
          ),
        ],
      ),
    ],
  );
}

void main() {
  final cjkPattern = RegExp(r'[\u4e00-\u9fff]');

  group('Slice M66: Art Reachability / Prefab Wiring / Workbench Inspector / Accordion 5-Locale + RTL', () {
    testWidgets(
      'T1: without WorkbenchLocaleScope defaults to zh-CN legacy copy & preserves public Keys',
      (tester) async {
        final wb = StudioWorkbenchController();
        addTearDown(wb.dispose);
        final theme = EditingBayThemeController();
        addTearDown(theme.dispose);

        await tester.pumpWidget(
          _wrapM66(
            localeStore: null,
            themeController: theme,
            child: _m66Harness(wb),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('3D 预览'), findsOneWidget);
        expect(find.text('全部折叠'), findsOneWidget);
        expect(find.text('显示 1/1 组'), findsOneWidget);
        expect(find.byKey(const Key('workbench-prefab-lane-all')), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'T2: 5-locale bidirectional hot switch updates all 4 panels with zero CJK in en/es/ar',
      (tester) async {
        final wb = StudioWorkbenchController();
        addTearDown(wb.dispose);
        final theme = EditingBayThemeController();
        addTearDown(theme.dispose);
        final localeStore = WorkbenchLocaleStore(initial: StudioUiLocale.zhHans);
        addTearDown(localeStore.dispose);

        await tester.pumpWidget(
          _wrapM66(
            localeStore: localeStore,
            themeController: theme,
            child: _m66Harness(wb),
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
        expect(find.text('3D 预览'), findsOneWidget);
        expect(find.text('全部折叠'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'T3: Arabic RTL flips outer directionality while 4 permanent pure-technical LTR guards stay LTR',
      (tester) async {
        final wb = StudioWorkbenchController();
        addTearDown(wb.dispose);
        final theme = EditingBayThemeController();
        addTearDown(theme.dispose);
        final localeStore = WorkbenchLocaleStore(initial: StudioUiLocale.ar);
        addTearDown(localeStore.dispose);

        await tester.pumpWidget(
          _wrapM66(
            localeStore: localeStore,
            themeController: theme,
            child: _m66Harness(wb),
          ),
        );
        await tester.pumpAndSettle();

        final el = find.byType(InspectorSectionAccordion).evaluate().first;
        expect(Directionality.of(el), TextDirection.rtl);

        for (final key in const [
          Key('m66_art_reachability_technical_ltr'),
          Key('m66_prefab_shell_technical_ltr'),
          Key('m66_workbench_inspector_technical_ltr'),
          Key('m66_inspector_accordion_technical_ltr'),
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
        final wb = StudioWorkbenchController();
        addTearDown(wb.dispose);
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
              _wrapM66(
                localeStore: localeStore,
                themeController: theme,
                child: _m66Harness(wb),
              ),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull, reason: 'Overflow in $skin @ $vp');
          }
        }
      },
    );

    test('T5: zero non-comment hardcoded Chinese remains in all 4 M66 target source files', () {
      const targetFiles = <String>[
        'lib/art_reachability_surfaces.dart',
        'lib/prefab_shell_wiring.dart',
        'lib/studio_workbench_inspector.dart',
        'lib/inspector_section_accordion.dart',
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

    test('T6: Web-safe, commercial redlines & zero runtimeType.toString across all 5 M66 source files', () {
      const files = <String>[
        'lib/workbench_art_inspector_4panels_i18n.dart',
        'lib/art_reachability_surfaces.dart',
        'lib/prefab_shell_wiring.dart',
        'lib/studio_workbench_inspector.dart',
        'lib/inspector_section_accordion.dart',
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
