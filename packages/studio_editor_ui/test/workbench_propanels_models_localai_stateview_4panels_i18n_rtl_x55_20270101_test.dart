import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/local_ai_background_tasks.dart';
import 'package:studio_editor_ui/professional_workbench_controller.dart';
import 'package:studio_editor_ui/professional_workbench_panels.dart';
import 'package:studio_editor_ui/studio_workbench_models.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_locale.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_editor_ui/workbench_state_view.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';

final RegExp _cjkPattern = RegExp(r'[\u4e00-\u9fff]');

List<String> _collectRenderedTexts(WidgetTester tester) {
  final texts = <String>[];
  for (final e in find.byType(Text).evaluate()) {
    final w = e.widget as Text;
    final data = w.data;
    if (data != null && data.trim().isNotEmpty) {
      texts.add(data);
    }
  }
  return texts;
}

Widget _buildX55Harness(ProfessionalWorkbenchController controller) {
  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      ProfessionalEditingToolbar(controller: controller),
      const SizedBox(height: 8),
      const WorkbenchStateView.loading(
        title: 'CustomLoading_Delta',
      ),
      const SizedBox(height: 8),
      const WorkbenchStateView.error(
        title: 'CustomTitle_Alpha',
        detail: 'CustomDetail_Beta',
        errorCode: 'ERR_SYNC_409',
      ),
      const LocalAiTaskKindTechnicalBadge(
        kind: LocalAiBackgroundKind.stemSplit,
      ),
      const WorkspaceLayoutTechnicalBadge(
        activeLayoutId: 'builtin.edit',
      ),
    ],
  );
}

class _X55MemoryLayoutPort implements WorkspaceLayoutStoragePort {
  _X55MemoryLayoutPort(this.raw);
  String? raw;

  @override
  WorkspaceLayoutStorageMode get storageMode =>
      WorkspaceLayoutStorageMode.nativeConfigFile;

  @override
  String? readRawJson() => raw;

  @override
  void writeRawJson(String json) {
    raw = json;
  }
}

void main() {
  group('Slice X55: ProPanels / Models / LocalAI / StateView 5-Locale + RTL', () {
    testWidgets(
      'T1: without WorkbenchLocaleScope defaults to zh-CN legacy copy & preserves public Keys',
      (tester) async {
        final ctrl = ProfessionalWorkbenchController(DesktopWorkbenchSession());

        await tester.pumpWidget(
          MaterialApp(
            theme: EditingBayTokens.themeData(),
            home: Scaffold(
              body: SingleChildScrollView(child: _buildX55Harness(ctrl)),
            ),
          ),
        );
        await tester.pump();

        expect(find.byKey(const Key('pro-mode-select')), findsOneWidget);
        expect(find.text('选择'), findsOneWidget);
        expect(find.text('加载中'), findsOneWidget);
        expect(find.text('错误'), findsOneWidget);
        expect(LocalAiBackgroundKind.stemSplit.titleZh, 'AI 人声分轨');
        final decoded = WorkspaceLayoutStoreDocument.decodeJson('{broken-json');
        expect(decoded.warning, contains('布局配置'));
      },
    );

    testWidgets(
      'T2: 5-locale bidirectional hot switch updates toolbar & state view with zero CJK in en/es/ar',
      (tester) async {
        final ctrl = ProfessionalWorkbenchController(DesktopWorkbenchSession());
        final localeStore = WorkbenchLocaleStore(initial: StudioUiLocale.zhHans);
        addTearDown(localeStore.dispose);

        await tester.pumpWidget(
          WorkbenchLocaleScope(
            store: localeStore,
            child: MaterialApp(
              theme: EditingBayTokens.themeData(),
              home: Scaffold(
                body: SingleChildScrollView(child: _buildX55Harness(ctrl)),
              ),
            ),
          ),
        );
        await tester.pump();
        expect(find.text('选择'), findsOneWidget);
        expect(find.text('加载中'), findsOneWidget);

        final layoutCtrl = WorkspaceLayoutController(
          storage: _X55MemoryLayoutPort('{broken-json'),
        );
        layoutCtrl.restoreFromStorage();
        await tester.ensureVisible(find.byKey(const Key('pro-edge-out')));
        await tester.pump();
        await tester.tap(find.byKey(const Key('pro-edge-out')));
        await tester.pump();
        final expectedSelect = <StudioUiLocale, String>{
          StudioUiLocale.zhHans: '选择',
          StudioUiLocale.en: 'Select',
          StudioUiLocale.ja: '選択',
          StudioUiLocale.es: 'Seleccionar',
          StudioUiLocale.ar: 'تحديد',
        };
        for (final locale in const <StudioUiLocale>[
          StudioUiLocale.en,
          StudioUiLocale.ja,
          StudioUiLocale.es,
          StudioUiLocale.ar,
          StudioUiLocale.zhHans,
        ]) {
          localeStore.selectLocale(locale);
          await tester.pump();
          expect(find.text(expectedSelect[locale]!), findsOneWidget);
          final liveEdge = x55LocalizedPanelStatus(ctrl, locale);
          final liveRestore = layoutCtrl.localizedStatusMessage(locale);
          final liveAi = LocalAiBackgroundKind.stemSplit.localizedTitle(locale);
          expect(liveEdge, isNotNull);
          expect(find.byKey(const Key('x55_live_panel_status')), findsOneWidget);
          expect(
            tester.widget<Text>(find.byKey(const Key('x55_live_panel_status'))).data,
            liveEdge,
          );
          expect(liveRestore, isNotNull);
          expect(liveAi, isNotEmpty);
          if (locale == StudioUiLocale.en ||
              locale == StudioUiLocale.es ||
              locale == StudioUiLocale.ar) {
            expect(_cjkPattern.hasMatch(liveEdge!), isFalse);
            expect(_cjkPattern.hasMatch(liveRestore!), isFalse);
            expect(_cjkPattern.hasMatch(liveAi), isFalse);
          }
          final texts = _collectRenderedTexts(tester);
          if (locale == StudioUiLocale.en ||
              locale == StudioUiLocale.es ||
              locale == StudioUiLocale.ar) {
            final cjk = texts.where((t) => _cjkPattern.hasMatch(t)).toList();
            expect(
              cjk,
              isEmpty,
              reason: 'Zero CJK leakage allowed in $locale, found: $cjk',
            );
          }
        }
        expect(find.text('选择'), findsOneWidget);
        expect(find.text('加载中'), findsOneWidget);
      },
    );

    testWidgets(
      'T3: Arabic RTL flips outer directionality while permanent pure-technical LTR guards stay LTR',
      (tester) async {
        final ctrl = ProfessionalWorkbenchController(DesktopWorkbenchSession());
        final localeStore = WorkbenchLocaleStore(initial: StudioUiLocale.ar);
        addTearDown(localeStore.dispose);

        await tester.pumpWidget(
          WorkbenchLocaleScope(
            store: localeStore,
            child: MaterialApp(
              theme: EditingBayTokens.themeData(),
              home: Directionality(
                textDirection: localeStore.chromeDirection,
                child: Scaffold(
                  body: SingleChildScrollView(child: _buildX55Harness(ctrl)),
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        expect(
          Directionality.of(
            tester.element(find.byType(ProfessionalEditingToolbar)),
          ),
          TextDirection.rtl,
          reason: 'Outer Arabic locale tree must resolve to TextDirection.rtl',
        );
        for (final guardKey in const <Key>[
          Key('x55_pro_panels_technical_ltr'),
          Key('x55_state_view_technical_ltr'),
          Key('x55_local_ai_tasks_technical_ltr'),
          Key('x55_workbench_models_technical_ltr'),
        ]) {
          final finder = find.byKey(guardKey);
          expect(finder, findsAtLeastNWidgets(1), reason: 'Missing LTR guard $guardKey');
          for (final dir in tester.widgetList<Directionality>(finder)) {
            expect(dir.textDirection, TextDirection.ltr);
          }
        }
      },
    );

    testWidgets(
      'T4: Arabic RTL x lightStudio & highContrastLight across 3 viewports render zero overflow & zero modals',
      (tester) async {
        final ctrl = ProfessionalWorkbenchController(DesktopWorkbenchSession());
        final localeStore = WorkbenchLocaleStore(initial: StudioUiLocale.ar);
        addTearDown(localeStore.dispose);

        for (final mode in const <EditingBaySkinMode>[
          EditingBaySkinMode.lightStudio,
          EditingBaySkinMode.highContrastLight,
        ]) {
          for (final size in const <Size>[
            Size(1280, 800),
            Size(390, 844),
            Size(844, 390),
          ]) {
            await tester.binding.setSurfaceSize(size);
            addTearDown(() => tester.binding.setSurfaceSize(null));
            await tester.pumpWidget(
              WorkbenchLocaleScope(
                store: localeStore,
                child: MaterialApp(
                  theme: EditingBayTokens.themeDataFor(
                    skinMode: mode,
                  ),
                  home: Directionality(
                    textDirection: localeStore.chromeDirection,
                    child: Scaffold(
                      body: SingleChildScrollView(
                        child: _buildX55Harness(ctrl),
                      ),
                    ),
                  ),
                ),
              ),
            );
            await tester.pump();
            expect(tester.takeException(), isNull);
          }
        }
      },
    );

    testWidgets(
      'T5: English mode preserves custom titles, details & technical error codes verbatim',
      (tester) async {
        final ctrl = ProfessionalWorkbenchController(DesktopWorkbenchSession());
        final localeStore = WorkbenchLocaleStore(initial: StudioUiLocale.en);
        addTearDown(localeStore.dispose);

        await tester.pumpWidget(
          WorkbenchLocaleScope(
            store: localeStore,
            child: MaterialApp(
              theme: EditingBayTokens.themeData(),
              home: Scaffold(
                body: SingleChildScrollView(child: _buildX55Harness(ctrl)),
              ),
            ),
          ),
        );
        await tester.pump();

        expect(find.text('CustomTitle_Alpha'), findsOneWidget);
        expect(find.text('CustomDetail_Beta'), findsOneWidget);
        expect(find.text('ERR_SYNC_409'), findsWidgets);
        final customStore = WorkspaceLayoutController();
        customStore.saveCurrentLayout('Studio_Cut_Custom_01');
        final enMsg = customStore.localizedStatusMessage(StudioUiLocale.en);
        expect(enMsg, contains('Studio_Cut_Custom_01'));
        expect(_cjkPattern.hasMatch(enMsg!), isFalse);
      },
    );

    test(
      'T6: static Web-safe, commercial redline & zero non-comment CJK guard across all 4 X55 target files',
      () {
        const targets = <String>[
          'lib/professional_workbench_panels.dart',
          'lib/studio_workbench_models.dart',
          'lib/local_ai_background_tasks.dart',
          'lib/workbench_state_view.dart',
        ];
        final forbidden = <RegExp>[
          RegExp(r"import\s+'dart:(io|ffi|html)'"),
          RegExp(r"import\s+'package:flutter/material\.dart'"),
          RegExp(r"import\s+'package:studio_sdk/studio_sdk\.dart'"),
          RegExp(r'runtimeType\.toString\(\)'),
          RegExp(r'showModalBottomSheet\b'),
          RegExp(r'剪映式'),
        ];
        const strictUiFiles = <String>[
          'lib/workbench_propanels_models_localai_stateview_4panels_i18n.dart',
          'lib/studio_workbench_models.dart',
          'lib/local_ai_background_tasks.dart',
          'lib/workbench_state_view.dart',
        ];
        final strictOnly = <RegExp>[
          RegExp(r'Color\(0x'),
          RegExp(r'\bshowDialog\b'),
          RegExp(r'\bAlertDialog\b'),
        ];
        const strictClockFreeFiles = <String>[
          'lib/workbench_propanels_models_localai_stateview_4panels_i18n.dart',
          'lib/workbench_state_view.dart',
        ];
        for (final rel in strictClockFreeFiles) {
          final src = File(rel).readAsStringSync();
          expect(RegExp(r'DateTime\.now\(').hasMatch(src), isFalse, reason: '$rel uses DateTime.now');
          expect(RegExp(r'\bTimer\.').hasMatch(src), isFalse, reason: '$rel uses Timer.');
        }
        for (final rel in strictUiFiles) {
          final src = File(rel).readAsStringSync();
          for (final pat in strictOnly) {
            expect(
              pat.hasMatch(src),
              isFalse,
              reason: '$rel matched strict forbidden pattern ${pat.pattern}',
            );
          }
        }
        for (final rel in targets) {
          final src = File(rel).readAsStringSync();
          for (final pat in forbidden) {
            expect(
              pat.hasMatch(src),
              isFalse,
              reason: '$rel matched forbidden pattern ${pat.pattern}',
            );
          }
          final cjkLines = <String>[];
          final lines = src.split('\n');
          for (var i = 0; i < lines.length; i++) {
            final trimmed = lines[i].trimLeft();
            if (trimmed.startsWith('//') ||
                trimmed.startsWith('/*') ||
                trimmed.startsWith('*')) {
              continue;
            }
            if (_cjkPattern.hasMatch(lines[i])) {
              cjkLines.add('L${i + 1}: $trimmed');
            }
          }
          expect(
            cjkLines,
            isEmpty,
            reason: '$rel still has non-comment CJK:\n${cjkLines.take(8).join('\n')}',
          );
        }
      },
    );
  });
}
