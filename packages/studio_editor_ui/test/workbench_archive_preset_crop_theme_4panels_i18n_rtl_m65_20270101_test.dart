import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/caption_source_range_crop_panel.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_editor_ui/preset_thumbnail_preview_grid.dart';
import 'package:studio_editor_ui/streaming_archive_panel.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_locale.dart';
import 'package:studio_editor_ui/workbench_theme_switcher_panel.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';

Widget _wrapM65({
  required WorkbenchLocaleStore? localeStore,
  required EditingBayThemeController themeController,
  required Widget child,
}) {
  Widget buildApp(BuildContext ctx) {
    final locale = localeStore?.locale ?? StudioUiLocale.zhHans;
    return MaterialApp(
      theme: themeController.themeData,
      home: Directionality(
        textDirection:
            locale.isRtl ? TextDirection.rtl : TextDirection.ltr,
        child: Scaffold(
          body: SingleChildScrollView(child: child),
        ),
      ),
    );
  }

  Widget body = AnimatedBuilder(
    animation: themeController,
    builder: (ctx, _) => localeStore == null
        ? buildApp(ctx)
        : AnimatedBuilder(
            animation: localeStore,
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

void main() {
  final cjkPattern = RegExp(r'[\u4e00-\u9fff]');

  group('Slice M65: Archive / Preset Grid / Source Caption Crop / Theme Switcher 5-Locale + RTL', () {
    testWidgets(
      'T1: without WorkbenchLocaleScope defaults to zh-CN legacy copy & preserves public Keys',
      (tester) async {
        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        final theme = EditingBayThemeController();
        addTearDown(theme.dispose);

        await tester.pumpWidget(
          _wrapM65(
            localeStore: null,
            themeController: theme,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                StreamingArchivePanel(session: session),
                FilterPresetThumbnailGrid(controller: session.professional),
                TransitionPresetThumbnailGrid(controller: session.professional),
                CaptionStyleThumbnailGrid(controller: session.professional),
                CaptionSourceRangeCropPanel(controller: session.professional),
                WorkbenchThemeSwitcherPanel(controller: theme),
                WorkbenchThemeQuickBar(controller: theme),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(StreamingArchivePanel.panelKey), findsOneWidget);
        expect(find.byKey(const Key('pro-caption-source-crop-panel')), findsOneWidget);
        expect(find.byKey(WorkbenchThemeSwitcherPanel.panelKey), findsOneWidget);
        expect(find.byKey(WorkbenchThemeQuickBar.quickBarKey), findsOneWidget);
        expect(find.text('工程归档 / 解包'), findsOneWidget);
        expect(find.text('原片重置'), findsOneWidget);
        expect(find.text('交叉叠化'), findsOneWidget);
        expect(find.text('卡拉 OK'), findsOneWidget);
        expect(find.text('显式源字幕区间裁切'), findsOneWidget);
        expect(find.text('外观与多皮肤主题'), findsOneWidget);
        expect(find.text('恢复默认'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'T2: 5-locale bidirectional hot switch updates all 4 panels & interactive feedback with zero CJK in en/es/ar',
      (tester) async {
        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        final theme = EditingBayThemeController();
        addTearDown(theme.dispose);
        final localeStore = WorkbenchLocaleStore(initial: StudioUiLocale.zhHans);
        addTearDown(localeStore.dispose);

        await tester.pumpWidget(
          _wrapM65(
            localeStore: localeStore,
            themeController: theme,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                StreamingArchivePanel(session: session),
                FilterPresetThumbnailGrid(controller: session.professional),
                TransitionPresetThumbnailGrid(controller: session.professional),
                CaptionStyleThumbnailGrid(controller: session.professional),
                CaptionSourceRangeCropPanel(controller: session.professional),
                WorkbenchThemeSwitcherPanel(controller: theme),
                WorkbenchThemeQuickBar(controller: theme),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Trigger filter preset error (no selected clip) in zhHans, then hot-switch without re-tapping.
        await tester.tap(find.byKey(const Key('filter-preset-card-warm_film')));
        await tester.pumpAndSettle();
        expect(find.text('未选中片段，无法写入滤镜预设；工程未改动'), findsOneWidget);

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

        // Bidirectional hot-switch back to zhHans restores legacy Chinese copy.
        localeStore.selectLocale(StudioUiLocale.zhHans);
        await tester.pumpAndSettle();
        expect(find.text('外观与多皮肤主题'), findsOneWidget);
        expect(find.text('未选中片段，无法写入滤镜预设；工程未改动'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'T3: Arabic RTL flips outer directionality while 4 permanent pure-technical LTR guards stay LTR',
      (tester) async {
        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        final theme = EditingBayThemeController();
        addTearDown(theme.dispose);
        final localeStore = WorkbenchLocaleStore(initial: StudioUiLocale.ar);
        addTearDown(localeStore.dispose);

        await tester.pumpWidget(
          _wrapM65(
            localeStore: localeStore,
            themeController: theme,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                StreamingArchivePanel(session: session),
                FilterPresetThumbnailGrid(controller: session.professional),
                CaptionSourceRangeCropPanel(controller: session.professional),
                WorkbenchThemeSwitcherPanel(controller: theme),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();

        final panelElement =
            find.byKey(WorkbenchThemeSwitcherPanel.panelKey).evaluate().first;
        expect(Directionality.of(panelElement), TextDirection.rtl);

        for (final key in const [
          Key('m65_streaming_archive_technical_ltr'),
          Key('m65_preset_thumbnail_technical_ltr'),
          Key('m65_caption_crop_technical_ltr'),
          Key('m65_theme_switcher_technical_ltr'),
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
        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        final theme = EditingBayThemeController();
        addTearDown(theme.dispose);
        final localeStore = WorkbenchLocaleStore(initial: StudioUiLocale.ar);
        addTearDown(localeStore.dispose);

        final viewports = const [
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
              _wrapM65(
                localeStore: localeStore,
                themeController: theme,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    StreamingArchivePanel(session: session),
                    FilterPresetThumbnailGrid(controller: session.professional),
                    TransitionPresetThumbnailGrid(controller: session.professional),
                    CaptionStyleThumbnailGrid(controller: session.professional),
                    CaptionSourceRangeCropPanel(controller: session.professional),
                    WorkbenchThemeSwitcherPanel(controller: theme),
                    WorkbenchThemeQuickBar(controller: theme),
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

    test('T5: zero non-comment hardcoded Chinese remains outside i18n tables in all 4 target source files', () {
      const zeroCjkFiles = <String>[
        'lib/preset_thumbnail_preview_grid.dart',
        'lib/caption_source_range_crop_panel.dart',
        'lib/workbench_theme_switcher_panel.dart',
      ];
      for (final rel in zeroCjkFiles) {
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
      // streaming_archive_panel.dart preserves its exact 6 imports (locked by X33 T5),
      // so its in-file 5-locale _ArchivePanelI18n table stays in-file while all widget code above it has 0 CJK.
      final archiveSrc = File('lib/streaming_archive_panel.dart').readAsStringSync();
      final idxTable = archiveSrc.indexOf('final class _ArchivePanelI18n {');
      expect(idxTable, greaterThan(0));
      final widgetLines = archiveSrc.substring(0, idxTable).split('\n');
      final archiveOffending = <String>[];
      for (var i = 0; i < widgetLines.length; i++) {
        final trimmed = widgetLines[i].trim();
        if (trimmed.startsWith('//') ||
            trimmed.startsWith('///') ||
            trimmed.startsWith('*') ||
            trimmed.startsWith('/*')) {
          continue;
        }
        if (cjkPattern.hasMatch(widgetLines[i])) {
          archiveOffending.add('${i + 1}: $trimmed');
        }
      }
      expect(archiveOffending, isEmpty, reason: 'Hardcoded CJK outside _ArchivePanelI18n: $archiveOffending');
    });

    test('T6: Web-safe, commercial redlines & zero runtimeType.toString across all 5 M65 source files', () {
      const files = <String>[
        'lib/workbench_archive_preset_crop_theme_4panels_i18n.dart',
        'lib/streaming_archive_panel.dart',
        'lib/preset_thumbnail_preview_grid.dart',
        'lib/caption_source_range_crop_panel.dart',
        'lib/workbench_theme_switcher_panel.dart',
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
              return !t.startsWith('//') && !t.startsWith('///') && !t.startsWith('*') && !t.startsWith('/*');
            })
            .join('\n');
        for (final token in forbidden) {
          expect(content.contains(token), isFalse, reason: '$rel contains forbidden $token');
        }
      }
    });
  });
}
