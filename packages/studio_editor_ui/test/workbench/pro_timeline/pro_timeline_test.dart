import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:studio_editor_ui/live_filter_preview.dart';
import 'package:studio_editor_ui/live_transition_preview.dart';
import 'package:studio_editor_ui/live_caption_overlay.dart';
import 'package:studio_editor_ui/keyframe_curve_mini_graph.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_editor_ui/desktop_interaction.dart';
import 'package:studio_editor_ui/pro_timeline_editor.dart';
import 'package:studio_editor_ui/default_workbench_live_preview.dart';
import 'package:studio_editor_ui/program_compositor_monitor.dart';
import 'package:studio_editor_ui/workbench_motion_language.dart';

void main() {
  late DesktopWorkbenchSession s;
  setUp(() => s = DesktopWorkbenchSession());
  tearDown(() => s.dispose());
  test(
    'PCM peak reduction is measured, deterministic and rejects nonfinite input',
    () {
      expect(
        AudioWaveformPeaks.fromPcm([.1, -.8, .2, .4], bucketSize: 2).values,
        [.8, .4],
      );
      expect(
        () => AudioWaveformPeaks.fromPcm([double.nan]),
        throwsArgumentError,
      );
      expect(
        () => AudioWaveformPeaks.fromPcm([0], bucketSize: 0),
        throwsArgumentError,
      );
    },
  );
  test('filmstrip density follows zoom', () {
    const a = FilmstripPainter(pixelsPerSecond: 50, durationSeconds: 4);
    const b = FilmstripPainter(pixelsPerSecond: 150, durationSeconds: 4);
    expect(b.frameCount, greaterThan(a.frameCount));
  });
  test('markers and track flags roundtrip JSON and undo', () {
    s.scrubTo(2000000);
    s.toggleMarker();
    expect(s.markers, [2000000]);
    s.undo();
    expect(s.markers, isEmpty);
    s.redo();
    s.setTrack('A1', muted: true, solo: true, visible: false, gainDb: -6);
    s.toggleSnapping();
    final restored = DesktopWorkbenchSession();
    addTearDown(restored.dispose);
    expect(
      restored.restoreProjectJson(jsonDecode(jsonEncode(s.toProjectJson()))),
      isTrue,
    );
    expect(restored.toProjectJson(), s.toProjectJson());
    s.bindDraft(draftId: 'new');
    expect(s.markers, isEmpty);
    expect(s.snapping, isTrue);
  });
  test('solo isolates other tracks and mute wins', () {
    s.setTrack('V1', solo: true);
    expect(s.trackAudible('A1'), isFalse);
    expect(s.trackAudible('V1'), isTrue);
    s.setTrack('V1', muted: true);
    expect(s.trackAudible('V1'), isFalse);
    s.undo();
    expect(s.trackAudible('V1'), isTrue);
  });
  test('locked drag refuses edits with explicit explanation', () {
    s.setTrack('V1', locked: true);
    expect(s.editClip('clip-v1', startUs: 200000), isFalse);
    expect(s.editMessage, contains('锁定'));
    expect(s.clips.first.startUs, 0);
  });
  test('move is one reversible command and overlaps fail closed', () {
    final before = s.toProjectJson();
    expect(s.editClip('clip-v2', startUs: 6000000), isTrue);
    final after = s.toProjectJson();
    s.undo();
    expect(s.toProjectJson(), before);
    s.redo();
    expect(s.toProjectJson(), after);
    expect(s.editClip('clip-v2', startUs: 3000000), isFalse);
    expect(s.editMessage, contains('重叠'));
  });
  for (final left in [true, false]) {
    test('trim to head left=$left is reversible including source offset', () {
      s.selectClip('clip-v1');
      s.scrubTo(2000000);
      final before = s.toProjectJson();
      s.trimSelectionToPlayhead(left: left);
      final c = s.clips.first;
      expect(c.durationUs, 2000000);
      expect(c.sourceInUs, left ? 2000000 : 0);
      s.undo();
      expect(s.toProjectJson(), before);
      s.redo();
      expect(s.clips.first.durationUs, 2000000);
    });
  }
  test('split all preserves selection on undo and excludes locked tracks', () {
    s.selectClip('clip-v2');
    s.scrubTo(2000000);
    s.setTrack('A1', locked: true);
    final before = s.toProjectJson();
    s.splitAllAtPlayhead();
    expect(s.clips.where((c) => c.trackId == 'V1').length, 3);
    expect(s.clips.where((c) => c.trackId == 'A1').length, 1);
    final after = s.toProjectJson();
    s.undo();
    expect(s.toProjectJson(), before);
    s.redo();
    expect(s.toProjectJson(), after);
  });
  test('snapping considers head edges and zero and can be disabled', () {
    s.scrubTo(2500000);
    expect(s.snapPosition('clip-v2', 2540000), 2500000);
    expect(s.snapPosition('clip-v2', 4030000), 4000000);
    expect(s.snapPosition('clip-v2', 30000), 0);
    s.toggleSnapping();
    expect(s.snapPosition('clip-v2', 2540000), 2540000);
  });
  test(
    'keyframes and filter strength persist with strict undo and interpolation',
    () {
      s.setKeyframe(AdmittedKeyframeChannel.opacity, 0);
      s.scrubTo(2000000);
      s.setKeyframe(AdmittedKeyframeChannel.opacity, 1);
      s.scrubTo(1000000);
      expect(s.previewValue(AdmittedKeyframeChannel.opacity), .5);
      s.setPreviewStrength(.4);
      final saved = s.toProjectJson();
      s.undo();
      expect(s.previewStrength, 1);
      s.redo();
      expect(s.previewStrength, .4);
      final restored = DesktopWorkbenchSession();
      addTearDown(restored.dispose);
      expect(
        restored.restoreProjectJson(jsonDecode(jsonEncode(saved))),
        isTrue,
      );
      expect(restored.previewValue(AdmittedKeyframeChannel.opacity), .5);
      s.bindDraft(draftId: 'new');
      expect(s.keyframes, isEmpty);
      expect(s.previewStrength, 1);
    },
  );
  test('new shortcut reference is complete', () {
    for (final id in [
      DesktopShortcutId.toggleSnapping,
      DesktopShortcutId.toggleMarker,
      DesktopShortcutId.trimInToHead,
      DesktopShortcutId.trimOutToHead,
      DesktopShortcutId.splitAll,
    ]) {
      expect(officialDesktopShortcutSpecs.any((spec) => spec.id == id), isTrue);
    }
  });
  testWidgets('professional track controls waveform and clip handles render', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            height: 300,
            child: ProTimelineEditor(
              session: s,
              audioPeaks: {
                'clip-a1': AudioWaveformPeaks.fromPcm([
                  .1,
                  -.7,
                  .99,
                ], bucketSize: 1),
              },
            ),
          ),
        ),
      ),
    );
    expect(find.byKey(const Key('filmstrip-clip-v1')), findsOneWidget);
    expect(find.byKey(const Key('waveform-clip-a1')), findsOneWidget);
    expect(find.byKey(const Key('trim-left-clip-v1')), findsOneWidget);
    expect(find.byKey(const Key('trim-right-clip-v1')), findsOneWidget);
    final oldEnd = s.clips.first.endUs;
    await tester.drag(
      find.byKey(const Key('trim-right-clip-v1')),
      const Offset(-35, 0),
    );
    await tester.pump();
    expect(s.clips.first.endUs, lessThan(oldEnd));
    s.undo();
    await tester.pump();
    expect(s.clips.first.endUs, oldEnd);
    s.redo();
    await tester.pump();
    expect(s.clips.first.endUs, lessThan(oldEnd));
    expect(tester.takeException(), isNull);
  });
  testWidgets('empty default live preview and inspector do not overflow', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: DefaultWorkbenchLivePreview(session: s, controls: true),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'hub start uses current-draft LUT transition caption and keyframe previews',
    (tester) async {
      tester.view.physicalSize = const Size(1440, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        StudioDesktopShellApp(
          session: s,
          kindOverride: StudioPlatformUxKind.linuxDesktop,
          interactionOverride: DesktopInteractionPlatform.linux,
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('creation-hub-start')));
      await tester.pumpAndSettle();
      s.applyPrefab(
        assetId: 'lut.neutral-calibration',
        label: 'Neutral',
        type: 'lutCube',
      );
      s.applyPrefab(
        assetId: 'transition.dissolve.short',
        label: 'Dissolve',
        type: 'transitionPreset',
      );
      s.applyPrefab(
        assetId: 'caption.style.high-contrast-bottom',
        label: 'Caption',
        type: 'captionStyle',
      );
      s.setKeyframe(AdmittedKeyframeChannel.opacity, .8);
      await tester.pumpAndSettle();
      // Aligned with c5010d38 (t506u): center preview hosts ProgramCompositorMonitor
      // only, while DefaultWorkbenchLivePreview(controls: true) stays in the sidebar.
      expect(find.byType(LiveFilterPreviewCanvas), findsNothing);
      expect(find.byType(LiveTransitionPreviewCanvas), findsNothing);
      expect(find.byType(LiveCaptionOverlay), findsNothing);
      expect(find.byType(ProgramCompositorMonitor), findsOneWidget);
      final livePreviewFinder = find.byType(DefaultWorkbenchLivePreview);
      expect(livePreviewFinder, findsOneWidget);
      expect(
        tester.widget<DefaultWorkbenchLivePreview>(livePreviewFinder).controls,
        isTrue,
      );
      expect(find.byType(KeyframeCurveMiniGraph), findsNWidgets(3));
      final graph = tester.widget<KeyframeCurveMiniGraph>(
        find.byType(KeyframeCurveMiniGraph).first,
      );
      expect(graph.marks, s.keyframes);
      expect(find.byKey(const Key('default-lut-strength')), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('N M brackets split-all keys and text-field protection', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      StudioDesktopShellApp(
        session: s,
        initialRoute: StudioDesktopRoute.workbench,
        kindOverride: StudioPlatformUxKind.linuxDesktop,
        interactionOverride: DesktopInteractionPlatform.linux,
      ),
    );
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.keyN);
    expect(s.snapping, isFalse);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyM);
    expect(s.markers, [0]);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyM);
    expect(s.markers, isEmpty);
    s.selectClip('clip-v1');
    s.scrubTo(2000000);
    await tester.sendKeyEvent(LogicalKeyboardKey.bracketLeft);
    expect(s.clips.first.startUs, 2000000);
    s.undo();
    await tester.sendKeyEvent(LogicalKeyboardKey.bracketRight);
    expect(s.clips.first.endUs, 2000000);
    s.undo();
    final n = s.clips.length;
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyB);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    expect(s.clips.length, n + 2);
    s.undo();
    expect(s.clips.length, n);
    await tester.pump();
    await tester.tap(find.byKey(const Key('workbench-title')));
    await tester.pump();
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('workbench-title-field')));
    await tester.pumpAndSettle();
    expect(isTextEditingFocus(), isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyN);
    expect(s.snapping, isFalse);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyM);
    expect(s.markers, isEmpty);
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'audio without PCM is explicitly unavailable rather than synthetic',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(height: 300, child: ProTimelineEditor(session: s)),
          ),
        ),
      );
      expect(find.text('未生成 PCM 波形'), findsOneWidget);
      expect(find.byKey(const Key('waveform-clip-a1')), findsNothing);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              height: 300,
              child: ProTimelineEditor(
                session: s,
                audioPeaks: {
                  'clip-a1': AudioWaveformPeaks.fromPcm([
                    .1,
                    -.7,
                    .99,
                  ], bucketSize: 1),
                },
              ),
            ),
          ),
        ),
      );
      expect(find.text('未生成 PCM 波形'), findsNothing);
      final canvas = tester.widget<CustomPaint>(
        find.byKey(const Key('waveform-clip-a1')),
      );
      final waveform = canvas.painter! as AudioWaveformPainter;
      expect(waveform.peaks.values, [.1, .7, .99]);
      s.setTrack('A1', muted: true);
      await tester.pump();
      final muted =
          tester
                  .widget<CustomPaint>(
                    find.byKey(const Key('waveform-clip-a1')),
                  )
                  .painter!
              as AudioWaveformPainter;
      expect(muted.muted, isTrue);
      expect(tester.takeException(), isNull);
    },
  );
}
