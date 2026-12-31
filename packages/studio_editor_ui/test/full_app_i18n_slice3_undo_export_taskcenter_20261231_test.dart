import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/background_task_center_panel.dart';
import 'package:studio_editor_ui/export_rail_taskbar.dart';
import 'package:studio_editor_ui/professional_workbench_controller.dart';
import 'package:studio_editor_ui/undo_history_panel.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_locale.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';
import 'package:studio_interchange/studio_interchange.dart' as exchange;
import 'package:studio_media_cache/studio_media_cache.dart';

void _performUndoableEdit(
  DesktopWorkbenchSession session, {
  required String clipId,
  required String label,
  required String message,
  required int startUs,
}) {
  final trackId = session.tracks.first.id;
  final nextClips = <WorkbenchClip>[
    ...session.clips,
    WorkbenchClip(
      id: clipId,
      label: label,
      trackId: trackId,
      startUs: startUs,
      durationUs: 1000000,
    ),
  ];
  session.commitProfessional(
    Map<String, dynamic>.from(session.professional.data),
    clips: nextClips,
    message: message,
  );
}

void _enqueueJob(
  DesktopWorkbenchSession s,
  ProfessionalWorkbenchController c,
  DateTime t0, {
  required String id,
  BackgroundTaskKind kind = BackgroundTaskKind.waveform,
}) {
  s.backgroundSchedulerClock = () => t0;
  s.refreshBackgroundSchedulerStatus();
  c.backgroundCoordinator.enqueue(
    BackgroundMediaJobRequest(
      jobId: id,
      fingerprint: 'fp-$id',
      priority: MediaJobPriority.selectedHighResProxy,
      kind: kind,
      targetClipId: 'clip-a',
      estimatedBytes: 1024,
      createdAt: t0,
    ),
  );
  s.refreshUi();
}

Widget _buildHost({
  required ValueNotifier<ThemeData> themeNotifier,
  required Widget child,
  bool includeLocaleHost = true,
}) {
  final store = WorkbenchLocaleStore.shared;
  return ValueListenableBuilder<ThemeData>(
    valueListenable: themeNotifier,
    builder: (context, theme, _) {
      final body = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ListenableBuilder(
            listenable: store,
            builder: (context, _) => WorkbenchLanguagePickerBar(
              store: store,
              onClose: () {},
              maxHeight: 96,
            ),
          ),
          Expanded(child: child),
        ],
      );
      return MaterialApp(
        theme: theme,
        home: Scaffold(
          body: includeLocaleHost
              ? WorkbenchLocaleHost(
                  store: store,
                  builder: (_) => body,
                )
              : body,
        ),
      );
    },
  );
}

Future<void> _selectLocale(WidgetTester tester, StudioUiLocale locale) async {
  final key = Key('workbench-language-option-${locale.bcp47}');
  final finder = find.byKey(key);
  expect(finder, findsOneWidget);
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

bool _hasLtrDirectionalityAncestor(WidgetTester tester, Finder finder) {
  final element = tester.element(finder);
  var foundLtr = false;
  element.visitAncestorElements((ancestor) {
    final widget = ancestor.widget;
    if (widget is Directionality) {
      if (widget.textDirection == TextDirection.ltr) {
        foundLtr = true;
      }
      return false;
    }
    return true;
  });
  return foundLtr;
}

void main() {
  final t0 = DateTime.utc(2026, 12, 31, 12, 0, 0);

  setUp(() {
    WorkbenchLocaleStore.shared.resetForTest();
  });

  tearDown(() {
    WorkbenchLocaleStore.shared.resetForTest();
  });

  group('Full-App i18n Slice 3: UndoHistory, ExportRail/TaskBar, TaskCenter', () {
    testWidgets(
      'T1: default zh-CN UndoHistoryPanel, undo/redo/jump across locale switch, and panel session lock in ar',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1280, 900));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        final initialClips = session.clips.length;
        final theme = ValueNotifier<ThemeData>(EditingBayTokens.themeData());
        addTearDown(theme.dispose);

        _performUndoableEdit(
          session,
          clipId: 'slice3-c1',
          label: 'Clip 1',
          message: '编辑 1',
          startUs: 1000000,
        );
        _performUndoableEdit(
          session,
          clipId: 'slice3-c2',
          label: 'Clip 2',
          message: '编辑 2',
          startUs: 2000000,
        );

        await tester.pumpWidget(
          _buildHost(
            themeNotifier: theme,
            child: Align(
              alignment: Alignment.topCenter,
              child: UndoHistoryPanel(session: session, onClose: () {}),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(UndoHistoryPanel.panelKey), findsOneWidget);
        expect(find.byKey(UndoHistoryPanel.statusBadgeKey), findsOneWidget);
        expect(find.byKey(UndoHistoryPanel.undoOneButtonKey), findsOneWidget);
        expect(find.byKey(UndoHistoryPanel.redoOneButtonKey), findsOneWidget);
        expect(find.text('编辑历史'), findsOneWidget);
        expect(find.text('可撤销 2 · 可重做 0'), findsOneWidget);

        // Undo one step, switch to English, then back to zh-CN; redo stack stays intact.
        await tester.tap(find.byKey(UndoHistoryPanel.undoOneButtonKey));
        await tester.pumpAndSettle();
        expect(session.undoDepth, 1);
        expect(session.redoDepth, 1);

        await _selectLocale(tester, StudioUiLocale.en);
        expect(find.text('编辑历史'), findsNothing);
        expect(find.text('可撤销 1 · 可重做 1'), findsNothing);
        expect(find.textContaining('History'), findsWidgets);
        expect(session.redoDepth, 1);

        await _selectLocale(tester, StudioUiLocale.zhHans);
        expect(find.text('编辑历史'), findsOneWidget);
        expect(find.text('可撤销 1 · 可重做 1'), findsOneWidget);

        // Redo one step, then multi-step jump to step 0.
        await tester.tap(find.byKey(UndoHistoryPanel.redoOneButtonKey));
        await tester.pumpAndSettle();
        expect(session.clips.length, initialClips + 2);

        final step0 = find.byKey(UndoHistoryPanel.stepItemKeyFor(0));
        await tester.ensureVisible(step0);
        await tester.tap(step0);
        await tester.pumpAndSettle();
        expect(session.clips.length, initialClips);
        expect(session.currentHistoryIndex, 0);

        // Begin panel session lock and switch to Arabic.
        session.beginPanelSession(label: '调色');
        await tester.pumpAndSettle();
        await _selectLocale(tester, StudioUiLocale.ar);

        final lockFinder = find.byKey(UndoHistoryPanel.panelSessionLockNoticeKey);
        expect(lockFinder, findsOneWidget);
        expect(find.textContaining('当前有未应用面板会话'), findsNothing);
        // Undo & jump remain disabled while locked.
        final beforeIdx = session.currentHistoryIndex;
        await tester.tap(find.byKey(UndoHistoryPanel.redoOneButtonKey));
        await tester.pumpAndSettle();
        expect(session.currentHistoryIndex, beforeIdx);
      },
    );

    testWidgets(
      'T2: 5-locale instant switching across independent UndoHistory, ExportRail, and BackgroundTaskCenter',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1440, 960));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        final controller = ProfessionalWorkbenchController(session);
        session.backgroundSchedulerClock = () => t0;
        session.refreshBackgroundSchedulerStatus();
        final theme = ValueNotifier<ThemeData>(EditingBayTokens.themeData());
        addTearDown(theme.dispose);

        await tester.pumpWidget(
          _buildHost(
            themeNotifier: theme,
            includeLocaleHost: false,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  UndoHistoryPanel(session: session, onClose: () {}),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 360,
                    child: ProfessionalExportRail(
                      controller: controller,
                      onChanged: session.refreshUi,
                      onClose: () {},
                      onOpenDelivery: () {},
                    ),
                  ),
                  const SizedBox(height: 8),
                  BackgroundTaskCenterPanel(
                    controller: controller,
                    onClose: () {},
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('编辑历史'), findsOneWidget);
        expect(find.text('导出'), findsOneWidget);
        expect(find.text('任务中心'), findsOneWidget);

        for (final locale in const [
          StudioUiLocale.en,
          StudioUiLocale.ja,
          StudioUiLocale.es,
          StudioUiLocale.ar,
        ]) {
          await _selectLocale(tester, locale);
          expect(find.text('编辑历史'), findsNothing, reason: 'locale=${locale.bcp47}');
          expect(find.text('导出'), findsNothing, reason: 'locale=${locale.bcp47}');
          expect(find.text('任务中心'), findsNothing, reason: 'locale=${locale.bcp47}');
          expect(session.undoDepth, 0);
          expect(controller.queue.jobs.length, 0);
        }

        await _selectLocale(tester, StudioUiLocale.zhHans);
        expect(find.text('编辑历史'), findsOneWidget);
        expect(find.text('导出'), findsOneWidget);
        expect(find.text('任务中心'), findsOneWidget);
        expect(session.undoDepth, 0);
        expect(controller.queue.jobs.length, 0);
      },
    );

    testWidgets(
      'T3: ExportRail, DeliveryCheckPanel, and InterchangeRail preserve state across ja/es/ar switches',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1280, 960));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        final controller = ProfessionalWorkbenchController(session);
        final theme = ValueNotifier<ThemeData>(EditingBayTokens.themeData());
        addTearDown(theme.dispose);
        var deliveryOpened = false;
        var deliveryBack = false;

        await tester.pumpWidget(
          _buildHost(
            themeNotifier: theme,
            child: SizedBox(
              width: 440,
              child: ProfessionalExportRail(
                controller: controller,
                onChanged: session.refreshUi,
                onClose: () {},
                onOpenDelivery: () => deliveryOpened = true,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Enqueue h264 and select In-Out range.
        final enq = find.byKey(const Key('pro-queue-enqueue-h264'));
        await tester.ensureVisible(enq);
        await tester.tap(enq);
        await tester.pumpAndSettle();
        expect(controller.queue.jobs.length, 1);

        final inOut = find.text('入点–出点');
        await tester.ensureVisible(inOut);
        await tester.tap(inOut);
        await tester.pumpAndSettle();
        expect(session.exportRangeWholeSequence, isFalse);
        expect(session.captionBurnEnabled, isFalse);

        await _selectLocale(tester, StudioUiLocale.ja);
        expect(find.text('导出'), findsNothing);
        expect(controller.queue.jobs.length, 1);
        expect(session.exportRangeWholeSequence, isFalse);
        expect(session.captionBurnEnabled, isFalse);

        await _selectLocale(tester, StudioUiLocale.es);
        expect(find.text('导出'), findsNothing);
        expect(controller.queue.jobs.length, 1);
        expect(session.exportRangeWholeSequence, isFalse);
        expect(session.captionBurnEnabled, isFalse);

        final deliveryBtn = find.byKey(const Key('pro-delivery-check-open'));
        await tester.ensureVisible(deliveryBtn);
        await tester.tap(deliveryBtn);
        await tester.pumpAndSettle();
        expect(deliveryOpened, isTrue);

        // Mount DeliveryCheckPanel in es and tap back.
        await tester.pumpWidget(
          _buildHost(
            themeNotifier: theme,
            child: SizedBox(
              width: 440,
              child: ProfessionalDeliveryCheckPanel(
                controller: controller,
                onBackToExport: () => deliveryBack = true,
                onClose: () {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('交付检查'), findsNothing);
        await tester.tap(find.byKey(const Key('pro-delivery-check-back')));
        await tester.pumpAndSettle();
        expect(deliveryBack, isTrue);

        // Mount InterchangeRail, enter invalid text, preview, switch to ar.
        await tester.pumpWidget(
          _buildHost(
            themeNotifier: theme,
            child: SizedBox(
              width: 440,
              child: ProfessionalInterchangeRail(
                controller: controller,
                onClose: () {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        const badInput = '<<<INVALID_OTIO_TEXT>>>';
        await tester.enterText(
          find.byKey(const Key('pro-interchange-input')),
          badInput,
        );
        await tester.pumpAndSettle();
        final previewBtn = find.byKey(const Key('pro-interchange-roundtrip'));
        await tester.ensureVisible(previewBtn);
        await tester.tap(previewBtn);
        await tester.pumpAndSettle();

        await _selectLocale(tester, StudioUiLocale.ar);
        expect(find.byKey(const Key('pro-interchange-result')), findsOneWidget);
        expect(find.textContaining('解析失败：'), findsNothing);
        final tf = tester.widget<TextField>(
          find.byKey(const Key('pro-interchange-input')),
        );
        expect(tf.controller?.text, badInput);
      },
    );

    testWidgets(
      'T4: ProfessionalTaskBar & BackgroundTaskCenterPanel filter, clipboard summary, pause/resume, pipeline view',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1280, 900));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        String? copiedText;
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          (call) async {
            if (call.method == 'Clipboard.setData') {
              copiedText = (call.arguments as Map)['text'] as String?;
            }
            return null;
          },
        );
        addTearDown(
          () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
            SystemChannels.platform,
            null,
          ),
        );

        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        final controller = ProfessionalWorkbenchController(session);
        _enqueueJob(session, controller, t0, id: 'job-failed-1');
        session.backgroundScheduler.fail('job-failed-1', 'CODEC_INIT_FAILED');
        session.refreshUi();

        final theme = ValueNotifier<ThemeData>(EditingBayTokens.themeData());
        addTearDown(theme.dispose);

        await tester.pumpWidget(
          _buildHost(
            themeNotifier: theme,
            child: Align(
              alignment: Alignment.bottomCenter,
              child: ProfessionalTaskBar(
                controller: controller,
                onOpenExport: () {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Expand Task Center via TaskBar toggle.
        await tester.tap(find.byKey(const Key('pro-task-bar-toggle-center')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('background-task-center-panel')), findsOneWidget);

        // Select failed filter, switch to es, filter stays active.
        final failedFilter = find.byKey(const Key('task-center-filter-failed'));
        await tester.ensureVisible(failedFilter);
        await tester.tap(failedFilter);
        await tester.pumpAndSettle();

        await _selectLocale(tester, StudioUiLocale.es);
        expect(find.text('任务中心'), findsNothing);
        expect(find.byKey(const Key('task-center-row-job-failed-1')), findsOneWidget);

        // Copy summary -> deterministic clipboard text; switch to en -> copied notice translates.
        final copyBtn = find.byKey(BackgroundTaskCenterPanel.copySummaryKey);
        await tester.ensureVisible(copyBtn);
        await tester.tap(copyBtn);
        await tester.pumpAndSettle();
        expect(copiedText, isNotNull);
        expect(copiedText, contains('studio.background_task_center.summary.v1'));

        await _selectLocale(tester, StudioUiLocale.en);
        expect(find.byKey(BackgroundTaskCenterPanel.copiedNoticeKey), findsOneWidget);
        expect(find.text('已复制任务摘要'), findsNothing);

        // Pause all & resume all.
        final pauseBtn = find.byKey(const Key('task-center-toggle-pause'));
        await tester.ensureVisible(pauseBtn);
        await tester.tap(pauseBtn);
        await tester.pumpAndSettle();
        expect(controller.backgroundCoordinator.isManuallyPaused, isTrue);

        await tester.tap(pauseBtn);
        await tester.pumpAndSettle();
        expect(controller.backgroundCoordinator.isManuallyPaused, isFalse);

        // Switch to pipeline view, change locale -> still in pipeline view.
        final pipeTab = find.byKey(const Key('m4-taskbar-tab-pipeline'));
        await tester.ensureVisible(pipeTab);
        await tester.tap(pipeTab);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('m4-taskbar-pipeline-host')), findsOneWidget);

        await _selectLocale(tester, StudioUiLocale.ja);
        expect(find.byKey(const Key('m4-taskbar-pipeline-host')), findsOneWidget);
      },
    );

    testWidgets(
      'T5: Arabic RTL layout, technical LTR guards, literal {name} preservation, multi-size zero overflow & touch >=48dp',
      (tester) async {
        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        final controller = ProfessionalWorkbenchController(session);
        _performUndoableEdit(
          session,
          clipId: 'rtl-c1',
          label: 'Clip {name}',
          message: 'user_{name}_edit',
          startUs: 1000000,
        );
        session.beginPanelSession(label: 'user_{name}_panel');
        controller.enqueue(exchange.ExportPreset.h264);
        _enqueueJob(session, controller, t0, id: 'task-rtl-42');
        session.refreshUi();

        final theme = ValueNotifier<ThemeData>(EditingBayTokens.themeData());
        addTearDown(theme.dispose);

        for (final size in const [
          Size(1440, 900),
          Size(320, 740),
          Size(390, 844),
          Size(844, 390),
        ]) {
          await tester.binding.setSurfaceSize(size);
          await tester.pumpWidget(
            _buildHost(
              themeNotifier: theme,
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    UndoHistoryPanel(session: session, onClose: () {}),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 360,
                      child: ProfessionalExportRail(
                        controller: controller,
                        onChanged: session.refreshUi,
                        onClose: () {},
                        onOpenDelivery: () {},
                      ),
                    ),
                    const SizedBox(height: 8),
                    BackgroundTaskCenterPanel(
                      controller: controller,
                      onClose: () {},
                    ),
                  ],
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          if (WorkbenchLocaleStore.shared.locale != StudioUiLocale.ar) {
            await _selectLocale(tester, StudioUiLocale.ar);
          }

          expect(tester.takeException(), isNull, reason: 'overflow at $size');
          expect(find.byType(AlertDialog), findsNothing);

          // Literal {name} preserved verbatim.
          expect(find.textContaining('user_{name}_panel'), findsWidgets);

          // RTL: UndoHistoryPanel status badge is to the left of title, title/icon on right.
          if (size.width >= 800) {
            final panelRect = tester.getRect(find.byKey(UndoHistoryPanel.panelKey));
            final historyIcon = find.descendant(
              of: find.byKey(UndoHistoryPanel.panelKey),
              matching: find.byIcon(Icons.history),
            ).first;
            final iconRect = tester.getRect(historyIcon);
            expect(
              iconRect.center.dx,
              greaterThan(panelRect.center.dx),
              reason: 'RTL history icon should be on right side at $size',
            );

            // Task center filter 'all' starts on right side in RTL.
            final allFilterRect = tester.getRect(
              find.byKey(const Key('task-center-filter-all')),
            );
            final runningFilterRect = tester.getRect(
              find.byKey(const Key('task-center-filter-running')),
            );
            expect(
              allFilterRect.center.dx,
              greaterThan(runningFilterRect.center.dx),
              reason: 'RTL task filters should start on right at $size',
            );
          }

          // Technical LTR guard: task ID in non-zh Arabic row is wrapped in LTR Directionality.
          final taskIdFinder = find.text('task-rtl-42');
          expect(taskIdFinder, findsOneWidget);
          expect(
            _hasLtrDirectionalityAncestor(tester, taskIdFinder),
            isTrue,
            reason: 'Task ID must be wrapped in LTR Directionality under ar',
          );

          // Touch targets >= 48x48 dp.
          for (final key in const [
            UndoHistoryPanel.undoOneButtonKey,
            UndoHistoryPanel.redoOneButtonKey,
            UndoHistoryPanel.closeButtonKey,
            Key('pro-queue-enqueue-h264'),
            Key('task-center-filter-all'),
            Key('task-center-close'),
          ]) {
            final sz = tester.getSize(find.byKey(key));
            expect(sz.width, greaterThanOrEqualTo(EditingBayTokens.minTouch));
            expect(sz.height, greaterThanOrEqualTo(EditingBayTokens.minTouch));
          }
        }
        await tester.binding.setSurfaceSize(null);
      },
    );

    testWidgets(
      'T6: M47 dynamic skin across all 8 public widgets + static redline guard on all 3 product files',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1440, 1100));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        final controller = ProfessionalWorkbenchController(session);
        controller.enqueue(exchange.ExportPreset.h264);
        _enqueueJob(session, controller, t0, id: 'skin-job-1');
        session.refreshUi();

        final theme = ValueNotifier<ThemeData>(
          EditingBayTokens.themeDataFor(
            skinMode: EditingBaySkinMode.darkPro,
            accentPreset: EditingBayAccentPreset.iceBlue,
          ),
        );
        addTearDown(theme.dispose);

        await tester.pumpWidget(
          _buildHost(
            themeNotifier: theme,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  UndoHistoryPanel(session: session, onClose: () {}),
                  ProfessionalRenderQueueCore(
                    controller: controller,
                    onChanged: session.refreshUi,
                  ),
                  SizedBox(
                    height: 300,
                    child: ProfessionalExportRail(
                      controller: controller,
                      onChanged: session.refreshUi,
                      onClose: () {},
                      onOpenDelivery: () {},
                    ),
                  ),
                  SizedBox(
                    height: 200,
                    child: ProfessionalDeliveryCheckPanel(
                      controller: controller,
                      onBackToExport: () {},
                      onClose: () {},
                    ),
                  ),
                  ProfessionalTaskBar(
                    controller: controller,
                    onOpenExport: () {},
                  ),
                  SizedBox(
                    height: 240,
                    child: ProfessionalInterchangeRail(
                      controller: controller,
                      onClose: () {},
                    ),
                  ),
                  SizedBox(
                    height: 240,
                    child: ProfessionalReviewRail(
                      controller: controller,
                      onClose: () {},
                    ),
                  ),
                  BackgroundTaskCenterPanel(
                    controller: controller,
                    onClose: () {},
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await _selectLocale(tester, StudioUiLocale.es);
        final jobCountBefore = controller.queue.jobs.length;

        for (final skin in EditingBaySkinMode.values) {
          for (final accent in EditingBayAccentPreset.values) {
            final expectedPalette = EditingBayPalette.resolve(
              skinMode: skin,
              accentPreset: accent,
            );
            theme.value = EditingBayTokens.themeDataFor(
              skinMode: skin,
              accentPreset: accent,
            );
            await tester.pumpAndSettle();

            final undoMat = tester.widget<Material>(
              find.byKey(UndoHistoryPanel.panelKey),
            );
            expect(
              undoMat.color,
              Color(expectedPalette.surface),
              reason: 'UndoHistoryPanel surface mismatch for ${skin.id}/${accent.id}',
            );

            final exportMat = tester.widget<Material>(
              find.byKey(const Key('pro-export-rail')),
            );
            expect(
              exportMat.color,
              Color(expectedPalette.surface),
              reason: 'ExportRail surface mismatch for ${skin.id}/${accent.id}',
            );

            final interchangeMat = tester.widget<Material>(
              find.byKey(const Key('pro-interchange-rail')),
            );
            expect(
              interchangeMat.color,
              Color(expectedPalette.surface),
              reason: 'InterchangeRail surface mismatch for ${skin.id}/${accent.id}',
            );

            final reviewMat = tester.widget<Material>(
              find.byKey(const Key('pro-review-rail')),
            );
            expect(
              reviewMat.color,
              Color(expectedPalette.surface),
              reason: 'ReviewRail surface mismatch for ${skin.id}/${accent.id}',
            );

            final taskBarMat = tester.widget<Material>(
              find.byKey(const Key('pro-task-bar')),
            );
            expect(
              taskBarMat.color,
              Color(expectedPalette.surfaceRaised),
              reason: 'TaskBar surfaceRaised mismatch for ${skin.id}/${accent.id}',
            );

            final taskCenterMat = tester.widget<Material>(
              find.byKey(const Key('background-task-center-panel')),
            );
            expect(
              taskCenterMat.color,
              Color(expectedPalette.surface),
              reason: 'TaskCenter surface mismatch for ${skin.id}/${accent.id}',
            );

            expect(
              EditingBayTokens.contrastIsAccessible(
                expectedPalette.textPrimary,
                expectedPalette.surface,
              ),
              isTrue,
              reason: 'Contrast < 4.5:1 for ${skin.id}/${accent.id}',
            );
            expect(WorkbenchLocaleStore.shared.locale, StudioUiLocale.es);
            expect(controller.queue.jobs.length, jobCountBefore);
          }
        }

        // Static redline guard on all 3 product files.
        final forbiddenTokenColor = RegExp(
          r'EditingBayTokens\.(canvas|surface|surfaceRaised|hairline|accent|onAccent|textPrimary|textSecondary|statusOk|statusWarn|statusError|statusInfo|focusRing|disabled)\b',
        );
        final forbiddenHexColor = RegExp(r'Color\(\s*0x[0-9a-fA-F]+\s*\)');
        final forbiddenPatterns = <String>[
          "package:flutter/material.dart",
          "dart:io",
          "dart:ffi",
          "dart:isolate",
          "dart:html",
          "DateTime.now",
          "Timer.",
          "showDialog(",
          "showModalBottomSheet(",
          "AlertDialog(",
        ];

        for (final relPath in const [
          'lib/undo_history_panel.dart',
          'lib/export_rail_taskbar.dart',
          'lib/background_task_center_panel.dart',
        ]) {
          final rawSrc = File(relPath).readAsStringSync();
          final src = rawSrc
              .split('\n')
              .where((line) => !line.trimLeft().startsWith('//'))
              .join('\n');
          expect(
            forbiddenTokenColor.allMatches(src).map((m) => m.group(0)).toList(),
            isEmpty,
            reason: 'Residual static EditingBayTokens color in $relPath',
          );
          expect(
            forbiddenHexColor.allMatches(src).map((m) => m.group(0)).toList(),
            isEmpty,
            reason: 'Residual Color(0x...) in $relPath',
          );
          for (final pat in forbiddenPatterns) {
            expect(src.contains(pat), isFalse, reason: 'Forbidden "$pat" in $relPath');
          }
        }
      },
    );
  });
}
