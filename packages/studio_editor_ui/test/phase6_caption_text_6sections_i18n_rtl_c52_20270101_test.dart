import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/phase6_workbench_panels.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_locale.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_editor_ui/workbench_theme_switcher_panel.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';

final RegExp _cjkPattern = RegExp(r'[\u4e00-\u9fff]');

File _resolveEditorLib(String rel) {
  for (final p in ['packages/studio_editor_ui/lib/$rel', 'lib/$rel']) {
    final f = File(p);
    if (f.existsSync()) return f;
  }
  throw StateError('source file not found: $rel');
}

Widget _wrapAll6Sections({
  required DesktopWorkbenchSession session,
  WorkbenchLocaleStore? localeStore,
  EditingBayThemeController? themeController,
}) {
  Widget buildBody(BuildContext context) {
    final c = session.professional;
    return Scaffold(
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ...phase6SilenceAndTextWidgets(c),
            ...phase8CaptionAiWidgets(c),
            ...phase9CaptionTranslateWidgets(c),
            ...phase11CaptionQaWidgets(c),
            ...phase14KineticTitleWidgets(c),
            ...phase15MultilocaleSubtitleWidgets(c),
          ],
        ),
      ),
    );
  }

  Widget buildApp(ThemeData theme) {
    if (localeStore == null) {
      return MaterialApp(
        theme: theme,
        themeAnimationDuration: Duration.zero,
        home: Builder(builder: buildBody),
      );
    }
    return WorkbenchLocaleHost(
      store: localeStore,
      builder: (context) => MaterialApp(
        theme: theme,
        themeAnimationDuration: Duration.zero,
        builder: (context, child) => Directionality(
          textDirection: localeStore.chromeDirection,
          child: child ?? const SizedBox.shrink(),
        ),
        home: Builder(builder: buildBody),
      ),
    );
  }

  if (themeController == null) {
    return buildApp(EditingBayTokens.themeData());
  }
  return WorkbenchThemeHost(
    controller: themeController,
    child: AnimatedBuilder(
      animation: themeController,
      builder: (context, _) => buildApp(themeController.themeData),
    ),
  );
}

List<String> _collectSectionVisibleTexts(
  WidgetTester tester,
  List<Key> excludeKeys,
) {
  final out = <String>[];
  for (final element in find.byType(Text).evaluate()) {
    final widget = element.widget as Text;
    if (widget.key != null && excludeKeys.contains(widget.key)) {
      continue;
    }
    final data = widget.data ?? widget.textSpan?.toPlainText() ?? '';
    if (data.trim().isNotEmpty) {
      out.add(data);
    }
  }
  return out;
}

void main() {
  testWidgets(
    'T1: without WorkbenchLocaleScope defaults to zh-CN legacy copy & preserves public Keys',
    (tester) async {
      final session = DesktopWorkbenchSession();
      await tester.pumpWidget(_wrapAll6Sections(session: session));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('p6-roughcut-title')), findsOneWidget);
      expect(find.text('Phase 6 · 智能粗剪 / 字级文本剪辑'), findsOneWidget);
      expect(find.byKey(const Key('p6-silence-detect')), findsOneWidget);
      expect(find.text('检测气口/静音候选'), findsOneWidget);
      expect(find.byKey(const Key('p8-caption-ai-title')), findsOneWidget);
      expect(find.text('Phase 8 · AI 智能断句与双语对齐'), findsOneWidget);
      expect(
        find.byKey(const Key('p9-caption-translate-title')),
        findsOneWidget,
      );
      expect(find.text('Phase 9 · 本地离线字幕翻译'), findsOneWidget);
      expect(find.byKey(const Key('p11-caption-qa-title')), findsOneWidget);
      expect(find.text('Phase 11 · 字幕行业合规质检与非破坏性自动修复'), findsOneWidget);
      expect(find.byKey(const Key('p14-title-title')), findsOneWidget);
      expect(find.text('Phase 14 · 动态标题与 3D 字幕'), findsOneWidget);
      expect(find.byKey(const Key('p15-sub-title')), findsOneWidget);
      expect(find.text('Phase 15 · 多语言字幕本地化'), findsOneWidget);
      expect(find.text('导出 SRT'), findsOneWidget);
      expect(find.text('导出 WebVTT'), findsOneWidget);
      expect(find.text('导出 ASS'), findsOneWidget);
    },
  );

  testWidgets(
    'T2: 5-locale bidirectional hot switch updates all 6 sections with zero CJK in en/es/ar',
    (tester) async {
      final session = DesktopWorkbenchSession();
      final localeStore = WorkbenchLocaleStore();
      // Exclude controller-owned stub capability notes outside this 6-section UI slice.
      const externalNoteKeys = <Key>[
        Key('p6-whisper-asr-note'),
        Key('p9-caption-translate-note'),
      ];

      await tester.pumpWidget(
        _wrapAll6Sections(session: session, localeStore: localeStore),
      );
      await tester.pumpAndSettle();

      for (final locale in const [
        StudioUiLocale.en,
        StudioUiLocale.ja,
        StudioUiLocale.es,
        StudioUiLocale.ar,
        StudioUiLocale.zhHans,
      ]) {
        localeStore.selectLocale(locale);
        await tester.pumpAndSettle();

        final visibleTexts = _collectSectionVisibleTexts(
          tester,
          externalNoteKeys,
        );
        expect(visibleTexts, isNotEmpty);

        if (locale == StudioUiLocale.en ||
            locale == StudioUiLocale.es ||
            locale == StudioUiLocale.ar) {
          final cjkLeaks = visibleTexts
              .where((t) => _cjkPattern.hasMatch(t))
              .toList();
          expect(
            cjkLeaks,
            isEmpty,
            reason: 'Found CJK leak in ${locale.name}: $cjkLeaks',
          );
        }

        if (locale == StudioUiLocale.en) {
          expect(find.textContaining('Smart Rough Cut'), findsOneWidget);
          expect(find.text('Export SRT'), findsOneWidget);
          expect(find.text('Export WebVTT'), findsOneWidget);
          expect(find.text('Export ASS'), findsOneWidget);
        } else if (locale == StudioUiLocale.ja) {
          expect(find.text('SRT を書き出し'), findsOneWidget);
        } else if (locale == StudioUiLocale.es) {
          expect(find.text('Exportar SRT'), findsOneWidget);
        } else if (locale == StudioUiLocale.ar) {
          expect(find.text('تصدير SRT'), findsOneWidget);
        } else if (locale == StudioUiLocale.zhHans) {
          expect(find.text('导出 SRT'), findsOneWidget);
          expect(find.text('Phase 6 · 智能粗剪 / 字级文本剪辑'), findsOneWidget);
        }
      }
    },
  );

  testWidgets(
    'T3: Arabic RTL flips outer directionality while all 6 permanent pure-technical LTR guards stay LTR',
    (tester) async {
      final session = DesktopWorkbenchSession();
      final localeStore = WorkbenchLocaleStore(initial: StudioUiLocale.ar);
      await tester.pumpWidget(
        _wrapAll6Sections(session: session, localeStore: localeStore),
      );
      await tester.pumpAndSettle();

      final titleContext = tester.element(
        find.byKey(const Key('p6-roughcut-title')),
      );
      expect(Directionality.of(titleContext), TextDirection.rtl);

      const guardKeys = <Key>[
        Key('c52_p6_silence_text_technical_ltr'),
        Key('c52_p8_caption_ai_technical_ltr'),
        Key('c52_p9_caption_translate_technical_ltr'),
        Key('c52_p11_caption_qa_technical_ltr'),
        Key('c52_p14_kinetic_title_technical_ltr'),
        Key('c52_p15_multilocale_subtitle_technical_ltr'),
      ];
      for (final key in guardKeys) {
        final guardFinder = find.byKey(key);
        expect(guardFinder, findsOneWidget, reason: 'Missing LTR guard $key');
        final dir = tester.widget<Directionality>(guardFinder);
        expect(dir.textDirection, TextDirection.ltr);
        final innerTexts = find.descendant(
          of: guardFinder,
          matching: find.byType(Text),
        );
        expect(innerTexts, findsWidgets, reason: 'Guard $key has no Text');
        for (final el in innerTexts.evaluate()) {
          final txt = (el.widget as Text).data ?? '';
          expect(txt.trim(), isNotEmpty);
          expect(_cjkPattern.hasMatch(txt), isFalse);
        }
      }
    },
  );

  testWidgets(
    'T4: Arabic RTL x lightStudio & highContrastLight across 3 viewports render zero overflow & zero modals',
    (tester) async {
      final session = DesktopWorkbenchSession();
      final localeStore = WorkbenchLocaleStore(initial: StudioUiLocale.ar);
      const viewports = <Size>[
        Size(390, 844),
        Size(1024, 768),
        Size(1440, 900),
      ];
      const skins = <EditingBaySkinMode>[
        EditingBaySkinMode.lightStudio,
        EditingBaySkinMode.highContrastLight,
      ];

      for (final size in viewports) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });
        for (final skin in skins) {
          final themeController = EditingBayThemeController(initial: EditingBayThemePreferences(skinMode: skin));
          await tester.pumpWidget(
            _wrapAll6Sections(
              session: session,
              localeStore: localeStore,
              themeController: themeController,
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.byType(AlertDialog), findsNothing);
        }
      }
    },
  );

  test(
    'T5: zero non-comment hardcoded Chinese remains in all 6 C52 target sections of phase6_workbench_panels.dart',
    () {
      final src = _resolveEditorLib('phase6_workbench_panels.dart')
          .readAsStringSync();
      const targetFunctions = <String>[
        'List<Widget> phase6SilenceAndTextWidgets(',
        'List<Widget> phase8CaptionAiWidgets(',
        'List<Widget> phase9CaptionTranslateWidgets(',
        'List<Widget> phase11CaptionQaWidgets(',
        'List<Widget> phase14KineticTitleWidgets(',
        'List<Widget> phase15MultilocaleSubtitleWidgets(',
      ];
      for (final fn in targetFunctions) {
        final start = src.indexOf(fn);
        expect(start, greaterThanOrEqualTo(0), reason: 'Missing $fn');
        final nextBoundary = src.indexOf(
          '\nList<Widget> phase',
          start + fn.length,
        );
        final section = nextBoundary == -1
            ? src.substring(start)
            : src.substring(start, nextBoundary);
        final cjkLines = <String>[];
        for (final line in section.split('\n')) {
          final trimmed = line.trim();
          if (trimmed.startsWith('//') || trimmed.startsWith('///')) continue;
          final code = line.split('//').first;
          if (_cjkPattern.hasMatch(code)) {
            cjkLines.add(trimmed);
          }
        }
        expect(
          cjkLines,
          isEmpty,
          reason: 'Found hardcoded CJK in $fn: $cjkLines',
        );
      }
    },
  );

  test(
    'T6: Web-safe, commercial redlines & zero runtimeType.toString across C52 i18n & 6 target sections',
    () {
      final i18nFile = _resolveEditorLib(
        'phase6_caption_text_6sections_i18n.dart',
      );
      expect(i18nFile.existsSync(), isTrue);
      final i18nSrc = i18nFile.readAsStringSync();
      expect(i18nSrc.contains("import 'dart:io'"), isFalse);
      expect(i18nSrc.contains('Color(0x'), isFalse);
      expect(i18nSrc.contains('runtimeType.toString()'), isFalse);
      expect(i18nSrc.contains('剪映式'), isFalse);

      final panelSrc = _resolveEditorLib('phase6_workbench_panels.dart')
          .readAsStringSync();
      expect(panelSrc.contains("import 'dart:io'"), isFalse);
      const targetFunctions = <String>[
        'List<Widget> phase6SilenceAndTextWidgets(',
        'List<Widget> phase8CaptionAiWidgets(',
        'List<Widget> phase9CaptionTranslateWidgets(',
        'List<Widget> phase11CaptionQaWidgets(',
        'List<Widget> phase14KineticTitleWidgets(',
        'List<Widget> phase15MultilocaleSubtitleWidgets(',
      ];
      for (final fn in targetFunctions) {
        final start = panelSrc.indexOf(fn);
        final nextBoundary = panelSrc.indexOf(
          '\nList<Widget> phase',
          start + fn.length,
        );
        final section = nextBoundary == -1
            ? panelSrc.substring(start)
            : panelSrc.substring(start, nextBoundary);
        expect(section.contains('Color(0x'), isFalse, reason: fn);
        expect(section.contains('Colors.'), isFalse, reason: fn);
        expect(section.contains('runtimeType.toString()'), isFalse, reason: fn);
        expect(section.contains('剪映式'), isFalse, reason: fn);
      }
    },
  );
}
