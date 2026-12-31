import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/background_task_center_panel.dart';
import 'package:studio_editor_ui/background_task_pipeline_panel.dart';
import 'package:studio_editor_ui/compact_workbench_drawer.dart';
import 'package:studio_editor_ui/draft_save_status_pill.dart';
import 'package:studio_editor_ui/professional_workbench_controller.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_locale.dart';
import 'package:studio_editor_ui/workbench_task_pipeline_chrome_4panels_i18n.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';

final RegExp _cjkRegex = RegExp(r'[\u4e00-\u9fff]');

Widget _host({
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

void _assertNoCjkInVisibleText(WidgetTester tester, String tag) {
  final texts = tester.widgetList<Text>(find.byType(Text));
  for (final t in texts) {
    final data = t.data ?? '';
    expect(
      _cjkRegex.hasMatch(data),
      isFalse,
      reason: 'Unexpected CJK in $tag: "$data"',
    );
  }
}

void main() {
  group(
    'Slice A51: Task Pipeline / Center / Draft Pill / Compact Drawer 5-Locale + RTL',
    () {
      testWidgets(
        'T1: without WorkbenchLocaleScope defaults to zh-CN legacy copy & preserves public Keys',
        (tester) async {
          await tester.binding.setSurfaceSize(const Size(1280, 900));
          addTearDown(() => tester.binding.setSurfaceSize(null));

          final session = DesktopWorkbenchSession();
          addTearDown(session.dispose);
          final controller = ProfessionalWorkbenchController(session);

          await tester.pumpWidget(
            _host(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  BackgroundTaskPipelinePanel(controller: controller),
                  BackgroundTaskCenterPanel(
                    controller: controller,
                    onClose: () {},
                  ),
                  const DraftSaveStatusPill(
                    state: DraftSavePillState.saved,
                  ),
                  SizedBox(
                    height: 360,
                    child: Stack(children: [CompactInspectorDrawer(
                      maxHeight: 360,
                      onClose: () {},
                      child: const SizedBox.shrink(),
                    )]),
                  ),
                ],
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(find.byKey(const Key('m3-task-pipeline-panel')), findsOneWidget);
          expect(
            find.byKey(const Key('background-task-center-panel')),
            findsOneWidget,
          );
          expect(find.byKey(const Key('draft-save-status-pill')), findsOneWidget);
          expect(
            find.byKey(CompactInspectorDrawer.themeToggleKey),
            findsOneWidget,
          );

          final summary = buildTaskCenterSummary(controller);
          expect(formatTaskBarPillSummary(summary), startsWith('任务中心'));
          expect(
            draftSavePillStateForText('已保存'),
            DraftSavePillState.saved,
          );
          expect(CompactBottomCategory.edit.label, '剪辑');
        },
      );

      testWidgets(
        'T2: 5-locale bidirectional hot switch updates all 4 panels with zero CJK in en/es/ar',
        (tester) async {
          await tester.binding.setSurfaceSize(const Size(1280, 960));
          addTearDown(() => tester.binding.setSurfaceSize(null));

          final session = DesktopWorkbenchSession();
          addTearDown(session.dispose);
          final controller = ProfessionalWorkbenchController(session);
          final store = WorkbenchLocaleStore(initial: StudioUiLocale.zhHans);
          addTearDown(store.dispose);

          await tester.pumpWidget(
            _host(
              localeStore: store,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  BackgroundTaskPipelinePanel(controller: controller),
                  BackgroundTaskCenterPanel(
                    controller: controller,
                    onClose: () {},
                  ),
                  const DraftSaveStatusPill(
                    state: DraftSavePillState.saved,
                  ),
                  SizedBox(
                    height: 360,
                    child: Stack(children: [CompactInspectorDrawer(
                      maxHeight: 360,
                      onClose: () {},
                      child: const SizedBox.shrink(),
                    )]),
                  ),
                ],
              ),
            ),
          );
          await tester.pumpAndSettle();

          for (final loc in <StudioUiLocale>[
            StudioUiLocale.en,
            StudioUiLocale.ja,
            StudioUiLocale.es,
            StudioUiLocale.ar,
            StudioUiLocale.zhHans,
          ]) {
            store.selectLocale(loc);
            await tester.pumpAndSettle();

            final themeBtn = tester.widget<IconButton>(
              find.byKey(CompactInspectorDrawer.themeToggleKey),
            );
            if (loc == StudioUiLocale.en ||
                loc == StudioUiLocale.es ||
                loc == StudioUiLocale.ar) {
              _assertNoCjkInVisibleText(tester, loc.name);
              expect(
                _cjkRegex.hasMatch(themeBtn.tooltip ?? ''),
                isFalse,
                reason:
                    'Compact drawer theme tooltip leaked CJK in ${loc.name}: ${themeBtn.tooltip}',
              );
            }
            if (loc == StudioUiLocale.zhHans) {
              expect(themeBtn.tooltip, '外观主题');
            }
          }
        },
      );

      testWidgets(
        'T3: Arabic RTL flips outer directionality while 4 permanent pure-technical LTR guards stay LTR',
        (tester) async {
          await tester.binding.setSurfaceSize(const Size(1280, 960));
          addTearDown(() => tester.binding.setSurfaceSize(null));

          final session = DesktopWorkbenchSession();
          addTearDown(session.dispose);
          final controller = ProfessionalWorkbenchController(session);
          final store = WorkbenchLocaleStore(initial: StudioUiLocale.ar);
          addTearDown(store.dispose);

          await tester.pumpWidget(
            _host(
              localeStore: store,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  BackgroundTaskPipelinePanel(controller: controller),
                  BackgroundTaskCenterPanel(
                    controller: controller,
                    onClose: () {},
                  ),
                  const DraftSaveStatusPill(
                    state: DraftSavePillState.idle,
                  ),
                  SizedBox(
                    height: 360,
                    child: Stack(children: [CompactInspectorDrawer(
                      maxHeight: 360,
                      onClose: () {},
                      child: const SizedBox.shrink(),
                    )]),
                  ),
                ],
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(store.chromeDirection, TextDirection.rtl);
          for (final key in const <Key>[
            Key('a51_task_pipeline_technical_ltr'),
            Key('a51_task_center_technical_ltr'),
            Key('a51_draft_save_pill_technical_ltr'),
            Key('a51_compact_drawer_technical_ltr'),
          ]) {
            final finder = find.byKey(key);
            expect(finder, findsOneWidget, reason: 'Missing LTR guard $key');
            final dir = tester.widget<Directionality>(finder);
            expect(dir.textDirection, TextDirection.ltr);
          }
        },
      );

      testWidgets(
        'T4: Arabic RTL x lightStudio & highContrastLight across 3 viewports render zero overflow',
        (tester) async {
          final session = DesktopWorkbenchSession();
          addTearDown(session.dispose);
          final controller = ProfessionalWorkbenchController(session);
          final store = WorkbenchLocaleStore(initial: StudioUiLocale.ar);
          addTearDown(store.dispose);

          for (final skin in const <EditingBaySkinMode>[
            EditingBaySkinMode.lightStudio,
            EditingBaySkinMode.highContrastLight,
          ]) {
            final theme = EditingBayThemeController(
              initial: EditingBayThemePreferences(
                skinMode: skin,
                accentPreset: EditingBayAccentPreset.amber,
              ),
            );
            addTearDown(theme.dispose);

            for (final size in const <Size>[
              Size(390, 844),
              Size(844, 600),
              Size(1280, 900),
            ]) {
              await tester.binding.setSurfaceSize(size);
              await tester.pumpWidget(
                _host(
                  localeStore: store,
                  themeController: theme,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      BackgroundTaskPipelinePanel(controller: controller),
                      BackgroundTaskCenterPanel(
                        controller: controller,
                        onClose: () {},
                      ),
                      const DraftSaveStatusPill(
                        state: DraftSavePillState.saved,
                      ),
                      SizedBox(
                        height: 320,
                        child: Stack(children: [CompactInspectorDrawer(
                          maxHeight: 320,
                          onClose: () {},
                          child: const SizedBox.shrink(),
                        )]),
                      ),
                    ],
                  ),
                ),
              );
              await tester.pumpAndSettle();
              expect(
                tester.takeException(),
                isNull,
                reason: 'Overflow/exception for $skin @ $size',
              );
            }
          }
          await tester.binding.setSurfaceSize(null);
        },
      );

      test(
        'T5: zero non-comment hardcoded Chinese remains in all 4 target source files',
        () {
          const targets = <String>[
            'lib/background_task_pipeline_panel.dart',
            'lib/background_task_center_panel.dart',
            'lib/draft_save_status_pill.dart',
            'lib/compact_workbench_drawer.dart',
          ];
          for (final path in targets) {
            final lines = File(path).readAsLinesSync();
            final hits = <String>[];
            for (var i = 0; i < lines.length; i++) {
              final trimmed = lines[i].trim();
              if (trimmed.isEmpty ||
                  trimmed.startsWith('//') ||
                  trimmed.startsWith('///') ||
                  trimmed.startsWith('/*') ||
                  trimmed.startsWith('*')) {
                continue;
              }
              if (_cjkRegex.hasMatch(trimmed)) {
                hits.add('${i + 1}: $trimmed');
              }
            }
            expect(
              hits,
              isEmpty,
              reason:
                  'Non-comment CJK found in $path:\n${hits.take(10).join('\n')}',
            );
          }
        },
      );

      test(
        'T6: Web-safe, commercial redlines & zero runtimeType.toString across all 5 A51 source files',
        () {
          const files = <String>[
            'lib/workbench_task_pipeline_chrome_4panels_i18n.dart',
            'lib/background_task_pipeline_panel.dart',
            'lib/background_task_center_panel.dart',
            'lib/draft_save_status_pill.dart',
            'lib/compact_workbench_drawer.dart',
          ];
          const banned = <String>[
            'dart:io',
            'dart:ffi',
            'dart:isolate',
            'dart:html',
            'package:flutter/material.dart',
            'package:studio_sdk/studio_sdk.dart',
            'Color(0x',
            'showDialog',
            'AlertDialog',
            'SimpleDialog',
            'showModalBottomSheet',
            'DateTime.now',
            'Timer.',
            'runtimeType.toString',
            '剪映式',
          ];
          for (final path in files) {
            final file = File(path);
            expect(file.existsSync(), isTrue, reason: 'Missing file $path');
            final codeOnly = file
                .readAsLinesSync()
                .where((l) => !l.trimLeft().startsWith('//'))
                .join('\n');
            for (final token in banned) {
              expect(
                codeOnly,
                isNot(contains(token)),
                reason: 'Forbidden token "$token" found in $path',
              );
            }
          }
        },
      );

      testWidgets(
        'T7: R3 blockers — task reasons, draft system details/notices, narrow LTR clock & filename classification',
        (tester) async {
          await tester.binding.setSurfaceSize(const Size(1280, 900));
          addTearDown(() => tester.binding.setSurfaceSize(null));

          // Blocker 5: filenames containing "error" must NOT trigger false error state.
          expect(
            draftSavePillStateForText('已保存：error.mp4'),
            DraftSavePillState.saved,
          );
          expect(
            draftSavePillStateForText('保存失败；编辑仍在内存'),
            DraftSavePillState.error,
          );

          // Blocker 2: all system reasons from task_center_view_model & SchedulerThrottleReason
          const systemReasons = <String>[
            '工程已改，需重新入队（不会静默重导）',
            '导出失败：DISK_FULL',
            '智能缓存命中',
            '失败：OOM；请返回原功能重新触发',
            '播放中已暂停后台任务',
            '正在播放，后台作业已暂停或降并发',
            '可用磁盘预算不足，已自动暂停',
            '等待依赖失败：代理预渲染（job-1）',
            '等待前置任务：代理预渲染（job-2）',
            '等待资源互斥：GPU / 神经网络',
          ];
          for (final loc in const <StudioUiLocale>[
            StudioUiLocale.en,
            StudioUiLocale.es,
            StudioUiLocale.ar,
          ]) {
            final strings = A51TaskPipelineStrings(loc);
            for (final raw in systemReasons) {
              final translated = strings.localizeDynamicText(
                raw,
                fallbackKind: 'reason',
              );
              expect(
                _cjkRegex.hasMatch(translated),
                isFalse,
                reason: 'Reason "$raw" leaked CJK in ${loc.name}: "$translated"',
              );
            }
            // Unknown custom reasons remain verbatim.
            expect(
              strings.localizeDynamicText(
                'CustomRunnerNote#42',
                fallbackKind: 'reason',
              ),
              'CustomRunnerNote#42',
            );
          }

          // Blocker 3 & Blocker 4: DraftSaveStatusPill live-translates system details & notices,
          // keeps custom text verbatim, and wraps ONLY pure numeric clock inside a45-draft-pill-technical-ltr.
          final store = WorkbenchLocaleStore(initial: StudioUiLocale.zhHans);
          addTearDown(store.dispose);

          await tester.pumpWidget(
            _host(
              localeStore: store,
              child: DraftSaveStatusPill(
                state: DraftSavePillState.error,
                lastSavedAt: DateTime(2027, 1, 1, 7, 45, 12),
                detail: '保存失败；编辑仍在内存',
                portabilityNotice: '当前草稿不可跨端迁移',
              ),
            ),
          );
          await tester.pumpAndSettle();

          for (final loc in const <StudioUiLocale>[
            StudioUiLocale.en,
            StudioUiLocale.es,
            StudioUiLocale.ar,
            StudioUiLocale.zhHans,
          ]) {
            store.selectLocale(loc);
            await tester.pumpAndSettle();

            final clockGuard = tester.widget<Directionality>(
              find.byKey(const Key('a45-draft-pill-technical-ltr')),
            );
            expect(clockGuard.textDirection, TextDirection.ltr);
            final clockText = tester.widget<Text>(
              find.descendant(
                of: find.byKey(const Key('a45-draft-pill-technical-ltr')),
                matching: find.byType(Text),
              ),
            );
            expect(clockText.data, '07:45:12');

            if (loc != StudioUiLocale.zhHans) {
              _assertNoCjkInVisibleText(tester, 'draft-pill-${loc.name}');
            } else {
              expect(find.text('保存失败；编辑仍在内存'), findsOneWidget);
              expect(find.text('当前草稿不可跨端迁移'), findsOneWidget);
            }
          }

          // Custom unknown detail stays verbatim in English.
          expect(
            A51DraftSavePillStrings.localizeDetailOrNotice(
              StudioUiLocale.en,
              'CustomDraftNote#7',
            ),
            'CustomDraftNote#7',
          );
        },
      );
    },
  );
}
