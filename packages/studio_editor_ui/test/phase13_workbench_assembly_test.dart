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
  testWidgets('13.05 audio FX chain planner assembly', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-tab-混音');
    expect(find.byKey(const Key('p13-fx-title')), findsOneWidget);

    await click(t, 'p13-fx-compile');
    expect(s.professional.audioFxPresetId, 'podcast-voice');
    expect(s.professional.audioFxCompiled, isNotNull);
    expect(s.professional.audioFxCompiled!.bypassed, isFalse);
    expect(s.professional.audioFxCompiled!.filterGraph, isNot(equals('anull')));
    expect(s.professional.audioFxCompiled!.filterGraph, contains('highpass'));
    expect(s.professional.audioFxCompiled!.filterGraph, contains('acompressor'));
    expect(s.professional.audioFxCompiled!.filterGraph, contains('deesser'));
    expect(s.professional.audioFxCompiled!.filterGraph, contains('alimiter'));
    expect(find.byKey(const Key('p13-fx-graph')), findsOneWidget);
    expect(s.professional.audioFxChainNote, contains('preset=podcast-voice'));
    expect(s.professional.audioFxChainNote, contains('name=Podcast Voice'));
    expect(s.professional.audioFxChainNote, contains('bypassed=false'));

    await click(t, 'p13-fx-preset-cinematic-dialogue');
    expect(s.professional.audioFxPresetId, 'cinematic-dialogue');
    expect(s.professional.audioFxCompiled!.spec.nameEn, 'Cinematic Dialogue');
    expect(s.professional.audioFxChainNote, contains('preset=cinematic-dialogue'));

    await click(t, 'p13-fx-bypass-eq');
    await click(t, 'p13-fx-bypass-gate');
    await click(t, 'p13-fx-bypass-compressor');
    await click(t, 'p13-fx-bypass-deesser');
    await click(t, 'p13-fx-bypass-limiter');
    expect(s.professional.audioFxCompiled!.bypassed, isTrue);
    expect(s.professional.audioFxCompiled!.filterGraph, 'anull');
    expect(s.professional.audioFxChainNote, contains('bypassed=true'));
    expect(s.professional.audioFxChainNote, contains('graph=anull'));

    await click(t, 'p13-fx-bypass-limiter');
    expect(s.professional.audioFxStageBypass['limiter'], isFalse);
    expect(s.professional.audioFxCompiled!.bypassed, isFalse);
    expect(s.professional.audioFxCompiled!.filterGraph, contains('alimiter'));
  });

  testWidgets('13.05 vector mask and tracked mask planner assembly', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-tab-动效');
    expect(find.byKey(const Key('p13-mask-title')), findsOneWidget);
    expect(find.byKey(const Key('p13-kf-title')), findsOneWidget);

    await click(t, 'p13-mask-preview');
    expect(s.professional.vectorMaskKindId, 'rectangle');
    expect(s.professional.vectorMaskShape, isNotNull);
    expect(s.professional.vectorMaskShape!.kind, motion.VectorMaskKind.rectangle);
    expect(s.professional.vectorMaskStack, isNotNull);
    expect(s.professional.trackedMaskEvaluation, isNotNull);
    expect(s.professional.trackedMaskEvaluation!.centerX, closeTo(0.5, 1e-9));
    expect(s.professional.trackedMaskEvaluation!.centerY, closeTo(0.5, 1e-9));
    expect(s.professional.vectorMaskNote, contains('kind=rectangle'));
    expect(s.professional.vectorMaskNote, contains('op=add'));
    expect(s.professional.vectorMaskNote, contains('feather=true'));
    expect(s.professional.vectorMaskNote, contains('invert=false'));
    expect(s.professional.vectorMaskNote, contains('followCenter=0.500'));

    await click(t, 'p13-mask-kind-ellipse');
    expect(s.professional.vectorMaskKindId, 'ellipse');
    expect(s.professional.vectorMaskShape!.kind, motion.VectorMaskKind.ellipse);
    expect(s.professional.vectorMaskNote, contains('kind=ellipse'));

    await click(t, 'p13-mask-kind-cubicBezierPath');
    expect(
      s.professional.vectorMaskShape!.kind,
      motion.VectorMaskKind.cubicBezierPath,
    );
    expect(s.professional.vectorMaskShape!.knots, isNotEmpty);

    await click(t, 'p13-mask-op-subtract');
    expect(s.professional.maskBooleanOpId, 'subtract');
    expect(s.professional.vectorMaskNote, contains('op=subtract'));
    await click(t, 'p13-mask-op-intersect');
    expect(s.professional.vectorMaskNote, contains('op=intersect'));

    await click(t, 'p13-mask-feather-off');
    expect(s.professional.vectorMaskFeatherEnabled, isFalse);
    expect(s.professional.vectorMaskShape!.feather, 0);
    await click(t, 'p13-mask-invert-on');
    expect(s.professional.vectorMaskInvert, isTrue);
    expect(s.professional.vectorMaskShape!.invert, isTrue);
    expect(s.professional.vectorMaskNote, contains('invert=true'));

    await click(t, 'p13-mask-follow');
    expect(s.professional.trackedMaskPlanner, isNotNull);
    expect(s.professional.trackedMaskEvaluation!.centerX, closeTo(0.5, 1e-9));
  });

  testWidgets('13.05 keyframe cubic Bezier easing evaluator assembly', (
    t,
  ) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-tab-动效');
    await click(t, 'p13-kf-evaluate');
    expect(s.professional.keyframeEasingId, 'easeInOut');
    expect(s.professional.keyframeProgress, 0.5);
    expect(s.professional.keyframeCurveTrack, isNotNull);
    expect(s.professional.keyframeEvaluatedValue, isNotNull);
    expect(s.professional.keyframeEvaluatedSpeed, isNotNull);
    expect(find.byKey(const Key('p13-kf-value')), findsOneWidget);
    expect(find.byKey(const Key('p13-kf-speed')), findsOneWidget);

    await click(t, 'p13-kf-easing-linear');
    expect(s.professional.keyframeEasingId, 'linear');
    expect(s.professional.keyframeEvaluatedValue, closeTo(0.5, 1e-6));
    expect(s.professional.keyframeCurveNote, contains('easing=linear'));
    expect(s.professional.keyframeCurveNote, contains('progress=0.5'));

    await click(t, 'p13-kf-easing-hold');
    expect(s.professional.keyframeEvaluatedValue, closeTo(0.0, 1e-9));
    expect(s.professional.keyframeEvaluatedSpeed, closeTo(0.0, 1e-9));

    await click(t, 'p13-kf-progress-0');
    expect(s.professional.keyframeProgress, 0);
    expect(s.professional.keyframeEvaluatedValue, closeTo(0.0, 1e-9));
    await click(t, 'p13-kf-progress-100');
    expect(s.professional.keyframeProgress, 1);
    expect(s.professional.keyframeEvaluatedValue, closeTo(1.0, 1e-9));

    await click(t, 'p13-kf-easing-overshoot');
    await click(t, 'p13-kf-progress-50');
    expect(s.professional.keyframeEasingId, 'overshoot');
    expect(s.professional.keyframeEvaluatedValue, isNot(closeTo(0.5, 0.01)));
  });

  testWidgets('13.05 snapshot diff and crash recovery planner assembly', (
    t,
  ) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    await pumpShell(t, s);

    await click(t, 'pro-render-queue');
    expect(find.byKey(const Key('p13-recovery-title')), findsOneWidget);
    expect(find.byKey(const Key('pro-queue-run')), findsOneWidget);

    await click(t, 'p13-recovery-diff');
    expect(s.professional.projectSnapshotDiff, isNotNull);
    final diff = s.professional.projectSnapshotDiff!;
    expect(diff.stats.added, 1);
    expect(diff.stats.removed, 1);
    expect(diff.stats.modified, greaterThan(0));
    expect(diff.canonicalHash, startsWith('sha256:'));
    expect(find.byKey(const Key('p13-recovery-diff-badge')), findsOneWidget);
    expect(s.professional.snapshotRecoveryNote, contains('added=1'));
    expect(s.professional.snapshotRecoveryNote, contains('removed=1'));
    expect(s.professional.snapshotRecoveryNote, contains('hash=${diff.canonicalHash}'));

    await click(t, 'p13-recovery-plan');
    expect(s.professional.crashRecoveryPlan, isNotNull);
    final plan = s.professional.crashRecoveryPlan!;
    expect(plan.isRecoverable, isTrue);
    expect(plan.preservesDirtyState, isTrue);
    expect(plan.outcome, doc.CrashRecoveryOutcome.restoreFromRecoveryPoint);
    expect(plan.recoverySnapshot!.snapshotId, 'snap-ok');
    expect(plan.validCount, 2);
    expect(plan.truncatedCount, 1);
    expect(plan.corruptedCount, 0);
    expect(plan.backupBranchId, 'backup:proj-demo:snap-dirty');
    expect(plan.steps.first.id, doc.CrashRecoveryStepIds.preserveDirtyStateToBackupBranch);
    expect(plan.summaryZh, isNotEmpty);
    expect(plan.summaryEn, isNotEmpty);
    expect(find.byKey(const Key('p13-recovery-badge')), findsOneWidget);
    expect(s.professional.snapshotRecoveryNote, contains('recoverable=true'));
    expect(s.professional.snapshotRecoveryNote, contains('backup=backup:proj-demo:snap-dirty'));
    expect(s.professional.snapshotRecoveryNote, contains(plan.summaryZh));
    expect(s.professional.snapshotRecoveryNote, contains(plan.summaryEn));

    await t.tap(find.text('关闭'));
    await t.pumpAndSettle();
    await click(t, 'pro-interchange');
    expect(find.byKey(const Key('p13-recovery-title')), findsOneWidget);
  });
}
