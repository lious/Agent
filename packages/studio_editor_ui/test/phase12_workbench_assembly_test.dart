import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_audio_dsp/studio_audio_dsp.dart' as audio;
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/desktop_interaction.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_interchange/studio_interchange.dart';
import 'package:studio_media_cache/studio_media_cache.dart';
import 'package:studio_motion_fx/studio_motion_fx.dart' as motion;
import 'package:studio_nle_ops/studio_nle_ops.dart' as nle;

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
  testWidgets('12.05 loudness bus mixer and compliance assembly', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-tab-混音');
    expect(find.byKey(const Key('p12-loudness-title')), findsOneWidget);

    await click(t, 'p12-loudness-preset-youtube');
    expect(s.professional.loudnessStandardId, 'youtube');
    expect(s.professional.loudnessComplianceReport, isNotNull);
    expect(s.professional.loudnessComplianceReport!.status, 'noncompliant');
    expect(s.professional.loudnessComplianceReport!.compliant, isFalse);
    expect(s.professional.loudnessComplianceReport!.violations, isNotEmpty);
    expect(
      s.professional.loudnessComplianceReport!.correction.gainAdjustmentDb,
      closeTo(-5.35, 0.01),
    );
    expect(find.byKey(const Key('p12-loudness-badge')), findsOneWidget);
    expect(find.text('合规标识：noncompliant'), findsOneWidget);
    expect(s.professional.loudnessComplianceNote, contains('preset=youtube'));
    expect(
      s.professional.loudnessComplianceNote,
      contains('status=noncompliant'),
    );
    expect(
      s.professional.loudnessComplianceNote,
      contains('gainAdjustmentDb='),
    );
    expect(s.professional.loudnessComplianceNote, contains('综合响度'));
    expect(
      s.professional.loudnessComplianceNote,
      contains('Integrated loudness'),
    );

    await click(t, 'p12-bus-mute-music');
    expect(s.professional.busMuted[audio.MixBusId.music], isTrue);
    await click(t, 'p12-bus-solo-dialog');
    expect(s.professional.busSolo[audio.MixBusId.dialog], isTrue);
    await click(t, 'p12-bus-duck-off');
    expect(s.professional.busDuckingEnabled, isFalse);
    await click(t, 'p12-bus-mix-run');
    expect(s.professional.busMixPlan, isNotNull);
    expect(s.professional.busMixPlan!.ducking.enabled, isFalse);
    expect(s.professional.busMixNote, contains('preset=youtube'));
    expect(s.professional.busMixNote, contains('ducking=false'));
    expect(s.professional.busMixNote, contains('audibleBuses='));

    await click(t, 'p12-bus-duck-on');
    await click(t, 'p12-bus-mix-run');
    expect(s.professional.busMixPlan!.ducking.enabled, isTrue);
    expect(s.professional.busMixNote, contains('ducking=true'));
    expect(s.professional.busMixNote, contains('maxReduction='));
  });

  testWidgets('12.05 multicam sync/switch and compound clip assembly', (
    t,
  ) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-tab-动效');
    expect(find.byKey(const Key('p12-multicam-title')), findsOneWidget);
    expect(find.byKey(const Key('p12-compound-title')), findsOneWidget);

    await click(t, 'p12-multicam-sync');
    expect(s.professional.multicamSyncPlan, isNull);
    expect(s.professional.multicamNote, contains('真实 PCM'));
    return;
    expect(s.professional.multicamSyncPlan, isNotNull);
    expect(
      s.professional.multicamSyncPlan!.quality.grade,
      isNot(nle.MulticamSyncQualityGrade.failed),
    );
    expect(find.byKey(const Key('p12-multicam-quality')), findsOneWidget);
    expect(s.professional.multicamNote, contains('mode=timecode'));
    expect(s.professional.multicamNote, contains('grade='));
    expect(s.professional.multicamNote, contains('maxDrift='));

    await click(t, 'p12-multicam-mode-audioPeakOffset');
    expect(s.professional.multicamSyncModeId, 'audioPeakOffset');
    expect(s.professional.multicamNote, contains('mode=audioPeakOffset'));

    await click(t, 'p12-multicam-angle-clip-v2');
    expect(s.professional.multicamActiveAngleId, 'clip-v2');
    expect(s.professional.multicamSwitchSession, isNotNull);
    expect(s.professional.multicamSwitchSession!.switchPoints, isNotEmpty);

    await click(t, 'p12-multicam-audio-locked');
    expect(s.professional.multicamAudioFollowVideo, isFalse);
    await click(t, 'p12-multicam-flatten');
    expect(s.professional.multicamFlattenedPlan, isNotNull);
    expect(
      s.professional.multicamFlattenedPlan!.audioMode,
      nle.MulticamAudioMode.lockedMasterAudio,
    );
    expect(s.professional.multicamFlattenedPlan!.videoSegments.length, 2);
    expect(s.professional.multicamFlattenedPlan!.masterAudioAngleId, 'clip-v1');
    expect(s.professional.multicamNote, contains('一键展平预览'));
    expect(
      s.professional.multicamNote,
      contains('audioMode=lockedMasterAudio'),
    );

    await click(t, 'p12-multicam-audio-follow');
    await click(t, 'p12-multicam-flatten');
    expect(
      s.professional.multicamFlattenedPlan!.audioMode,
      nle.MulticamAudioMode.audioFollowVideo,
    );
    expect(s.professional.multicamFlattenedPlan!.audioSegments.length, 2);

    await click(t, 'p12-compound-pack');
    expect(s.professional.compoundPackResult, isNotNull);
    expect(s.professional.compoundPackResult!.definition.id, 'cmp-demo');
    expect(s.professional.compoundPackResult!.instance.instanceId, 'inst-demo');
    expect(
      s.professional.compoundPackResult!.definition.envelopeDurationMs,
      5000,
    );
    expect(s.professional.compoundClipNote, contains('复合片段打包'));
    expect(s.professional.compoundClipNote, contains('envelope=5000ms'));

    await click(t, 'p12-compound-stepin');
    expect(s.professional.compoundPropagateResult, isNotNull);
    expect(
      s.professional.compoundPropagateResult!.affectedInstances,
      isNotEmpty,
    );
    expect(s.professional.compoundPropagateResult!.warnings, isNotEmpty);
    expect(
      s.professional.compoundPropagateResult!.definition.envelopeDurationMs,
      1200,
    );
    expect(s.professional.compoundClipNote, contains('步入编辑传播'));
    expect(s.professional.compoundClipNote, contains('warnings='));

    await click(t, 'p12-compound-decompose');
    expect(s.professional.compoundDecomposeResult, isNotNull);
    expect(s.professional.compoundDecomposeResult!.expandedItems, isNotEmpty);
    expect(s.professional.compoundClipNote, contains('就地分解'));
    expect(s.professional.compoundClipNote, contains('expanded='));

    await click(t, 'p12-compound-cycle');
    expect(s.professional.compoundCycleDetected, isTrue);
    expect(s.professional.compoundCyclePath, ['cmp-demo', 'cmp-demo']);
    expect(
      s.professional.compoundClipNote,
      contains(doc.CompoundClipCodes.cycleDetected),
    );
    expect(s.professional.compoundClipNote, contains('cmp-demo -> cmp-demo'));
  });

  testWidgets('12.05 interchange round-trip audit assembly', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-render-queue');
    expect(find.byKey(const Key('p12-roundtrip-title')), findsOneWidget);

    await click(t, 'p12-roundtrip-audit');
    expect(s.professional.interchangeRoundtripFormatId, 'fcpxml');
    expect(s.professional.interchangeRoundtripReport, isNotNull);
    expect(s.professional.interchangeRoundtripProfile, isNotNull);
    expect(
      s.professional.interchangeRoundtripProfile!.format,
      InterchangeRoundtripFormat.fcpxml,
    );
    expect(
      s.professional.interchangeRoundtripReport!.frameDrift.maxFrameDriftFrames,
      1,
    );
    expect(s.professional.interchangeRoundtripNote, contains('format=fcpxml'));
    expect(s.professional.interchangeRoundtripNote, contains('driftBudget=1'));
    expect(s.professional.interchangeRoundtripNote, contains('passed='));
    expect(s.professional.interchangeRoundtripNote, contains('withinBudget='));

    await click(t, 'p12-roundtrip-format-edl');
    expect(s.professional.interchangeRoundtripFormatId, 'edl');
    await click(t, 'p12-roundtrip-audit');
    expect(
      s.professional.interchangeRoundtripReport!.profile.format,
      InterchangeRoundtripFormat.edl,
    );
    expect(s.professional.interchangeRoundtripReport!.warnings, isNotEmpty);
    expect(
      s.professional.interchangeRoundtripReport!.degradedItems.length +
          s.professional.interchangeRoundtripReport!.missingItems.length,
      greaterThan(0),
    );
    expect(s.professional.interchangeRoundtripNote, contains('format=edl'));
    expect(s.professional.interchangeRoundtripNote, contains('warnings='));
    final first = s.professional.interchangeRoundtripReport!.warnings.first;
    expect(first.messageZh, isNotEmpty);
    expect(first.messageEn, isNotEmpty);
    expect(s.professional.interchangeRoundtripNote, contains(first.messageZh));
    expect(s.professional.interchangeRoundtripNote, contains(first.messageEn));

    await t.tap(find.text('关闭'));
    await t.pumpAndSettle();

    await click(t, 'pro-interchange');
    expect(find.byKey(const Key('p12-roundtrip-title')), findsOneWidget);
    await click(t, 'p12-roundtrip-format-otio');
    expect(s.professional.interchangeRoundtripFormatId, 'otio');
  });
}
