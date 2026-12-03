import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/desktop_interaction.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_interchange/studio_interchange.dart';
import 'package:studio_media_cache/studio_media_cache.dart';
import 'package:studio_motion_fx/studio_motion_fx.dart' as motion;

final class _FakeVisionTracker implements motion.LocalVisionTracker {
  @override
  String get runnerId => 'studio.local_vision.fake.v1';

  @override
  bool get isAvailable => true;

  @override
  bool get performsModelInference => true;

  @override
  String get availabilityNote => 'fake local vision tracker';

  @override
  Future<motion.VisionTrackResult> track(
    motion.VisionTrackRequest request,
  ) async {
    return motion.VisionTrackResult(
      available: true,
      status: motion.VisionTrackStatus.available,
      runnerId: runnerId,
      modelId: 'opencv/hog_default_people_detector',
      modelLicense: 'Apache-2.0',
      backend: 'cpu',
      performsModelInference: true,
      mediaRef: request.mediaRef,
      frames: [
        motion.VisionTrackFrame(
          timeMs: 0,
          box: motion.VisionDetectionBox(0.2, 0.1, 0.3, 0.6),
          confidence: 0.9,
          label: 'person',
          source: motion.VisionDetectionSources.hog,
        ),
        motion.VisionTrackFrame(
          timeMs: 500,
          box: motion.VisionDetectionBox(0.45, 0.1, 0.3, 0.6),
          confidence: 0.88,
          label: 'person',
          source: motion.VisionDetectionSources.hog,
        ),
        motion.VisionTrackFrame(
          timeMs: 1000,
          box: motion.VisionDetectionBox(0.7, 0.1, 0.25, 0.6),
          confidence: 0.86,
          label: 'person',
          source: motion.VisionDetectionSources.hog,
        ),
      ],
    );
  }
}

Future<void> pumpShell(
  WidgetTester tester,
  DesktopWorkbenchSession s, {
  motion.LocalVisionTracker? vision,
  StudioPlatformUxKind kind = StudioPlatformUxKind.linuxDesktop,
}) async {
  tester.view.physicalSize = const Size(1600, 1100);
  tester.view.devicePixelRatio = 1;
  await tester.binding.setSurfaceSize(const Size(1600, 1100));
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    StudioDesktopShellApp(
      kindOverride: kind,
      session: s,
      initialWidth: 1600,
      initialRoute: StudioDesktopRoute.workbench,
      interactionOverride: DesktopInteractionPlatform.linux,
      renderExecutor: const UnavailableRenderExecutor(),
      asrTranscriber: const UnavailableLocalAsrTranscriber(),
      visionTracker: vision ?? const motion.UnavailableLocalVisionTracker(),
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
  testWidgets('7.04 unavailable vision shows honest note on Web path', (
    t,
  ) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s, kind: StudioPlatformUxKind.webDesktop);
    await click(t, 'pro-tab-动效');
    expect(find.byKey(const Key('p7-vision-track')), findsOneWidget);
    expect(find.byKey(const Key('p7-vision-track-note')), findsOneWidget);
    await click(t, 'p7-vision-track');
    expect(s.professional.visionNote, isNotNull);
    expect(
      s.professional.visionNote!.toLowerCase(),
      anyOf(contains('web'), contains('runner'), contains('unavailable'), contains('isolate')),
    );
    expect(s.professional.reframePlan, isNull);
  });

  testWidgets('7.04 fake local vision drives AutoReframe inference claim', (
    t,
  ) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.professional.set('visionMediaPath', '/tmp/fake-vision.mp4');
    await pumpShell(t, s, vision: _FakeVisionTracker());
    await click(t, 'pro-tab-动效');
    await click(t, 'p7-vision-track');
    expect(s.professional.visionResult, isNotNull);
    expect(s.professional.visionResult!.available, isTrue);
    expect(s.professional.reframePlan, isNotNull);
    expect(
      s.professional.reframePlan!.metadata.performsModelInference,
      isTrue,
    );
    expect(s.professional.visionNote, contains('performsModelInference=true'));
    expect(find.byKey(const Key('p7-vision-track-note')), findsOneWidget);
  });

  testWidgets('7.04 settings model runtime card routes + LRU + peer toggle', (
    t,
  ) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s, kind: StudioPlatformUxKind.webDesktop);
    await click(t, 'workbench-settings');
    expect(find.byKey(const Key('settings-capability-center')), findsOneWidget);
    expect(find.byKey(const Key('p7-model-runtime-settings')), findsOneWidget);
    expect(find.byKey(const Key('p7-model-runtime-title')), findsOneWidget);
    expect(find.byKey(const Key('p7-model-runtime-platform')), findsOneWidget);
    expect(find.textContaining('web'), findsWidgets);
    expect(find.byKey(const Key('p7-model-runtime-asr')), findsOneWidget);
    expect(find.byKey(const Key('p7-model-runtime-vision')), findsOneWidget);
    expect(find.byKey(const Key('p7-model-runtime-lru')), findsOneWidget);

    // Without peer: Web should honestly degrade or offload-unavailable.
    final before = find.byKey(const Key('p7-model-runtime-asr'));
    expect(before, findsOneWidget);

    await click(t, 'p7-model-runtime-simulate-peer');
    // After enabling a simulated desktop peer, Web should route via offload.
    expect(
      find.textContaining('peer.linux.demo'),
      findsWidgets,
      reason: 'simulated peer id should appear in route summary',
    );
    expect(
      find.textContaining('remoteOffload'),
      findsWidgets,
      reason: 'availability should be remoteOffload after peer toggle',
    );
  });
}
