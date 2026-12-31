import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/background_task_pipeline_panel.dart';
import 'package:studio_editor_ui/inspector_basic_color_mix_controls.dart';
import 'package:studio_editor_ui/play_presentation_host.dart';
import 'package:studio_editor_ui/professional_workbench_controller.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_locale.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_i18n_a11y/studio_i18n_a11y.dart';
import 'package:studio_media_cache/studio_media_cache.dart';

enum _M63DecoyLocale { a, b, c, d, e }

class _M63DecoyNotifier extends ChangeNotifier {
  final _M63DecoyLocale locale = _M63DecoyLocale.values[3]; // index 3 == es
}

class _M63DecoyScope extends InheritedNotifier<_M63DecoyNotifier> {
  const _M63DecoyScope({
    required _M63DecoyNotifier notifier,
    required super.child,
  }) : super(notifier: notifier);
}

final DateTime _m63T0 = DateTime.utc(2027, 1, 1, 0, 0, 0);

void _seedNonEmptyTasks(
  DesktopWorkbenchSession session,
  ProfessionalWorkbenchController controller,
) {
  session.backgroundSchedulerClock = () => _m63T0;
  session.refreshBackgroundSchedulerStatus();
  controller.backgroundCoordinator.enqueue(
    BackgroundMediaJobRequest(
      jobId: 'm63-job-wave',
      fingerprint: 'fp-m63-wave',
      priority: MediaJobPriority.selectedHighResProxy,
      kind: BackgroundTaskKind.waveform,
      targetClipId: 'clip-a',
      estimatedBytes: 512,
      createdAt: _m63T0,
    ),
  );
  controller.backgroundCoordinator.enqueue(
    BackgroundMediaJobRequest(
      jobId: 'm63-job-stale',
      fingerprint: 'fp-m63-stale',
      priority: MediaJobPriority.selectedHighResProxy,
      kind: BackgroundTaskKind.waveform,
      targetClipId: 'clip-a',
      estimatedBytes: 512,
      createdAt: _m63T0,
    ),
  );
  session.backgroundScheduler.complete('m63-job-stale');
  session.backgroundScheduler.invalidateByDomain(
    const ChangeEvent(
      domain: ChangeDomain.audioSourceOrStem,
      affectedClipIds: {'clip-a'},
      reason: '音频增益曲线已调整',
    ),
  );
  session.refreshUi();
}

Widget _wrap({
  WorkbenchLocaleStore? localeStore,
  EditingBayThemeController? themeController,
  required Widget child,
  Size viewport = const Size(1280, 800),
}) {
  Widget app(ThemeData theme) {
    final body = MediaQuery(
      data: MediaQueryData(size: viewport),
      child: Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(12),
          child: SizedBox(width: viewport.width - 24, child: child),
        ),
      ),
    );
    if (localeStore == null) {
      return MaterialApp(
        theme: theme,
        themeAnimationDuration: Duration.zero,
        home: body,
      );
    }
    return WorkbenchLocaleScope(
      store: localeStore,
      child: ListenableBuilder(
        listenable: localeStore,
        builder: (context, _) => MaterialApp(
          theme: theme,
          themeAnimationDuration: Duration.zero,
          home: Directionality(
            textDirection: localeStore.locale == StudioUiLocale.ar
                ? TextDirection.rtl
                : TextDirection.ltr,
            child: body,
          ),
        ),
      ),
    );
  }

  final effectiveTheme = themeController ?? EditingBayThemeController();
  return ListenableBuilder(
    listenable: effectiveTheme,
    builder: (context, _) => app(effectiveTheme.themeData),
  );
}

Widget _buildAllThree({
  required ProfessionalWorkbenchController controller,
  required PlayPresentationController playController,
}) {
  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      InspectorBasicTransformCropOpacityControls(controller: controller),
      const SizedBox(height: 8),
      InspectorBasicColorControls(controller: controller),
      const SizedBox(height: 8),
      InspectorMasterAudioControls(controller: controller),
      const SizedBox(height: 8),
      BackgroundTaskPipelinePanel(controller: controller, onClose: () {}),
      const SizedBox(height: 8),
      SizedBox(
        height: 520,
        child: PlayPresentationHostPage(
          controller: playController,
          onBack: () {},
        ),
      ),
    ],
  );
}

void main() {
  const targetFiles = <String>[
    'lib/inspector_basic_color_mix_controls.dart',
    'lib/background_task_pipeline_panel.dart',
    'lib/play_presentation_host.dart',
  ];

  final cjkPattern = RegExp(r'[\u4e00-\u9fff]');

  group('Slice M63: 3 Core Workbench Panels 5-Locale & Arabic RTL', () {
    testWidgets(
      'T1: without WorkbenchLocaleScope defaults to zh-CN legacy copy & preserves public Keys',
      (tester) async {
        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        session.selectClip(session.clips.first.id);
        final controller = ProfessionalWorkbenchController(session);
        final playController = PlayPresentationController(kind: PlayPresentationKind.crew);
        addTearDown(playController.dispose);
        final theme = EditingBayThemeController();
        addTearDown(theme.dispose);

        await tester.pumpWidget(
          _wrap(
            themeController: theme,
            child: _buildAllThree(controller: controller, playController: playController),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('画面变换（Transform）'), findsOneWidget);
        expect(find.text('基础调色（ColorBasic）'), findsOneWidget);
        expect(find.text('主总线音频（Master Audio）'), findsOneWidget);
        expect(find.text('后台任务中心与队列管线'), findsOneWidget);
        expect(find.text('剧组呈现页'), findsOneWidget);
        expect(find.byKey(const Key('inspector-transform-section')), findsOneWidget);
        expect(find.byKey(const Key('m3-task-pipeline-panel')), findsOneWidget);
        expect(find.byKey(PlayPresentationHostPage.statusBadgeKey), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'T2: 5-locale hot switch updates all 3 panels explicitly with zero CJK in en/es/ar',
      (tester) async {
        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        session.selectClip(session.clips.first.id);
        final controller = ProfessionalWorkbenchController(session);
        _seedNonEmptyTasks(session, controller);
        final playController = PlayPresentationController(kind: PlayPresentationKind.crew);
        addTearDown(playController.dispose);
        final theme = EditingBayThemeController();
        addTearDown(theme.dispose);
        final localeStore = WorkbenchLocaleStore(initial: StudioUiLocale.zhHans);
        addTearDown(localeStore.dispose);

        await tester.pumpWidget(
          _wrap(
            localeStore: localeStore,
            themeController: theme,
            child: _buildAllThree(controller: controller, playController: playController),
          ),
        );
        await tester.pumpAndSettle();

        final expectations = <StudioUiLocale, List<String>>{
          StudioUiLocale.zhHans: ['画面变换（Transform）', '后台任务中心与队列管线', '剧组呈现页'],
          StudioUiLocale.en: ['Transform', 'Background Task Pipeline', 'Crew Presentation'],
          StudioUiLocale.ja: ['トランスフォーム', 'バックグラウンドタスクキュー', 'クルー進行ホスト'],
          StudioUiLocale.es: ['Transformación', 'Cola de tareas en segundo plano', 'Anfitrión de rodaje'],
          StudioUiLocale.ar: ['التحويل', 'مركز مهام الخلفية وصف الانتظار', 'عرض طاقم العمل'],
        };

        for (final entry in expectations.entries) {
          localeStore.selectLocale(entry.key);
          await tester.pumpAndSettle();

          for (final snippet in entry.value) {
            expect(
              find.textContaining(snippet),
              findsAtLeastNWidgets(1),
              reason: 'Missing "$snippet" for ${entry.key}',
            );
          }

          if (entry.key == StudioUiLocale.en ||
              entry.key == StudioUiLocale.es ||
              entry.key == StudioUiLocale.ar) {
            final texts = tester
                .widgetList<Text>(find.byType(Text))
                .map((w) => w.data ?? w.textSpan?.toPlainText() ?? '')
                .where((s) => cjkPattern.hasMatch(s))
                .toList();
            expect(
              texts,
              isEmpty,
              reason: 'CJK leaked in ${entry.key}: $texts',
            );
          }
        }

        // Regression check: public PlayPresentationController.setStatus updates rendered UI.
        playController.setStatus('m63-custom-status-check');
        await tester.pumpAndSettle();
        expect(find.text('m63-custom-status-check'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'T3: Arabic RTL flips outer directionality while 3 permanent technical LTR guards isolate pure IDs',
      (tester) async {
        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        session.selectClip(session.clips.first.id);
        final controller = ProfessionalWorkbenchController(session);
        final playController = PlayPresentationController(kind: PlayPresentationKind.crew);
        addTearDown(playController.dispose);
        final theme = EditingBayThemeController();
        addTearDown(theme.dispose);
        final localeStore = WorkbenchLocaleStore(initial: StudioUiLocale.ar);
        addTearDown(localeStore.dispose);

        await tester.pumpWidget(
          _wrap(
            localeStore: localeStore,
            themeController: theme,
            child: _buildAllThree(controller: controller, playController: playController),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          Directionality.of(tester.element(find.byKey(const Key('m3-task-pipeline-panel')))),
          TextDirection.rtl,
        );

        const guardSpecs = <String, String>{
          'm63_inspector_technical_ltr': '100% · 0°',
          'm63_task_pipeline_technical_ltr': 'queue:0 · 0%',
          'm63_play_host_technical_ltr': 'crew-local',
        };
        for (final entry in guardSpecs.entries) {
          final finder = find.byKey(Key(entry.key));
          expect(finder, findsOneWidget, reason: 'Missing guard ${entry.key}');
          final dir = tester.widget<Directionality>(finder);
          expect(dir.textDirection, TextDirection.ltr);
          final textWidget = tester.widget<Text>(
            find.descendant(of: finder, matching: find.byType(Text)).first,
          );
          expect(textWidget.data, entry.value);
        }
      },
    );

    testWidgets(
      'T4: Arabic RTL x lightStudio & highContrastLight across 3 viewports render zero overflow',
      (tester) async {
        const viewports = <Size>[
          Size(1280, 800),
          Size(390, 844),
          Size(844, 390),
        ];
        const skins = <EditingBaySkinMode>[
          EditingBaySkinMode.lightStudio,
          EditingBaySkinMode.highContrastLight,
        ];

        for (final skin in skins) {
          for (final vp in viewports) {
            tester.view.physicalSize = vp;
            tester.view.devicePixelRatio = 1.0;
            addTearDown(tester.view.resetPhysicalSize);
            addTearDown(tester.view.resetDevicePixelRatio);

            final session = DesktopWorkbenchSession();
            addTearDown(session.dispose);
            session.selectClip(session.clips.first.id);
            final controller = ProfessionalWorkbenchController(session);
        final playController = PlayPresentationController(kind: PlayPresentationKind.crew);
        addTearDown(playController.dispose);
            final theme = EditingBayThemeController(
              initial: EditingBayThemePreferences(
                skinMode: skin,
                accentPreset: EditingBayAccentPreset.iceBlue,
              ),
            );
            addTearDown(theme.dispose);
            final localeStore = WorkbenchLocaleStore(initial: StudioUiLocale.ar);
            addTearDown(localeStore.dispose);

            await tester.pumpWidget(
              _wrap(
                localeStore: localeStore,
                themeController: theme,
                viewport: vp,
                child: _buildAllThree(controller: controller, playController: playController),
              ),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
          }
        }
      },
    );

    test(
      'T5: zero non-comment hardcoded Chinese in inspector & play host (and only inline i18n table in pipeline panel)',
      () {
        for (final rel in const [
          'lib/inspector_basic_color_mix_controls.dart',
          'lib/play_presentation_host.dart',
        ]) {
          final cjkLines = File(rel)
              .readAsLinesSync()
              .where((l) => !l.trimLeft().startsWith('//') && cjkPattern.hasMatch(l))
              .toList();
          expect(cjkLines, isEmpty, reason: '$rel still has hardcoded CJK: $cjkLines');
        }
      },
    );

    test('T6: Web-safe, commercial redlines & zero runtimeType.toString guard', () {
      final banned = <RegExp>[
        RegExp(r'package:flutter/material\.dart'),
        RegExp(r"import\s+[']dart:io[']"),
        RegExp(r"import\s+[']dart:ffi[']"),
        RegExp(r"import\s+[']dart:isolate[']"),
        RegExp(r"import\s+[']dart:html[']"),
        RegExp(r'\bshowDialog\s*\('),
        RegExp(r'\bAlertDialog\s*\('),
        RegExp(r'\bSimpleDialog\s*\('),
        RegExp(r'\bshowModalBottomSheet\s*\('),
        RegExp(r'runtimeType\.toString'),
        RegExp(r'剪映式'),
      ];
      for (final rel in targetFiles) {
        final content = File(rel).readAsStringSync();
        for (final pat in banned) {
          expect(
            pat.hasMatch(content),
            isFalse,
            reason: '$rel matched banned pattern ${pat.pattern}',
          );
        }
      }
    });

    testWidgets(
      'T7: unrelated InheritedNotifier with locale enum is ignored with or without WorkbenchLocaleScope',
      (tester) async {
        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        final controller = ProfessionalWorkbenchController(session);
        final decoy = _M63DecoyNotifier();
        addTearDown(decoy.dispose);
        final theme = EditingBayThemeController();
        addTearDown(theme.dispose);

        // Case A: no WorkbenchLocaleScope + decoy InheritedNotifier -> stays zh-CN
        await tester.pumpWidget(
          _wrap(
            themeController: theme,
            child: _M63DecoyScope(
              notifier: decoy,
              child: BackgroundTaskPipelinePanel(controller: controller, onClose: () {}),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('后台任务中心与队列管线'), findsOneWidget);
        expect(find.text('Cola de tareas en segundo plano'), findsNothing);

        // Case B: outer English WorkbenchLocaleScope + inner decoy InheritedNotifier -> stays English
        final localeStore = WorkbenchLocaleStore(initial: StudioUiLocale.en);
        addTearDown(localeStore.dispose);
        await tester.pumpWidget(
          _wrap(
            localeStore: localeStore,
            themeController: theme,
            child: _M63DecoyScope(
              notifier: decoy,
              child: BackgroundTaskPipelinePanel(controller: controller, onClose: () {}),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Background Task Pipeline'), findsOneWidget);
        expect(find.text('Cola de tareas en segundo plano'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'T8: preserves user custom task titles, system target suffixes & unknown failure reasons in English',
      (tester) async {
        final session = DesktopWorkbenchSession();
        addTearDown(session.dispose);
        final controller = ProfessionalWorkbenchController(session);
        final theme = EditingBayThemeController();
        addTearDown(theme.dispose);
        final localeStore = WorkbenchLocaleStore(initial: StudioUiLocale.en);
        addTearDown(localeStore.dispose);

        session.backgroundSchedulerClock = () => _m63T0;
        session.refreshBackgroundSchedulerStatus();

        // 1. User custom task titles (must stay verbatim in English).
        controller.backgroundCoordinator.enqueue(
          BackgroundMediaJobRequest(
            jobId: 'm63-custom-1',
            fingerprint: 'fp-custom-1',
            priority: MediaJobPriority.selectedHighResProxy,
            kind: BackgroundTaskKind.waveform,
            targetClipId: 'clip-1',
            estimatedBytes: 256,
            createdAt: _m63T0,
            metadata: const {'titleZh': '我的生日字幕成片'},
          ),
        );
        controller.backgroundCoordinator.enqueue(
          BackgroundMediaJobRequest(
            jobId: 'm63-custom-2',
            fingerprint: 'fp-custom-2',
            priority: MediaJobPriority.selectedHighResProxy,
            kind: BackgroundTaskKind.waveform,
            targetClipId: 'clip-2',
            estimatedBytes: 256,
            createdAt: _m63T0,
            metadata: const {'titleZh': 'My English LUFS mix'},
          ),
        );
        controller.backgroundCoordinator.enqueue(
          BackgroundMediaJobRequest(
            jobId: 'm63-custom-3',
            fingerprint: 'fp-custom-3',
            priority: MediaJobPriority.selectedHighResProxy,
            kind: BackgroundTaskKind.waveform,
            targetClipId: 'clip-3',
            estimatedBytes: 256,
            createdAt: _m63T0,
            metadata: const {'titleZh': '婚礼现场'},
          ),
        );
        // Unknown specific Chinese failure reason must stay verbatim (never overwritten).
        session.backgroundScheduler.fail('m63-custom-1', '自定义解码器返回错误码 42');

        // 2. System-generated titles with target suffixes (prefix localized, target preserved).
        controller.backgroundCoordinator.enqueue(
          BackgroundMediaJobRequest(
            jobId: 'm63-sys-wave',
            fingerprint: 'fp-sys-wave',
            priority: MediaJobPriority.selectedHighResProxy,
            kind: BackgroundTaskKind.waveform,
            targetClipId: '我的开场镜头',
            estimatedBytes: 256,
            createdAt: _m63T0,
          ),
        );
        controller.backgroundCoordinator.enqueue(
          BackgroundMediaJobRequest(
            jobId: 'm63-sys-probe',
            fingerprint: 'fp-sys-probe',
            priority: MediaJobPriority.playheadDirtyPrerender,
            kind: BackgroundTaskKind.sourceProbe,
            targetClipId: 'clip-5',
            estimatedBytes: 256,
            createdAt: _m63T0,
          ),
        );
        session.refreshUi();

        await tester.pumpWidget(
          _wrap(
            localeStore: localeStore,
            themeController: theme,
            child: BackgroundTaskPipelinePanel(controller: controller, onClose: () {}),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.textContaining('我的生日字幕成片'), findsOneWidget);
        expect(find.textContaining('My English LUFS mix'), findsOneWidget);
        expect(find.textContaining('婚礼现场'), findsOneWidget);
        expect(find.textContaining('Audio Waveform · 我的开场镜头'), findsOneWidget);
        expect(find.textContaining('Source Media Probe · clip-5'), findsOneWidget);
        expect(find.textContaining('Failed: 自定义解码器返回错误码 42'), findsOneWidget);
        expect(find.textContaining('Task (sourceProbe)'), findsNothing);
        expect(find.textContaining('Task (waveform)'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
