import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_audio_dsp/studio_audio_dsp.dart' as audio;
import 'package:studio_editor_ui/desktop_interaction.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_interchange/studio_interchange.dart';
import 'package:studio_media_cache/studio_media_cache.dart';
import 'package:studio_motion_fx/studio_motion_fx.dart' as motion;

Future<void> pumpShell(WidgetTester tester, DesktopWorkbenchSession s) async {
  tester.view.physicalSize = const Size(1600, 1100);
  tester.view.devicePixelRatio = 1;
  await tester.binding.setSurfaceSize(const Size(1600, 1100));
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    StudioDesktopShellApp(
      kindOverride: StudioPlatformUxKind.webDesktop,
      session: s,
      initialWidth: 1600,
      initialRoute: StudioDesktopRoute.workbench,
      interactionOverride: DesktopInteractionPlatform.linux,
      renderExecutor: const UnavailableRenderExecutor(),
      asrTranscriber: const UnavailableLocalAsrTranscriber(),
      visionTracker: const motion.UnavailableLocalVisionTracker(),
      portraitMatter: const motion.UnavailableLocalPortraitMatter(),
      voiceEnhancer: const audio.UnavailableLocalVoiceEnhancer(),
      proxyTranscoder: const UnavailableProxyTranscoder(),
      preRenderExecutor: const UnavailablePreRenderExecutor(),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> click(WidgetTester t, String key) async {
  final f = find.byKey(Key(key));
  await t.ensureVisible(f);
  await t.tap(f);
  await t.pump();
  t.takeException();
  await t.pumpAndSettle();
  t.takeException();
}

void main() {
  testWidgets('10.05 background scheduler bar play/idle demo', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    expect(find.byKey(const Key('p10-bg-scheduler-status-bar')), findsOneWidget);
    await click(t, 'p10-bg-scheduler-seed');
    expect(s.backgroundSchedulerSeeded, isTrue);
    expect(s.backgroundSchedulerNote, contains('空闲'));
    expect(s.backgroundSchedulerRunningCount, greaterThan(0));

    await click(t, 'p10-bg-scheduler-playing-toggle');
    expect(s.backgroundSchedulerSimPlaying, isTrue);
    expect(s.backgroundSchedulerNote, contains('播放中'));
    expect(s.backgroundSchedulerNote, contains('PLAYBACK_ACTIVE'));
  });

  testWidgets('10.05 beat sync + delivery matrix + archive entries', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-tab-混音');
    expect(find.byKey(const Key('p10-beat-sync-run')), findsOneWidget);
    await click(t, 'p10-beat-sync-mode-measure');
    await click(t, 'p10-beat-sync-run');
    expect(s.professional.beatSyncPlan, isNotNull);
    expect(s.professional.beatSyncNote, contains('mode=measure'));
    expect(s.professional.beatSyncPlan!.segments.isNotEmpty, isTrue);

    await click(t, 'pro-render-queue');
    expect(find.byKey(const Key('p10-delivery-matrix-run')), findsOneWidget);
    await click(t, 'p10-delivery-matrix-run');
    expect(s.professional.deliveryMatrix?.variants.length, 3);
    expect(s.professional.deliveryMatrixNote, contains('blocking='));
    expect(s.professional.deliveryPreflight, isNotNull);

    expect(find.byKey(const Key('p10-project-archive-run')), findsWidgets);
    await click(t, 'p10-archive-mode-trimmedWithHandles');
    await click(t, 'p10-project-archive-run');
    expect(s.professional.archiveManifest, isNotNull);
    expect(s.professional.archiveNote, contains('sha256Ok=true'));
    expect(s.professional.archiveVerification?.passed, isTrue);

    await t.tap(find.text('关闭'));
    await t.pumpAndSettle();
  });
}
