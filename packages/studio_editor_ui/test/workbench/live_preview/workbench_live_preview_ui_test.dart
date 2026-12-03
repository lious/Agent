import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_editor_ui/studio_workbench_shell.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_live_preview.dart';
import 'package:studio_editor_ui/workbench_motion_language.dart';
import 'package:studio_prefab_assets/caption_style_presets.dart';

ThemeData i055HighContrastTheme() => ThemeData(
  colorScheme: const ColorScheme.light(
    primary: Color(0xFF000000),
    onPrimary: Color(0xFFFFFFFF),
    surface: Color(0xFFFFFFFF),
    onSurface: Color(0xFF000000),
    error: Color(0xFF7A0000),
    onError: Color(0xFFFFFFFF),
  ),
);

CaptionStylePreset captionStyle({
  String id = 'style-title',
  String label = 'Title plate',
  String primary = 'FFFFFF',
  String back = '000000',
  String? highlight,
  List<double> layout = const [0.15, 0.78, 0.85, 0.90],
  List<double> insets = const [0.10, 0.10, 0.10, 0.10],
  double minContrast = 7,
}) {
  return CaptionStylePreset(
    id: id,
    styleName: id,
    label: label,
    requestedFontFamily: 'Noto Sans',
    fontSize: 48,
    primaryColour: primary,
    outlineColour: '000000',
    backColour: back,
    outline: 2,
    shadow: 0,
    alignment: 2,
    marginL: 80,
    marginR: 80,
    marginV: 80,
    playResX: 1920,
    playResY: 1080,
    safeAreaInsets: insets,
    layoutNormalized: layout,
    minContrast: minContrast,
    largeText: true,
    accessibilityPreset: true,
    highlightFill: highlight,
  );
}

Future<void> pumpShell(
  WidgetTester tester, {
  required Size size,
  StudioWorkbenchController? controller,
  ThemeData? theme,
  bool disableAnimations = false,
  bool highContrast = false,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  await tester.binding.setSurfaceSize(size);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    MaterialApp(
      key: UniqueKey(),
      theme: theme ?? ThemeData(colorSchemeSeed: Colors.indigo),
      themeMode: ThemeMode.light,
      home: MediaQuery(
        data: MediaQueryData(
          size: size,
          disableAnimations: disableAnimations,
          highContrast: highContrast,
        ),
        child: Scaffold(
          body: StudioWorkbenchShell(
            controller: controller,
            widthOverride: size.width,
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

Future<void> tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await tester.pump();
}

void main() {
  test('controller keeps leftover claims frozen and live honesty copy clean', () {
    final controller = StudioWorkbenchController();
    expect(controller.i025MarkedComplete, isFalse);
    expect(controller.i055MarkedComplete, isFalse);
    expect(controller.i061MarkedComplete, isFalse);
    expect(controller.v026GltfPreviewClaimed, isFalse);
    expect(controller.i008MarkedComplete, isFalse);
    expect(controller.foundationAppRewritten, isFalse);
    expect(controller.nerfOr3dgsOpened, isFalse);
    expect(controller.maskWipeOpened, isFalse);
    expect(controller.assetLumaOpened, isFalse);
    expect(controller.assetAlphaOpened, isFalse);
    expect(controller.userVersion, 9);
    expect(
      StudioWorkbenchController.livePreviewHonestyCopy,
      contains('not a GPU'),
    );
    expect(
      StudioWorkbenchController.livePreviewHonestyCopy.toLowerCase(),
      isNot(contains('capcut')),
    );
    expect(
      StudioWorkbenchController.livePreviewHonestyCopy.toLowerCase(),
      isNot(contains('jianying')),
    );
  });

  test('official fixture evaluates opacity linear, gain, and auto transition p', () {
    final controller = StudioWorkbenchController();
    expect(controller.evaluatedFrame.opacity, 0);
    expect(controller.evaluatedFrame.gainDb, 0);
    expect(controller.evaluatedFrame.scaleX, 1);
    controller.seekToFrame(15);
    expect(controller.evaluatedFrame.opacity, closeTo(0.5, 1e-12));
    controller.seekToFrame(30);
    expect(controller.evaluatedFrame.opacity, 1);
    controller.seekToFrame(108);
    expect(controller.showTransitionLayer, isTrue);
    expect(controller.effectiveTransitionKind, AdmittedTransitionKind.dissolve);
    expect(controller.effectiveTransitionProgress, closeTo(0, 1e-12));
    controller.seekToFrame(120);
    expect(controller.effectiveTransitionProgress, closeTo(0.5, 1e-12));
    controller.seekToFrame(198);
    expect(controller.effectiveTransitionKind, AdmittedTransitionKind.incomingLuma);
    expect(controller.effectiveTransitionProgress, closeTo(0, 1e-12));
    controller.seekToFrame(0);
    expect(controller.showTransitionLayer, isFalse);
  });

  test('hold and linear keys for opacity, transform2d, and gain follow the playhead', () {
    final controller = StudioWorkbenchController(
      tracks: [
        WorkbenchTrack(
          id: 'track-v1',
          kind: WorkbenchTrackKind.video,
          label: 'V1',
          order: 0,
          clips: [
            WorkbenchClip(
              id: 'clip-v1-a',
              label: 'A',
              startFrame: 0,
              endFrame: 300,
            ),
          ],
        ),
        WorkbenchTrack(
          id: 'track-a1',
          kind: WorkbenchTrackKind.audio,
          label: 'A1',
          order: 1,
          clips: [
            WorkbenchClip(
              id: 'clip-a1-voice',
              label: 'Voice',
              startFrame: 0,
              endFrame: 300,
            ),
          ],
        ),
      ],
    );
    controller.selectClip('clip-v1-a');
    controller.setDefaultInterpolation(AdmittedKeyframeInterpolation.hold);
    controller.upsertKeyframe(
      channel: AdmittedKeyframeChannel.opacity,
      value: 0.2,
      timeSeconds: 0,
      interpolation: AdmittedKeyframeInterpolation.hold,
    );
    controller.upsertKeyframe(
      channel: AdmittedKeyframeChannel.opacity,
      value: 0.8,
      timeSeconds: 2,
      interpolation: AdmittedKeyframeInterpolation.linear,
    );
    controller.seekToFrame(30);
    expect(controller.evaluatedFrame.opacity, 0.2);
    controller.setCurveTransformParam(Transform2dParam.translateX);
    controller.upsertKeyframe(
      channel: AdmittedKeyframeChannel.transform2d,
      value: 0,
      timeSeconds: 0,
      interpolation: AdmittedKeyframeInterpolation.linear,
      transformParam: Transform2dParam.translateX,
    );
    controller.upsertKeyframe(
      channel: AdmittedKeyframeChannel.transform2d,
      value: 40,
      timeSeconds: 2,
      interpolation: AdmittedKeyframeInterpolation.linear,
      transformParam: Transform2dParam.translateX,
    );
    controller.seekToFrame(30);
    expect(controller.evaluatedFrame.translateX, closeTo(20, 1e-12));
    controller.selectClip('clip-a1-voice');
    controller.upsertKeyframe(
      channel: AdmittedKeyframeChannel.gain,
      value: -12,
      timeSeconds: 0,
      interpolation: AdmittedKeyframeInterpolation.linear,
    );
    controller.upsertKeyframe(
      channel: AdmittedKeyframeChannel.gain,
      value: 0,
      timeSeconds: 2,
      interpolation: AdmittedKeyframeInterpolation.linear,
    );
    controller.seekToFrame(30);
    expect(controller.evaluatedFrame.gainDb, closeTo(-6, 1e-12));
  });

  test('legacy transform2d keys without a param act as uniform scale', () {
    final tracks = officialWorkbenchFixture();
    final frame = evaluateLiveFrame(
      tracks: tracks,
      playheadFrame: 45,
      frameRate: 30,
      transform: const WorkbenchTransform(scale: 80),
      selectedClipId: 'clip-v1-a',
    );
    expect(frame.scaleX, 1);
    expect(frame.scaleY, 1);
  });

  test('preview transition controls do not follow the playhead and clamp softness', () {
    final controller = StudioWorkbenchController();
    controller.seekToFrame(120);
    expect(controller.followPlayheadTransition, isTrue);
    controller.setPreviewTransitionKind(AdmittedTransitionKind.incomingLuma);
    expect(controller.monitorLayer, WorkbenchLiveMonitorLayer.transition);
    expect(controller.followPlayheadTransition, isFalse);
    expect(controller.effectiveTransitionKind, AdmittedTransitionKind.incomingLuma);
    controller.setTransitionProgress(0.35);
    expect(controller.effectiveTransitionProgress, closeTo(0.35, 1e-12));
    controller.setLumaSoftness(0);
    expect(controller.lumaSoftness, 0.001);
    controller.setLumaSoftness(0.9);
    expect(controller.lumaSoftness, 0.5);
    controller.setLumaInvert(true);
    expect(controller.lumaInvert, isTrue);
    controller.resetTransitionPreview();
    expect(controller.transitionProgress, 0);
    expect(controller.followPlayheadTransition, isTrue);
    expect(
      () => controller.setPreviewTransitionTechnique('maskWipe'),
      throwsA(
        isA<StudioException>().having(
          (e) => e.code,
          'code',
          motionTechniqueUnsupported,
        ),
      ),
    );
  });

  test('caption overlay audit enforces 4.5:1 and title-safe layout', () {
    final pass = auditCaptionStyle(captionStyle());
    expect(pass.meets45, isTrue);
    expect(pass.insideOwnSafeArea, isTrue);
    expect(pass.insideTitleSafe, isTrue);
    expect(pass.insideActionSafe, isTrue);
    expect(pass.allClear, isTrue);

    final contrastFail = auditCaptionStyle(
      captionStyle(primary: '777777', back: '666666', minContrast: 1.1),
    );
    expect(contrastFail.meets45, isFalse);
    expect(contrastFail.allClear, isFalse);

    final safeFail = auditCaptionStyle(
      captionStyle(
        layout: const [0.01, 0.01, 0.99, 0.20],
        insets: const [0.10, 0.10, 0.10, 0.10],
      ),
    );
    expect(safeFail.insideOwnSafeArea, isFalse);
    expect(safeFail.insideTitleSafe, isFalse);
    expect(safeFail.allClear, isFalse);
  });

  test('chrome emphasis duration collapses to 0 ms under reduced motion', () {
    const reduced = MotionLanguagePolicy(reducedMotion: true);
    const full = MotionLanguagePolicy(reducedMotion: false);
    expect(reduced.chromeEmphasisDuration, Duration.zero);
    expect(reduced.chromeFeedbackDuration, Duration.zero);
    expect(reduced.retainProgramMotion, isTrue);
    expect(reduced.autoplay, isFalse);
    expect(full.chromeEmphasisDuration, const Duration(milliseconds: 180));
    expect(full.chromeFeedbackDuration, const Duration(milliseconds: 120));
  });

  testWidgets('program monitor mounts the live filter canvas, gain meter, and honesty', (
    tester,
  ) async {
    await pumpShell(tester, size: const Size(1440, 900));
    expect(find.byKey(const Key('live-filter-preview-canvas')), findsOneWidget);
    expect(find.byKey(const Key('live-gain-meter')), findsOneWidget);
    expect(find.byKey(const Key('live-preview-honesty-monitor')), findsOneWidget);
    expect(
      find.text(StudioWorkbenchController.livePreviewHonestyCopy),
      findsWidgets,
    );
    expect(find.byKey(const Key('live-monitor-layer-filter')), findsOneWidget);
    expect(find.byKey(const Key('live-monitor-layer-transition')), findsOneWidget);
    expect(find.byKey(const Key('workbench-program-monitor')), findsOneWidget);
  });

  testWidgets('monitor layer chip swaps the filter canvas for the transition canvas', (
    tester,
  ) async {
    final controller = StudioWorkbenchController();
    await pumpShell(
      tester,
      size: const Size(1440, 900),
      controller: controller,
    );
    expect(find.byKey(const Key('live-filter-preview-canvas')), findsOneWidget);
    await tapVisible(tester, find.byKey(const Key('live-monitor-layer-transition')));
    await tester.pumpAndSettle();
    expect(controller.monitorLayer, WorkbenchLiveMonitorLayer.transition);
    expect(find.byKey(const Key('live-transition-preview-canvas')), findsOneWidget);
    expect(find.byKey(const Key('live-filter-preview-canvas')), findsNothing);
    await tapVisible(tester, find.byKey(const Key('live-monitor-layer-filter')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('live-filter-preview-canvas')), findsOneWidget);
    expect(find.byKey(const Key('live-transition-preview-canvas')), findsNothing);
  });

  testWidgets('color inspector drives LUT strength, split compare, and honesty', (
    tester,
  ) async {
    final controller = StudioWorkbenchController();
    controller.setLiveLut(scaledCubeLut(red: 0.5, green: 0.5, blue: 0.5), label: 'Warm');
    await pumpShell(
      tester,
      size: const Size(1440, 900),
      controller: controller,
    );
    await tapVisible(tester, find.byKey(const Key('workbench-inspector-tab-color')));
    expect(find.byKey(const Key('live-filter-lut-label')), findsOneWidget);
    expect(find.text('LUT Warm'), findsOneWidget);
    expect(find.byKey(const Key('live-preview-honesty')), findsOneWidget);
    controller.setFilterStrength(0.25);
    controller.setSplitCompare(0.3);
    await tester.pump();
    expect(find.byKey(const Key('live-filter-strength-label')), findsOneWidget);
    expect(find.text('25%'), findsWidgets);
    expect(find.text('30%'), findsWidgets);
    await tapVisible(tester, find.byKey(const Key('live-filter-compare-original')));
    expect(controller.compareOriginal, isTrue);
  });

  testWidgets('motion inspector previews incomingLuma and the keyframe curve', (
    tester,
  ) async {
    final controller = StudioWorkbenchController();
    await pumpShell(
      tester,
      size: const Size(1440, 900),
      controller: controller,
    );
    controller.selectInspectorTab(WorkbenchInspectorTab.motion);
    await tester.pump();
    expect(find.byKey(const Key('keyframe-curve-mini-graph')), findsOneWidget);
    expect(find.byKey(const Key('keyframe-curve-readout')), findsOneWidget);
    await tapVisible(
      tester,
      find.byKey(const Key('live-transition-kind-incomingLuma')),
    );
    expect(controller.effectiveTransitionKind, AdmittedTransitionKind.incomingLuma);
    expect(find.byKey(const Key('live-transition-softness')), findsOneWidget);
    expect(find.byKey(const Key('live-transition-invert')), findsOneWidget);
    expect(find.byKey(const Key('live-transition-preview-canvas')), findsOneWidget);
    controller.setTransitionProgress(0.4);
    await tester.pump();
    expect(find.text('p=0.40'), findsOneWidget);
    await tapVisible(tester, find.byKey(const Key('keyframe-interp-hold')));
    expect(controller.defaultInterpolation, AdmittedKeyframeInterpolation.hold);
    await tapVisible(tester, find.byKey(const Key('keyframe-curve-channel-transform2d')));
    expect(controller.curveChannel, AdmittedKeyframeChannel.transform2d);
    expect(find.byKey(const Key('keyframe-curve-param-rotationDeg')), findsOneWidget);
  });

  testWidgets('playhead seek updates the curve readout and live opacity', (
    tester,
  ) async {
    final controller = StudioWorkbenchController();
    await pumpShell(
      tester,
      size: const Size(1440, 900),
      controller: controller,
    );
    controller.selectInspectorTab(WorkbenchInspectorTab.motion);
    await tester.pump();
    controller.seekToFrame(15);
    await tester.pump();
    expect(controller.evaluatedFrame.opacity, closeTo(0.5, 1e-12));
    expect(
      find.byKey(const Key('keyframe-curve-readout')),
      findsOneWidget,
    );
    expect(find.textContaining('0.500'), findsWidgets);
    expect(find.byKey(const Key('live-filter-preview-canvas')), findsOneWidget);
  });

  testWidgets('caption style overlays the monitor and reports contrast and safe area', (
    tester,
  ) async {
    final controller = StudioWorkbenchController();
    controller.setLiveCaptionStyle(captionStyle());
    controller.setCaptionPreviewText('Studio Title');
    await pumpShell(
      tester,
      size: const Size(1440, 900),
      controller: controller,
    );
    expect(find.byKey(const Key('live-caption-overlay')), findsOneWidget);
    expect(find.text('Studio Title'), findsWidgets);
    expect(find.byKey(const Key('live-caption-overlay-audit')), findsOneWidget);
    expect(find.text('Caption audit pass'), findsOneWidget);
    controller.selectInspectorTab(WorkbenchInspectorTab.captions);
    await tester.pump();
    expect(find.byKey(const Key('live-caption-style-label')), findsOneWidget);
    expect(find.byKey(const Key('live-caption-contrast-status')), findsOneWidget);
    expect(find.byKey(const Key('live-caption-safe-status')), findsOneWidget);
    expect(find.textContaining('4.5:1 pass'), findsOneWidget);
    expect(find.textContaining('Safe area pass'), findsOneWidget);

    controller.setLiveCaptionStyle(
      captionStyle(primary: '888888', back: '777777', minContrast: 1.2),
    );
    await tester.pump();
    expect(find.text('Caption audit warning'), findsOneWidget);
    expect(find.textContaining('4.5:1 fail'), findsOneWidget);
  });

  testWidgets('title-safe and action-safe guides still mount over the live canvas', (
    tester,
  ) async {
    final controller = StudioWorkbenchController();
    await pumpShell(
      tester,
      size: const Size(1440, 900),
      controller: controller,
    );
    await tapVisible(tester, find.byKey(const Key('workbench-safe-title')));
    await tapVisible(tester, find.byKey(const Key('workbench-safe-action')));
    expect(find.byKey(const Key('workbench-safe-title-guide')), findsOneWidget);
    expect(find.byKey(const Key('workbench-safe-action-guide')), findsOneWidget);
    expect(find.byKey(const Key('live-filter-preview-canvas')), findsOneWidget);
  });

  testWidgets('reduced motion zeroes chrome durations and does not autoplay transitions', (
    tester,
  ) async {
    final controller = StudioWorkbenchController();
    await pumpShell(
      tester,
      size: const Size(1440, 900),
      controller: controller,
      disableAnimations: true,
    );
    final ctx = tester.element(find.byKey(StudioWorkbenchShell.shellKey));
    final policy = MotionLanguagePolicy.of(ctx);
    expect(policy.chromeFeedbackDuration, Duration.zero);
    expect(policy.chromeEmphasisDuration, Duration.zero);
    expect(policy.retainProgramMotion, isTrue);
    expect(policy.autoplay, isFalse);
    for (final switcher in tester.widgetList<AnimatedSwitcher>(
      find.descendant(
        of: find.byType(WorkbenchChromeSwitcher),
        matching: find.byType(AnimatedSwitcher),
      ),
    )) {
      expect(switcher.duration, Duration.zero);
    }
    for (final pulse in tester.widgetList<AnimatedScale>(
      find.descendant(
        of: find.byType(WorkbenchPulse),
        matching: find.byType(AnimatedScale),
      ),
    )) {
      expect(pulse.duration, Duration.zero);
    }
    expect(controller.transitionPreviewPlaying, isFalse);
    expect(find.byKey(const Key('live-filter-preview-canvas')), findsOneWidget);
  });

  testWidgets('I-055 high-contrast paper/ink theme is not overwritten by live preview', (
    tester,
  ) async {
    final controller = StudioWorkbenchController();
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    await tester.binding.setSurfaceSize(const Size(1440, 900));
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        key: UniqueKey(),
        theme: i055HighContrastTheme(),
        themeMode: ThemeMode.light,
        home: Scaffold(
          body: StudioWorkbenchShell(
            widthOverride: 1440,
            controller: controller,
          ),
        ),
      ),
    );
    await tester.pump();
    final scheme = Theme.of(
      tester.element(find.byKey(StudioWorkbenchShell.shellKey)),
    ).colorScheme;
    expect(scheme.surface, const Color(0xFFFFFFFF));
    expect(scheme.onSurface, const Color(0xFF000000));
    expect(scheme.primary, const Color(0xFF000000));
    expect(scheme.error, const Color(0xFF7A0000));
    expect(
      EditingBayTokens.looksLikeHighContrast(
        Theme.of(tester.element(find.byKey(StudioWorkbenchShell.shellKey))),
      ),
      isTrue,
    );
    expect(find.text(StudioWorkbenchShell.honestyCopy), findsOneWidget);
    expect(find.byKey(const Key('live-preview-honesty-monitor')), findsOneWidget);
    expect(find.byKey(const Key('live-filter-preview-canvas')), findsOneWidget);
    expect(controller.i055MarkedComplete, isFalse);
  });
}
