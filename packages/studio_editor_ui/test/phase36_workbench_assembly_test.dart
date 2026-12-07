import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_audio_dsp/studio_audio_dsp.dart' as audio;
import 'package:studio_editor_ui/desktop_interaction.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_interchange/studio_interchange.dart' as exchange;
import 'package:studio_interchange/studio_interchange.dart';
import 'package:studio_media_cache/studio_media_cache.dart';
import 'package:studio_motion_fx/studio_motion_fx.dart' as motion;

Future<void> pumpShell(
  WidgetTester tester,
  DesktopWorkbenchSession s, {
  Size size = const Size(1600, 1100),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  await tester.binding.setSurfaceSize(size);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    StudioDesktopShellApp(
      kindOverride: StudioPlatformUxKind.webDesktop,
      session: s,
      initialWidth: size.width,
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

void expectIsolatedFrom(
  Map<String, dynamic> data,
  String owned,
  List<String> others,
) {
  expect(data.containsKey(owned), isTrue, reason: 'missing $owned');
  for (final key in others) {
    expect(data.containsKey(key), isFalse, reason: 'leaked $key');
  }
}

const _priorKeys = <String>[
  'expandRotate',
  'deliveryPhotosensitivity',
  'deblock',
  'hissLowpass',
  'deskewRotate',
  'deliveryFlip',
  'deband',
  'rumbleHighpass',
  'cleanup',
  'dialogueCleanup',
  'captionBurnin',
  'phase27',
  'phase28',
  'phase29',
  'phase30',
  'phase31',
  'phase32',
  'socialFit',
  'deinterlace',
  'editTransition',
  'deliveryBumper',
  'chromaKey',
  'bookendFade',
  'freezeHold',
  'splitEditHandle',
  'fillerCut',
  'speakerEnergy',
  'letterboxCrop',
  'privacyBlur',
  'deliveryWatermark',
  'deliveryOrientation',
  'broadcastLegalize',
  'chapterSuggest',
  'denoise',
  'deflicker',
  'whiteBalance',
  'sharpen',
  'adeclip',
  'declick',
  'editJoinSmooth',
  'roomTone',
  'dubConform',
  'bookendAfade',
  'avDelay',
  'keystonePerspective',
  'deliveryDelogo',
  'deliveryFillborders',
  'deliveryScale',
  'deliveryCrop',
  'inverseTelecine',
  'frameShear',
  'directionalBlur',
  'chromanr',
  'chromashift',
  'exposureComp',
  'dynaudNorm',
  'aemphasis',
  'extraStereo',
  'mainsHumNotch',
  'smartBlur',
  'deliveryBlackPad',
  'colorHold',
  'audioPad',
];

void main() {
  testWidgets('36.05 finisher bake default chain and locked graphs', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-render-queue');
    expect(find.byKey(const Key('p36-bake-title')), findsOneWidget);
    expect(find.byKey(const Key('p35-tpad-title')), findsOneWidget);
    expect(find.byKey(const Key('p34-crop-title')), findsOneWidget);

    await click(t, 'p36-bake-plan');
    final c = s.professional;
    expect(c.finisherBakeMotionEnabled, isTrue);
    expect(c.finisherBakeColorEnabled, isTrue);
    expect(c.finisherBakeDeliveryEnabled, isTrue);
    expect(c.finisherBakeDeliveryCropEnabled, isTrue);
    expect(c.finisherBakeAudioEnabled, isTrue);

    expect(
      c.finisherBakeMotionPlan!.filterGraph,
      '[0:v]smartblur=lr=1.5:ls=0.75:lt=0:cr=0.5:cs=0.5:ct=0,format=yuv420p[vout]',
    );
    expect(
      c.finisherBakeColorPlan!.filterGraph,
      '[0:v]format=gbrp,colorhold=color=red:similarity=0.3:blend=0.0,format=yuv420p[vout]',
    );
    expect(
      c.finisherBakeDeliveryPlan!.filterGraph,
      '[0:v]crop=160:90:80:45,format=yuv420p[v1];[v1]tpad=stop_mode=add:stop_duration=1:color=black,format=yuv420p[vout]',
    );
    expect(
      c.finisherBakeAudioPlan!.filterGraph,
      '[0:a]dynaudnorm=framelen=100:gausssize=3:peak=0.95:maxgain=10:targetrms=0:coupling=1:correctdc=0:altboundary=0:compress=0:threshold=0[a1];[a1]apad=pad_dur=1[aout]',
    );

    expect(c.finisherBakeVideoFilterGraph, isNotEmpty);
    expect(c.finisherBakeVideoFilterGraph, contains('smartblur='));
    expect(c.finisherBakeVideoFilterGraph, contains('colorhold=color=red'));
    expect(c.finisherBakeVideoFilterGraph, contains('crop=160:90:80:45'));
    expect(c.finisherBakeVideoFilterGraph, contains('tpad=stop_mode=add'));
    expect(c.finisherBakeVideoFilterGraph, endsWith('[vout]'));
    expect(c.finisherBakeVideoFilterGraph, isNot(contains('[0:v][0:v]')));
    expect(
      RegExp(r'\[vout\]').allMatches(c.finisherBakeVideoFilterGraph).length,
      1,
    );
    expect(c.finisherBakeAudioFilterGraph, endsWith('[aout]'));
    expect(c.finisherBakeAudioFilterGraph, isNot(contains('loudnorm')));
    expect(c.finisherBakeAudioFilterGraph, isNot(contains('[ap_out]')));
    expect(c.finisherBakeAudioFilterGraph, isNot(contains('[dn_out]')));

    expect(find.byKey(const Key('p36-bake-video-filter')), findsOneWidget);
    expect(find.byKey(const Key('p36-bake-audio-filter')), findsOneWidget);
    expectIsolatedFrom(s.professional.data, 'finisherBake', _priorKeys);
  });

  testWidgets('36.05 toggles: motion off / crop off leave pad-only delivery', (
    t,
  ) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);
    await click(t, 'pro-render-queue');

    await click(t, 'p36-bake-motion-on');
    await click(t, 'p36-bake-delivery-crop-on');
    await click(t, 'p36-bake-plan');
    final c = s.professional;
    expect(c.finisherBakeMotionEnabled, isFalse);
    expect(c.finisherBakeDeliveryCropEnabled, isFalse);
    expect(c.finisherBakeVideoFilterGraph, isNot(contains('smartblur=')));
    expect(c.finisherBakeVideoFilterGraph, isNot(contains('crop=')));
    expect(c.finisherBakeVideoFilterGraph, contains('tpad=stop_mode=add'));
    expect(c.finisherBakeVideoFilterGraph, contains('colorhold=color=red'));
    expect(c.finisherBakeVideoFilterGraph, endsWith('[vout]'));
  });

  testWidgets(
    '36.05 same H.264 preset + different bake → different fingerprint',
    (t) async {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      await pumpShell(t, s);
      await click(t, 'pro-render-queue');

      await click(t, 'p36-bake-plan');
      final withBake = s.professional.fingerprintFor(exchange.ExportPreset.h264);
      final jobA = s.professional.enqueue(exchange.ExportPreset.h264);
      final pinnedA =
          s.professional.queue.job(jobA)!.pinnedParameters['finisherBakeVideo'];

      await click(t, 'p36-bake-motion-on'); // off
      await click(t, 'p36-bake-audio-on'); // off
      await click(t, 'p36-bake-plan');
      final withoutMotionAudio =
          s.professional.fingerprintFor(exchange.ExportPreset.h264);
      final jobB = s.professional.enqueue(exchange.ExportPreset.h264);
      final pinnedB =
          s.professional.queue.job(jobB)!.pinnedParameters['finisherBakeVideo'];

      expect(withBake, isNot(equals(withoutMotionAudio)));
      expect(pinnedA, isNot(equals(pinnedB)));
      expect(pinnedA, isNotEmpty);
      expect(
        s.professional.queue.job(jobA)!.pinnedParameters['fingerprint'],
        withBake,
      );
      expect(
        s.professional.queue.job(jobB)!.pinnedParameters['fingerprint'],
        withoutMotionAudio,
      );
    },
  );

  testWidgets('36.05 mixer Phase 20–35 titles remain; p35 prefixes intact', (
    t,
  ) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-tab-混音');
    expect(find.byKey(const Key('p20-cleanup-title')), findsOneWidget);
    expect(find.byKey(const Key('p29-rumble-title')), findsOneWidget);
    expect(find.byKey(const Key('p30-hiss-title')), findsOneWidget);
    expect(find.byKey(const Key('p31-hum-title')), findsOneWidget);
    expect(find.byKey(const Key('p32-emphasis-title')), findsOneWidget);
    expect(find.byKey(const Key('p33-extrastereo-title')), findsOneWidget);
    expect(find.byKey(const Key('p34-dynaudnorm-title')), findsOneWidget);
    expect(find.byKey(const Key('p35-apad-title')), findsOneWidget);

    await click(t, 'pro-tab-动效');
    expect(find.byKey(const Key('p35-smartblur-title')), findsOneWidget);
    expect(find.byKey(const Key('p34-dblur-title')), findsOneWidget);

    await click(t, 'pro-tab-调色');
    expect(find.byKey(const Key('p35-colorhold-title')), findsOneWidget);
    expect(find.byKey(const Key('p34-exposure-title')), findsOneWidget);

    await click(t, 'pro-render-queue');
    expect(find.byKey(const Key('p35-tpad-title')), findsOneWidget);
    expect(find.byKey(const Key('p36-bake-title')), findsOneWidget);

    // Planning bake must not overwrite Phase 35 session keys.
    await click(t, 'p36-bake-plan');
    expect(s.professional.data.containsKey('smartBlur'), isFalse);
    expect(s.professional.data.containsKey('deliveryBlackPad'), isFalse);
    expect(s.professional.data.containsKey('colorHold'), isFalse);
    expect(s.professional.data.containsKey('audioPad'), isFalse);
    expect(s.professional.data.containsKey('finisherBake'), isTrue);
  });
}
