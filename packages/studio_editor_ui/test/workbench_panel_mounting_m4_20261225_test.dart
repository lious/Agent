import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/audio_envelope_loudness_strip.dart';
import 'package:studio_editor_ui/audio_loudness_limiter_panel.dart';
import 'package:studio_editor_ui/audio_mixer_keyframes_strip.dart';
import 'package:studio_editor_ui/background_task_center_panel.dart';
import 'package:studio_editor_ui/background_task_pipeline_panel.dart';
import 'package:studio_editor_ui/caption_batch_diagnostics_panel.dart';
import 'package:studio_peer_ui/compute_schedule_view_model.dart';
import 'package:studio_peer_ui/compute_session_diagnostics_adapter.dart';
import 'package:studio_editor_ui/cross_device_project_handoff_panel.dart';
import 'package:studio_editor_ui/export_rail_taskbar.dart';
import 'package:studio_editor_ui/professional_workbench_controller.dart';
import 'package:studio_editor_ui/professional_workbench_panels.dart';
import 'package:studio_editor_ui/shell_panel_host.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_session.dart';

Widget _wrap(Widget child, {Size size = const Size(1280, 800)}) {
  return MaterialApp(
    theme: EditingBayTokens.themeData(),
    home: MediaQuery(
      data: MediaQueryData(size: size),
      child: Scaffold(body: child),
    ),
  );
}

void main() {
  testWidgets(
    'T1: ProfessionalInspector 混音 tab mounts A5 and A6 default-collapsed with loudnessController',
    (tester) async {
      final session = DesktopWorkbenchSession();
      final controller = ProfessionalWorkbenchController(session);
      final loudness = EditorLoudnessMeterController();

      await tester.pumpWidget(
        _wrap(
          SizedBox(
            width: 420,
            height: 760,
            child: ProfessionalInspector(
              controller: controller,
              tab: '混音',
              loudnessController: loudness,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Default collapsed so existing inspector height/tests remain untouched.
      expect(find.byKey(const Key('m4-mount-a5-toggle')), findsOneWidget);
      expect(find.byKey(const Key('m4-mount-a6-toggle')), findsOneWidget);
      expect(find.byType(AudioMixerKeyframesStrip), findsNothing);
      expect(find.byType(AudioEnvelopeLoudnessStrip), findsNothing);

      await tester.ensureVisible(find.byKey(const Key('m4-mount-a5-toggle')));
      await tester.tap(find.byKey(const Key('m4-mount-a5-toggle')));
      await tester.pumpAndSettle();
      expect(find.byType(AudioMixerKeyframesStrip), findsOneWidget);

      await tester.ensureVisible(find.byKey(const Key('m4-mount-a6-toggle')));
      await tester.tap(find.byKey(const Key('m4-mount-a6-toggle')));
      await tester.pumpAndSettle();
      expect(find.byType(AudioEnvelopeLoudnessStrip), findsOneWidget);
      final strip = tester.widget<AudioEnvelopeLoudnessStrip>(
        find.byType(AudioEnvelopeLoudnessStrip),
      );
      expect(strip.loudnessController, same(loudness));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'T2: ProfessionalInspector 动态字幕 tab mounts C2 default-collapsed and expands inline',
    (tester) async {
      final session = DesktopWorkbenchSession();
      final controller = ProfessionalWorkbenchController(session);

      await tester.pumpWidget(
        _wrap(
          SizedBox(
            width: 420,
            height: 760,
            child: ProfessionalInspector(
              controller: controller,
              tab: '动态字幕',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('m4-mount-c2-toggle')), findsOneWidget);
      expect(find.byType(CaptionBatchDiagnosticsPanel), findsNothing);

      await tester.ensureVisible(find.byKey(const Key('m4-mount-c2-toggle')));
      await tester.tap(find.byKey(const Key('m4-mount-c2-toggle')));
      await tester.pumpAndSettle();
      expect(find.byType(CaptionBatchDiagnosticsPanel), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'T3: ProfessionalTaskBar defaults to 队列摘要 and switches inline to 管线依赖详情 (M3)',
    (tester) async {
      final session = DesktopWorkbenchSession();
      final controller = ProfessionalWorkbenchController(session);

      await tester.pumpWidget(
        _wrap(
          Align(
            alignment: Alignment.bottomCenter,
            child: ProfessionalTaskBar(
              controller: controller,
              onOpenExport: () {},
              initiallyExpanded: true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('m4-taskbar-tab-summary')), findsOneWidget);
      expect(find.byKey(const Key('m4-taskbar-tab-pipeline')), findsOneWidget);
      expect(find.byType(BackgroundTaskCenterPanel), findsOneWidget);
      expect(find.byType(BackgroundTaskPipelinePanel), findsNothing);

      await tester.tap(find.byKey(const Key('m4-taskbar-tab-pipeline')));
      await tester.pumpAndSettle();
      expect(find.byType(BackgroundTaskCenterPanel), findsNothing);
      expect(find.byType(BackgroundTaskPipelinePanel), findsOneWidget);

      await tester.tap(find.byKey(const Key('m4-taskbar-tab-summary')));
      await tester.pumpAndSettle();
      expect(find.byType(BackgroundTaskCenterPanel), findsOneWidget);
      expect(find.byType(BackgroundTaskPipelinePanel), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'T4: ShellPanelControllers mounts X2 via DevicePairingPanel.projectHandoffPanel default-collapsed',
    (tester) async {
      final session = DesktopWorkbenchSession();
      final controllers = ShellPanelControllers(workbenchSession: session);
      addTearDown(controllers.dispose);

      await tester.pumpWidget(
        _wrap(
          SizedBox(
            width: 520,
            height: 760,
            child: SingleChildScrollView(
              child: controllers.buildPanel(StudioFeatureEntry.devicePairing),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('m4-mount-x2-toggle')), findsOneWidget);
      expect(find.byType(CrossDeviceProjectHandoffPanel), findsNothing);

      await tester.ensureVisible(find.byKey(const Key('m4-mount-x2-toggle')));
      await tester.tap(find.byKey(const Key('m4-mount-x2-toggle')));
      await tester.pumpAndSettle();
      expect(find.byType(CrossDeviceProjectHandoffPanel), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'T5: Responsive viewports (1280x800, 390x844, 844x390) keep >=48x48dp touch targets and zero overflow',
    (tester) async {
      for (final size in const [
        Size(1280, 800),
        Size(390, 844),
        Size(844, 390),
      ]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final session = DesktopWorkbenchSession();
        final controller = ProfessionalWorkbenchController(session);

        await tester.pumpWidget(
          _wrap(
            Column(
              children: [
                Expanded(
                  child: ProfessionalInspector(
                    controller: controller,
                    tab: '混音',
                  ),
                ),
                ProfessionalTaskBar(
                  controller: controller,
                  onOpenExport: () {},
                  initiallyExpanded: true,
                ),
              ],
            ),
            size: size,
          ),
        );
        await tester.pumpAndSettle();

        for (final key in const [
          Key('m4-mount-a5-toggle'),
          Key('m4-mount-a6-toggle'),
          Key('m4-taskbar-tab-summary'),
          Key('m4-taskbar-tab-pipeline'),
        ]) {
          final rect = tester.getRect(find.byKey(key));
          expect(
            rect.width,
            greaterThanOrEqualTo(EditingBayTokens.minTouch),
            reason: 'Width < 48dp for $key at $size',
          );
          expect(
            rect.height,
            greaterThanOrEqualTo(EditingBayTokens.minTouch),
            reason: 'Height < 48dp for $key at $size',
          );
        }
        expect(tester.takeException(), isNull);
      }
    },
  );

  test(
    'T6: Static Web-safe, EditingBayTokens, zero-modal, and zero-standalone-panel-edit guard',
    () {
      File resolveLib(String rel) {
        final local = File('lib/$rel');
        if (local.existsSync()) return local;
        return File('packages/studio_editor_ui/lib/$rel');
      }

      const files = [
        'professional_workbench_panels.dart',
        'export_rail_taskbar.dart',
        'shell_panel_host.dart',
        'studio_desktop_shell_app.dart',
      ];
      for (final rel in files) {
        final src = resolveLib(rel).readAsStringSync();
        expect(src.contains("import 'dart:io'"), isFalse, reason: rel);
        expect(src.contains("import 'dart:ffi'"), isFalse, reason: rel);
        expect(
          src.contains("package:flutter/material.dart"),
          isFalse,
          reason: rel,
        );
        expect(src.contains('showDialog('), isFalse, reason: rel);
      }
      expect(
        resolveLib('professional_workbench_panels.dart')
            .readAsStringSync()
            .contains('m4-mount-a5-toggle'),
        isTrue,
      );
      expect(
        resolveLib('export_rail_taskbar.dart')
            .readAsStringSync()
            .contains('m4-taskbar-tab-pipeline'),
        isTrue,
      );
      expect(
        resolveLib('shell_panel_host.dart')
            .readAsStringSync()
            .contains('m4-mount-x2-toggle'),
        isTrue,
      );
    },
  );

  testWidgets(
    'T7: X2 mount subscribes live to computeScheduleNotifier and computeDiagnosticsNotifier (no stale local-standalone fallback)',
    (tester) async {
      final session = DesktopWorkbenchSession();
      final controllers = ShellPanelControllers(workbenchSession: session);
      addTearDown(controllers.dispose);

      final snapshotV1 = ComputeSessionScheduleSnapshot.fromJobs(
        sessionId: 'sess-live-m4-v1',
        localRole: ComputeSessionRole.coordinator,
        connectedPeerCount: 1,
        availableRemoteWorkerCount: 1,
        jobs: const [
          ComputeScheduledJobView(
            jobId: 'job-m4-1',
            state: ComputeJobState.running,
            assignedPeerId: 'peer-desktop-1',
            lane: 'remoteGpu',
          ),
        ],
      );
      controllers.computeScheduleNotifier.value = snapshotV1;
      controllers.computeDiagnosticsNotifier.value =
          ComputeSessionDiagnosticsAdapter.project(coordinator: controllers.computeCoordinator, liveScheduleOverride: snapshotV1);

      await tester.pumpWidget(
        _wrap(
          SizedBox(
            width: 520,
            height: 760,
            child: SingleChildScrollView(
              child: controllers.buildPanel(StudioFeatureEntry.devicePairing),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byKey(const Key('m4-mount-x2-toggle')));
      await tester.tap(find.byKey(const Key('m4-mount-x2-toggle')));
      await tester.pumpAndSettle();

      final x2Finder = find.byType(CrossDeviceProjectHandoffPanel);
      expect(x2Finder, findsOneWidget);
      expect(
        find.descendant(
          of: x2Finder,
          matching: find.textContaining('sess-live-m4-v1'),
        ),
        findsWidgets,
      );
      expect(
        find.descendant(
          of: x2Finder,
          matching: find.textContaining('local-standalone'),
        ),
        findsNothing,
      );

      final snapshotV2 = ComputeSessionScheduleSnapshot.fromJobs(
        sessionId: 'sess-live-m4-v2',
        localRole: ComputeSessionRole.coordinator,
        connectedPeerCount: 2,
        availableRemoteWorkerCount: 2,
        jobs: const [
          ComputeScheduledJobView(
            jobId: 'job-m4-2',
            state: ComputeJobState.running,
            assignedPeerId: 'peer-desktop-2',
            lane: 'remoteGpu',
          ),
        ],
      );
      controllers.computeScheduleNotifier.value = snapshotV2;
      controllers.computeDiagnosticsNotifier.value =
          ComputeSessionDiagnosticsAdapter.project(coordinator: controllers.computeCoordinator, liveScheduleOverride: snapshotV2);
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: x2Finder,
          matching: find.textContaining('sess-live-m4-v2'),
        ),
        findsWidgets,
      );
      expect(
        find.descendant(
          of: x2Finder,
          matching: find.textContaining('local-standalone'),
        ),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
    },
  );
}
