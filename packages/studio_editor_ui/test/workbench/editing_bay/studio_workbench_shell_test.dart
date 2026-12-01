import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/l10n/accessibility_actions.dart';
import 'package:studio_editor_ui/prefab_asset_library_panel.dart';
import 'package:studio_editor_ui/studio_workbench_shell.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/workbench_motion_language.dart';
import 'package:studio_prefab_assets/studio_prefab_assets.dart';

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

Future<void> pumpShell(
  WidgetTester tester, {
  required Size size,
  StudioWorkbenchController? controller,
  ThemeData? theme,
  bool disableAnimations = false,
  bool highContrast = false,
  VoidCallback? onExport,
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
            onExport: onExport,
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

void expectNoOverflow(WidgetTester tester) {
  expect(tester.takeException(), isNull);
}

void main() {
  test('formatTimecode renders HH:MM:SS:FF at 30 fps', () {
    expect(
      formatTimecode(frame: 0, frameRate: 30),
      '00:00:00:00',
    );
    expect(
      formatTimecode(frame: 30, frameRate: 30),
      '00:00:01:00',
    );
    expect(
      formatTimecode(frame: 29, frameRate: 30),
      '00:00:00:29',
    );
    expect(
      formatTimecode(frame: 3599, frameRate: 30),
      '00:01:59:29',
    );
    expect(
      formatTimecode(frame: 108000, frameRate: 30),
      '01:00:00:00',
    );
  });

  test('official fixture has four tracks, both admitted transitions, and keys', () {
    final tracks = officialWorkbenchFixture();
    expect(tracks, hasLength(4));
    expect(tracks.map((t) => t.kind), [
      WorkbenchTrackKind.video,
      WorkbenchTrackKind.overlay,
      WorkbenchTrackKind.caption,
      WorkbenchTrackKind.audio,
    ]);
    final kinds = [
      for (final track in tracks)
        for (final tx in track.transitions) tx.kind,
    ];
    expect(kinds, containsAll([
      AdmittedTransitionKind.dissolve,
      AdmittedTransitionKind.incomingLuma,
    ]));
    expect(
      tracks.first.clips.first.keyframes.map((m) => m.channel),
      containsAll([
        AdmittedKeyframeChannel.opacity,
        AdmittedKeyframeChannel.transform2d,
      ]),
    );
    expect(tracks[1].layerId, 'layer-v2');
  });

  test('controller keeps leftover claims and store version frozen', () {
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
    expect(controller.realDeviceScreenReaderClaimed, isFalse);
    expect(controller.paidApiCalled, isFalse);
    expect(controller.userVersion, 9);
    expect(StudioWorkbenchController.honestyCopy, contains('local editing-bay preview'));
    expect(StudioWorkbenchController.honestyCopy.toLowerCase(), isNot(contains('capcut')));
    expect(StudioWorkbenchController.honestyCopy.toLowerCase(), isNot(contains('jianying')));
  });

  test('semantic tree exposes 12D alternatives without requiring pinch-drag', () {
    final controller = StudioWorkbenchController();
    final tree = controller.semanticTree;
    expect(tree.pinchDragIsRequired, isFalse);
    expect(tree.i055MarkedComplete, isFalse);
    expect(tree.list.clips.where((n) => n.role == SemanticRole.clip), isNotEmpty);
    expect(tree.list.clips.where((n) => n.role == SemanticRole.layer), isNotEmpty);
    controller.invokeAlternative(EditorActionKind.jumpIn);
    expect(controller.playheadFrame, 0);
    controller.invokeAlternative(EditorActionKind.nudgeFrame);
    expect(controller.selectedClip!.startFrame, 1);
    expect(controller.actionMap.invoked, isNotEmpty);
  });

  testWidgets('wide layout mounts the four zones and the timeline', (tester) async {
    await pumpShell(tester, size: const Size(1440, 900));
    expect(find.byKey(StudioWorkbenchShell.shellKey), findsOneWidget);
    expect(find.byKey(const Key('workbench-layout-wide')), findsOneWidget);
    expect(find.byKey(const Key('workbench-top-transport')), findsOneWidget);
    expect(find.byType(WorkbenchTransportBar), findsOneWidget);
    expect(find.byKey(const Key('workbench-left-rail')), findsOneWidget);
    expect(find.byKey(const Key('workbench-program-monitor')), findsOneWidget);
    expect(find.byKey(const Key('workbench-inspector')), findsOneWidget);
    expect(find.byKey(const Key('workbench-timeline')), findsOneWidget);
    expect(find.text('Untitled Sequence'), findsOneWidget);
    expect(find.byKey(StudioWorkbenchShell.honestyKey), findsOneWidget);
    expect(find.text(StudioWorkbenchShell.honestyCopy), findsOneWidget);
    expectNoOverflow(tester);
  });

  testWidgets('medium and narrow layouts fold side panes without overflow', (
    tester,
  ) async {
    await pumpShell(tester, size: const Size(1100, 800));
    expect(find.byKey(const Key('workbench-layout-medium')), findsOneWidget);
    expect(find.byKey(const Key('workbench-left-rail')), findsOneWidget);
    expect(find.byKey(const Key('workbench-program-monitor')), findsOneWidget);
    expect(find.byKey(const Key('workbench-inspector')), findsOneWidget);
    expect(find.byKey(const Key('workbench-timeline')), findsOneWidget);
    expectNoOverflow(tester);

    await pumpShell(tester, size: const Size(800, 900));
    expect(find.byKey(const Key('workbench-layout-narrow')), findsOneWidget);
    expect(find.byKey(const Key('workbench-zone-switcher')), findsOneWidget);
    expect(find.byKey(const Key('workbench-program-monitor')), findsOneWidget);
    expect(find.byKey(const Key('workbench-timeline')), findsNothing);
    await tapVisible(tester, find.byKey(const Key('workbench-zone-timeline')));
    expect(find.byKey(const Key('workbench-timeline')), findsOneWidget);
    expectNoOverflow(tester);

    await tapVisible(tester, find.byKey(const Key('workbench-zone-media')));
    expect(find.byKey(const Key('workbench-left-rail')), findsOneWidget);
    await tapVisible(tester, find.byKey(const Key('workbench-zone-inspector')));
    expect(find.byKey(const Key('workbench-inspector')), findsOneWidget);
    expectNoOverflow(tester);

    await pumpShell(tester, size: const Size(400, 720));
    expect(find.byKey(const Key('workbench-layout-compact')), findsOneWidget);
    expect(find.byKey(const Key('workbench-zone-switcher')), findsOneWidget);
    expectNoOverflow(tester);
  });

  testWidgets('top transport exposes status capsules, presets, export, and honesty', (
    tester,
  ) async {
    var exported = 0;
    final controller = StudioWorkbenchController();
    await pumpShell(
      tester,
      size: const Size(1440, 900),
      controller: controller,
      onExport: () => exported += 1,
    );
    expect(find.byKey(const Key('workbench-project-title')), findsOneWidget);
    expect(find.byKey(const Key('workbench-status-resolution')), findsOneWidget);
    expect(find.text('1920×1080'), findsOneWidget);
    expect(find.byKey(const Key('workbench-status-framerate')), findsOneWidget);
    expect(find.text('30 fps'), findsOneWidget);
    expect(find.byKey(const Key('workbench-status-colorspace')), findsOneWidget);
    expect(find.textContaining('Rec.709'), findsOneWidget);
    expect(find.textContaining('local preview'), findsWidgets);
    await tapVisible(tester, find.byKey(const Key('workbench-preset-color')));
    expect(controller.preset, WorkbenchWorkspacePreset.color);
    expect(controller.rail, WorkbenchRailDestination.filters);
    expect(controller.inspectorTab, WorkbenchInspectorTab.color);
    await tapVisible(tester, find.byKey(const Key('workbench-export')));
    expect(exported, 1);
  });

  testWidgets('left rail switches media, prefab catalog, and twelve tool panels', (
    tester,
  ) async {
    final controller = StudioWorkbenchController();
    await pumpShell(
      tester,
      size: const Size(1440, 900),
      controller: controller,
    );
    expect(find.byKey(const Key('workbench-media-clip-v1-a')), findsOneWidget);
    await tester.enterText(find.byKey(const Key('workbench-rail-search')), 'star');
    await tester.pump();
    expect(find.byKey(const Key('workbench-media-clip-v1-a')), findsNothing);
    expect(find.byKey(const Key('workbench-media-clip-v2-sticker')), findsOneWidget);

    await tapVisible(tester, find.byKey(const Key('workbench-rail-filters')));
    expect(find.byType(PrefabAssetBrowser), findsOneWidget);
    expect(find.text(PrefabAssetLibraryPanel.title), findsOneWidget);

    await tapVisible(tester, find.byKey(const Key('workbench-rail-tools')));
    expect(EditingBayPanelId.values, hasLength(12));
    for (final panel in EditingBayPanelId.values) {
      expect(
        find.byKey(Key('workbench-tool-${panel.panelKey}')),
        findsOneWidget,
      );
    }
  });

  testWidgets('program monitor steps frames, switches aspect, and toggles safe areas', (
    tester,
  ) async {
    final controller = StudioWorkbenchController();
    await pumpShell(
      tester,
      size: const Size(1440, 900),
      controller: controller,
    );
    expect(find.byKey(const Key('workbench-timecode')), findsOneWidget);
    expect(find.text('00:00:00:00'), findsOneWidget);
    expect(find.byKey(const Key('workbench-monitor-overlay')), findsOneWidget);
    expect(find.textContaining('Hero open'), findsWidgets);
    await tapVisible(tester, find.byKey(const Key('workbench-frame-forward')));
    expect(controller.playheadFrame, 1);
    expect(find.text('00:00:00:01'), findsOneWidget);
    await tapVisible(tester, find.byKey(const Key('workbench-frame-back')));
    expect(controller.playheadFrame, 0);
    await tapVisible(tester, find.byKey(const Key('workbench-play')));
    expect(controller.playing, isTrue);
    await tapVisible(tester, find.byKey(const Key('workbench-play')));
    expect(controller.playing, isFalse);
    await tapVisible(tester, find.byKey(const Key('workbench-aspect-9x16')));
    expect(controller.aspect, WorkbenchAspectRatio.portrait9x16);
    await tapVisible(tester, find.byKey(const Key('workbench-aspect-1x1')));
    expect(controller.aspect, WorkbenchAspectRatio.square1x1);
    await tapVisible(tester, find.byKey(const Key('workbench-safe-title')));
    expect(controller.titleSafe, isTrue);
    expect(find.byKey(const Key('workbench-safe-title-guide')), findsOneWidget);
    await tapVisible(tester, find.byKey(const Key('workbench-safe-action')));
    expect(controller.actionSafe, isTrue);
    expect(find.byKey(const Key('workbench-safe-action-guide')), findsOneWidget);
    expectNoOverflow(tester);
  });

  testWidgets('inspector tabs drive parameters, keyframes, and motion marks', (
    tester,
  ) async {
    final controller = StudioWorkbenchController();
    await pumpShell(
      tester,
      size: const Size(1440, 900),
      controller: controller,
    );
    expect(find.byKey(const Key('workbench-param-scale')), findsOneWidget);
    expect(find.byKey(const Key('workbench-param-opacity')), findsOneWidget);
    expect(find.byKey(const Key('workbench-keyframe-opacity')), findsWidgets);
    // Hero open already has an opacity key at 0; toggling at the playhead removes it.
    expect(
      controller.clipHasChannel(AdmittedKeyframeChannel.opacity),
      isTrue,
    );
    await tapVisible(tester, find.byKey(const Key('workbench-keyframe-opacity')).first);
    expect(
      controller.clipHasChannel(AdmittedKeyframeChannel.opacity),
      isFalse,
    );
    await tapVisible(tester, find.byKey(const Key('workbench-keyframe-opacity')).first);
    expect(
      controller.clipHasChannel(AdmittedKeyframeChannel.opacity),
      isTrue,
    );

    await tapVisible(tester, find.byKey(const Key('workbench-inspector-tab-audio')));
    expect(find.byKey(const Key('workbench-param-gain')), findsOneWidget);

    await tapVisible(tester, find.byKey(const Key('workbench-inspector-tab-motion')));
    expect(find.byKey(const Key('workbench-motion-lane')), findsOneWidget);
    expect(find.textContaining('Opacity keyframe'), findsWidgets);

    await tapVisible(tester, find.byKey(const Key('workbench-inspector-tab-capabilities')));
    expect(
      find.byKey(const Key('workbench-inspector-tool-hdr-color-capability-panel')),
      findsOneWidget,
    );
  });

  testWidgets('timeline selects clips, splits, marks transitions, and uses list alternatives', (
    tester,
  ) async {
    final controller = StudioWorkbenchController();
    await pumpShell(
      tester,
      size: const Size(1440, 900),
      controller: controller,
    );
    expect(find.byKey(const Key('workbench-track-track-v1')), findsOneWidget);
    expect(find.byKey(const Key('workbench-clip-clip-v1-a')), findsOneWidget);
    expect(find.byKey(const Key('workbench-transition-tx-v1-dissolve')), findsOneWidget);
    expect(find.byKey(const Key('workbench-transition-tx-v1-luma')), findsOneWidget);
    expect(find.text('Dissolve'), findsOneWidget);
    expect(find.text('Luma wipe'), findsOneWidget);

    await tapVisible(tester, find.byKey(const Key('workbench-clip-clip-v1-b')));
    expect(controller.selectedClipId, 'clip-v1-b');

    controller.seekToFrame(150);
    await tester.pump();
    final before = controller.selectedTrack!.clips.length;
    await tapVisible(tester, find.byKey(const Key('workbench-split')));
    expect(controller.selectedTrack!.clips.length, before + 1);
    await tapVisible(tester, find.byKey(const Key('workbench-undo')));
    expect(controller.selectedTrack!.clips.length, before);
    await tapVisible(tester, find.byKey(const Key('workbench-redo')));
    expect(controller.selectedTrack!.clips.length, before + 1);
    await tapVisible(tester, find.byKey(const Key('workbench-undo')));

    await tapVisible(tester, find.byKey(const Key('workbench-clip-clip-v1-a')));
    final endBefore = controller.selectedClip!.endFrame;
    await tapVisible(tester, find.byKey(const Key('workbench-trim')));
    expect(controller.selectedClip!.endFrame, lessThan(endBefore));

    await tapVisible(tester, find.byKey(const Key('workbench-alt-nudgeFrame')));
    expect(controller.selectedClip!.startFrame, 1);

    await tapVisible(tester, find.byKey(const Key('workbench-alt-jumpIn')));
    expect(controller.playheadFrame, 1);

    await tapVisible(tester, find.byKey(const Key('workbench-snap')));
    expect(controller.snapEnabled, isFalse);
    expectNoOverflow(tester);
  });

  testWidgets('ruler click and keyboard arrows move the playhead', (tester) async {
    final controller = StudioWorkbenchController();
    await pumpShell(
      tester,
      size: const Size(1440, 900),
      controller: controller,
    );
    await tester.tap(find.byKey(const Key('workbench-ruler')));
    await tester.pump();
    expect(controller.playheadFrame, greaterThan(0));
    final mid = controller.playheadFrame;
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(controller.playheadFrame, mid + 1);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pump();
    expect(controller.playheadFrame, mid);
  });

  testWidgets('reduced motion zeroes chrome duration and keeps program marks', (
    tester,
  ) async {
    await pumpShell(
      tester,
      size: const Size(1440, 900),
      disableAnimations: true,
    );
    final ctx = tester.element(find.byKey(StudioWorkbenchShell.shellKey));
    final policy = MotionLanguagePolicy.of(ctx);
    expect(policy.reducedMotion, isTrue);
    expect(policy.chromeFeedbackDuration, Duration.zero);
    expect(policy.retainProgramMotion, isTrue);
    expect(find.byKey(const Key('workbench-transition-tx-v1-dissolve')), findsOneWidget);
    expect(find.byKey(const Key('workbench-clip-clip-v1-a')), findsOneWidget);
  });

  testWidgets('I-055 high-contrast paper/ink theme is not overwritten', (
    tester,
  ) async {
    late ColorScheme kept;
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
        home: Builder(
          builder: (context) {
            return Scaffold(
              body: StudioWorkbenchShell(
                widthOverride: 1440,
                controller: StudioWorkbenchController(),
              ),
            );
          },
        ),
      ),
    );
    await tester.pump();
    kept = Theme.of(
      tester.element(find.byKey(StudioWorkbenchShell.shellKey)),
    ).colorScheme;
    expect(kept.surface, const Color(0xFFFFFFFF));
    expect(kept.onSurface, const Color(0xFF000000));
    expect(kept.primary, const Color(0xFF000000));
    expect(kept.error, const Color(0xFF7A0000));
    expect(find.text(StudioWorkbenchShell.honestyCopy), findsOneWidget);
    expect(
      EditingBayTokens.looksLikeHighContrast(
        Theme.of(tester.element(find.byKey(StudioWorkbenchShell.shellKey))),
      ),
      isTrue,
    );
  });
}
