import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_media_cache/studio_media_cache.dart';
import 'package:studio_editor_ui/default_workbench_live_preview.dart';
import 'package:studio_editor_ui/pro_timeline_editor.dart';
import 'package:studio_editor_ui/professional_workbench_panels.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/workbench_motion_language.dart';
import 'package:studio_editor_ui/workbench_session.dart';

Widget _wrap(Widget child) {
  return MaterialApp(
    theme: EditingBayTokens.themeData(),
    home: Scaffold(
      body: SingleChildScrollView(child: child),
    ),
  );
}

Map<String, dynamic> _cloneJson(Map<String, dynamic> json) =>
    jsonDecode(jsonEncode(json)) as Map<String, dynamic>;

void main() {
  group('T1: undoable restore when only professional/keyframes/previewStrength/media/captionSidecars/fontRefUris differ', () {
    test('restoreProjectJsonUndoable captures all 6 fields before mutation and supports undo/redo', () {
      // Build pre-restore and post-restore JSON snapshots differing ONLY in the 6 fields.
      final builderPre = DesktopWorkbenchSession();
      addTearDown(builderPre.dispose);
      builderPre.professional.duck(false);
      builderPre.professional.setMixer('A1', 'gain', -3.0);
      builderPre.setKeyframe(AdmittedKeyframeChannel.opacity, 0.75);
      builderPre.setPreviewStrength(0.4);
      builderPre.putMedia(
        MediaBinEntry(
          source: MediaCacheSource(
            assetId: 'm-pre',
            sourceHash: 'a' * 64,
            uri: 'media/pre.mp4',
            durationUs: 4000000,
          ),
          name: 'pre.mp4',
          type: MediaBinType.video,
        ),
      );
      builderPre.putCaptionSidecar(
        const WorkbenchCaptionSidecar(
          id: 'cap-pre',
          uri: 'captions/pre.srt',
          format: 'srt',
          hash: 'sha256-pre',
        ),
      );
      builderPre.putFontRefUri('title', 'fonts/pre.ttf');
      final preJson = _cloneJson(builderPre.toProjectJson());

      final builderPost = DesktopWorkbenchSession();
      addTearDown(builderPost.dispose);
      builderPost.professional.duck(true);
      builderPost.professional.setMixer('A1', 'gain', -9.0);
      builderPost.setKeyframe(AdmittedKeyframeChannel.opacity, 0.25);
      builderPost.setPreviewStrength(0.85);
      builderPost.putMedia(
        MediaBinEntry(
          source: MediaCacheSource(
            assetId: 'm-post',
            sourceHash: 'b' * 64,
            uri: 'media/post.mp4',
            durationUs: 4000000,
          ),
          name: 'post.mp4',
          type: MediaBinType.video,
        ),
      );
      builderPost.putCaptionSidecar(
        const WorkbenchCaptionSidecar(
          id: 'cap-post',
          uri: 'captions/post.srt',
          format: 'srt',
          hash: 'sha256-post',
        ),
      );
      builderPost.putFontRefUri('title', 'fonts/post.ttf');
      final targetJson = _cloneJson(builderPost.toProjectJson());

      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      expect(s.restoreProjectJson(preJson), isTrue);
      expect(s.undoDepth, 0);
      final preSnapshotJson = _cloneJson(s.toProjectJson());

      expect(s.restoreProjectJsonUndoable(targetJson), isTrue);
      expect(s.undoDepth, 1);
      expect(s.professionalPanelPreview['ducking'], isTrue);
      expect(s.keyframes.length, 1);
      expect(s.keyframes.first.value, closeTo(0.25, 1e-6));
      expect(s.previewStrength, closeTo(0.85, 1e-6));
      expect(s.media.map((e) => e.id).toList(), ['m-post']);
      expect(s.captionSidecars.map((e) => e.id).toList(), ['cap-post']);
      expect(s.fontRefUriById['title'], 'fonts/post.ttf');

      final postSnapshotJson = _cloneJson(s.toProjectJson());

      // Undo must restore ALL 6 fields to pre-restore values.
      s.undo();
      expect(s.undoDepth, 0);
      expect(s.redoDepth, 1);
      expect(jsonEncode(s.toProjectJson()), jsonEncode(preSnapshotJson));
      expect(s.professionalPanelPreview['ducking'], isFalse);
      expect(s.keyframes.first.value, closeTo(0.75, 1e-6));
      expect(s.previewStrength, closeTo(0.4, 1e-6));
      expect(s.media.map((e) => e.id).toList(), ['m-pre']);
      expect(s.captionSidecars.map((e) => e.id).toList(), ['cap-pre']);
      expect(s.fontRefUriById['title'], 'fonts/pre.ttf');

      // Redo must re-apply ALL 6 fields.
      s.redo();
      expect(s.undoDepth, 1);
      expect(s.redoDepth, 0);
      expect(jsonEncode(s.toProjectJson()), jsonEncode(postSnapshotJson));
    });

    test('restoreAutosaveRecord is undoable/redoable when only professional/keyframes/previewStrength differ', () {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);

      s.setPreviewStrength(0.35);
      s.setKeyframe(AdmittedKeyframeChannel.opacity, 0.6);
      s.professional.duck(true);
      final rec = s.recordAutosaveSnapshot(label: 'only-6-fields');
      final autosaveFp = jsonEncode(s.toProjectJson());

      // Mutate only those fields (clips/tracks untouched).
      s.setPreviewStrength(0.9);
      s.setKeyframe(AdmittedKeyframeChannel.opacity, 0.2);
      s.professional.duck(false);
      final preRestoreFp = jsonEncode(s.toProjectJson());
      final undoBefore = s.undoDepth;

      expect(s.professional.restoreAutosaveRecord(rec.id), isTrue);
      expect(s.undoDepth, undoBefore + 1);
      expect(jsonEncode(s.toProjectJson()), autosaveFp);

      s.undo();
      expect(jsonEncode(s.toProjectJson()), preRestoreFp);

      s.redo();
      expect(jsonEncode(s.toProjectJson()), autosaveFp);
    });
  });

  group('T2: restore failure and existing restore semantics', () {
    test('malformed/missing-field Map returns false without mutating state or undoDepth', () {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);

      s.setPreviewStrength(0.55);
      final beforeJson = jsonEncode(s.toProjectJson());
      final undoBefore = s.undoDepth;

      expect(s.restoreProjectJsonUndoable(<String, dynamic>{}), isFalse);
      expect(
        s.restoreProjectJsonUndoable(<String, dynamic>{
          'clips': 'not-a-list',
          'tracks': <Object?>[],
        }),
        isFalse,
      );
      expect(s.undoDepth, undoBefore);
      expect(jsonEncode(s.toProjectJson()), beforeJson);
    });

    test('identical content restore does not push undo; preserves keyframesExpanded & projectGeneration', () {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);

      s.setKeyframesExpanded(true);
      final genBefore = s.projectGeneration;
      final sameJson = _cloneJson(s.toProjectJson());
      expect(s.restoreProjectJsonUndoable(sameJson), isTrue);
      expect(s.undoDepth, 0);
      expect(s.keyframesExpanded, isTrue);
      expect(s.projectGeneration, genBefore);

      // Different content restore also preserves keyframesExpanded & generation.
      final diffJson = _cloneJson(s.toProjectJson());
      diffJson['previewStrength'] = 0.25;
      expect(s.restoreProjectJsonUndoable(diffJson), isTrue);
      expect(s.undoDepth, 1);
      expect(s.keyframesExpanded, isTrue);
      expect(s.projectGeneration, genBefore);
    });

    test('undoable restore inside active panel session pushes to localUndo and panelLocalUndo restores pre-restore state', () {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);

      s.beginPanelSession(label: 'test-panel');
      s.setPreviewStrength(0.7);
      final preRestoreStrength = s.previewStrength;
      final globalUndoBefore = s.undoDepth;
      final targetJson = _cloneJson(s.toProjectJson());
      targetJson['previewStrength'] = 0.15;
      expect(s.restoreProjectJsonUndoable(targetJson), isTrue);
      expect(s.undoDepth, globalUndoBefore);
      expect(s.canPanelLocalUndo, isTrue);
      expect(s.previewStrength, closeTo(0.15, 1e-6));

      s.panelLocalUndo();
      expect(s.previewStrength, closeTo(preRestoreStrength, 1e-6));
      s.cancelPanelSession();
    });
  });

  group('T3: DefaultWorkbenchLivePreview slider gesture grouping & safe teardown', () {
    testWidgets('all 3 channel sliders & LUT slider group drag into 1 undo step and respect drag-back semantics', (tester) async {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      s.applyPrefab(
        assetId: 'lut.neutral-calibration',
        label: 'Neutral',
        type: 'lutCube',
      );

      await tester.pumpWidget(
        _wrap(DefaultWorkbenchLivePreview(session: s, controls: true)),
      );
      await tester.pumpAndSettle();

      // 1. Test all 3 keyframe channels: multi-tick drag -> 1 undo step, live previewValue updates.
      for (final ch in AdmittedKeyframeChannel.values) {
        final sliderFinder = find.byKey(Key('default-keyframe-${ch.name}'));
        expect(sliderFinder, findsOneWidget);
        final slider = tester.widget<Slider>(sliderFinder);
        final undoBefore = s.undoDepth;
        final initialVal = s.previewValue(ch);

        final v1 = ch == AdmittedKeyframeChannel.gain ? -12.0 : 0.4;
        final v2 = ch == AdmittedKeyframeChannel.gain ? -6.0 : 0.7;
        final v3 = ch == AdmittedKeyframeChannel.gain ? -3.0 : 0.85;

        slider.onChangeStart!(initialVal);
        slider.onChanged!(v1);
        expect(s.previewValue(ch), closeTo(v1, 1e-6));
        slider.onChanged!(v2);
        expect(s.previewValue(ch), closeTo(v2, 1e-6));
        slider.onChanged!(v3);
        expect(s.previewValue(ch), closeTo(v3, 1e-6));
        slider.onChangeEnd!(v3);
        await tester.pump();

        expect(s.undoDepth, undoBefore + 1, reason: 'channel ${ch.name} drag must merge into 1 undo step');
        expect(s.hasActivePanelSession, isFalse);

        s.undo();
        expect(s.previewValue(ch), closeTo(initialVal, 1e-6));
      }

      // 2. Drag-back semantics on opacity channel:
      // 2a. With NO pre-existing keyframe at playhead, dragging away and back to default still adds a keyframe (1 step).
      {
        final slider = tester.widget<Slider>(
          find.byKey(const Key('default-keyframe-opacity')),
        );
        final undoBefore = s.undoDepth;
        final defaultVal = s.previewValue(AdmittedKeyframeChannel.opacity);
        expect(s.keyframes.where((k) => k.channel == AdmittedKeyframeChannel.opacity), isEmpty);

        slider.onChangeStart!(defaultVal);
        slider.onChanged!(0.5);
        slider.onChanged!(defaultVal);
        slider.onChangeEnd!(defaultVal);
        await tester.pump();

        expect(s.undoDepth, undoBefore + 1);
        expect(s.keyframes.where((k) => k.channel == AdmittedKeyframeChannel.opacity), isNotEmpty);
      }

      // 2b. With a PRE-EXISTING keyframe at playhead, dragging away and back to its original value adds 0 steps.
      {
        final slider = tester.widget<Slider>(
          find.byKey(const Key('default-keyframe-opacity')),
        );
        final undoBefore = s.undoDepth;
        final existingVal = s.previewValue(AdmittedKeyframeChannel.opacity);

        slider.onChangeStart!(existingVal);
        slider.onChanged!(0.35);
        slider.onChanged!(existingVal);
        slider.onChangeEnd!(existingVal);
        await tester.pump();

        expect(s.undoDepth, undoBefore);
      }

      // 3. Direct onChanged without onChangeStart still works immediately.
      {
        final slider = tester.widget<Slider>(
          find.byKey(const Key('default-keyframe-opacity')),
        );
        final undoBefore = s.undoDepth;
        slider.onChanged!(0.55);
        expect(s.previewValue(AdmittedKeyframeChannel.opacity), closeTo(0.55, 1e-6));
        expect(s.undoDepth, undoBefore + 1);
      }

      // 4. LUT strength slider: multi-tick drag -> 1 undo step; drag back to original -> 0 steps.
      {
        final lutSlider = tester.widget<Slider>(
          find.byKey(const Key('default-lut-strength')),
        );
        final initStrength = s.previewStrength;
        final undoBefore = s.undoDepth;

        lutSlider.onChangeStart!(initStrength);
        lutSlider.onChanged!(0.2);
        lutSlider.onChanged!(0.5);
        lutSlider.onChanged!(0.8);
        lutSlider.onChangeEnd!(0.8);
        await tester.pump();

        expect(s.undoDepth, undoBefore + 1);
        expect(s.previewStrength, closeTo(0.8, 1e-6));

        // Drag back to 0.8 -> 0 steps.
        lutSlider.onChangeStart!(0.8);
        lutSlider.onChanged!(0.3);
        lutSlider.onChanged!(0.8);
        lutSlider.onChangeEnd!(0.8);
        await tester.pump();
        expect(s.undoDepth, undoBefore + 1);

        s.undo();
        expect(s.previewStrength, closeTo(initStrength, 1e-6));
      }
    });

    testWidgets('interrupted drag during dispose (with outer listener setState), controls=false, session switch, and LUT removal finishes safely via microtask', (tester) async {
      // 1. Dispose while dragging with an outer StatefulBuilder listening to session and calling setState.
      {
        final s = DesktopWorkbenchSession();
        addTearDown(s.dispose);
        var showPreview = true;
        late StateSetter outerSetState;

        await tester.pumpWidget(
          MaterialApp(
            theme: EditingBayTokens.themeData(),
            home: Scaffold(
              body: StatefulBuilder(
                builder: (context, setState) {
                  outerSetState = setState;
                  return ListenableBuilder(
                    listenable: s,
                    builder: (context, _) => showPreview
                        ? SingleChildScrollView(
                            child: DefaultWorkbenchLivePreview(
                              session: s,
                              controls: true,
                            ),
                          )
                        : const SizedBox.shrink(),
                  );
                },
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final slider = tester.widget<Slider>(
          find.byKey(const Key('default-keyframe-opacity')),
        );
        slider.onChangeStart!(1.0);
        slider.onChanged!(0.4);
        expect(s.hasActivePanelSession, isTrue);

        // Unmount DefaultWorkbenchLivePreview mid-drag while outer listener is still mounted!
        outerSetState(() => showPreview = false);
        await tester.pump();
        await tester.pump();

        expect(tester.takeException(), isNull);
        expect(s.hasActivePanelSession, isFalse);
      }

      // 2. Dispose preview AND synchronously dispose session mid-drag -> microtask skips disposed session cleanly.
      {
        final s = DesktopWorkbenchSession();
        await tester.pumpWidget(
          _wrap(DefaultWorkbenchLivePreview(session: s, controls: true)),
        );
        await tester.pumpAndSettle();

        final slider = tester.widget<Slider>(
          find.byKey(const Key('default-keyframe-opacity')),
        );
        slider.onChangeStart!(1.0);
        slider.onChanged!(0.3);
        expect(s.hasActivePanelSession, isTrue);

        await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
        s.dispose();
        await tester.pump();
        expect(tester.takeException(), isNull);
      }

      // 3. controls switched from true to false mid-drag.
      {
        final s = DesktopWorkbenchSession();
        addTearDown(s.dispose);
        await tester.pumpWidget(
          _wrap(DefaultWorkbenchLivePreview(session: s, controls: true)),
        );
        await tester.pumpAndSettle();

        final slider = tester.widget<Slider>(
          find.byKey(const Key('default-keyframe-opacity')),
        );
        slider.onChangeStart!(1.0);
        slider.onChanged!(0.5);
        expect(s.hasActivePanelSession, isTrue);

        await tester.pumpWidget(
          _wrap(DefaultWorkbenchLivePreview(session: s, controls: false)),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(s.hasActivePanelSession, isFalse);
      }

      // 4. session switched to a new session mid-drag.
      {
        final s1 = DesktopWorkbenchSession();
        final s2 = DesktopWorkbenchSession();
        addTearDown(s1.dispose);
        addTearDown(s2.dispose);
        await tester.pumpWidget(
          _wrap(DefaultWorkbenchLivePreview(session: s1, controls: true)),
        );
        await tester.pumpAndSettle();

        final slider = tester.widget<Slider>(
          find.byKey(const Key('default-keyframe-opacity')),
        );
        slider.onChangeStart!(1.0);
        slider.onChanged!(0.6);
        expect(s1.hasActivePanelSession, isTrue);

        await tester.pumpWidget(
          _wrap(DefaultWorkbenchLivePreview(session: s2, controls: true)),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(s1.hasActivePanelSession, isFalse);
        expect(s2.hasActivePanelSession, isFalse);
      }

      // 5. LUT removed while dragging default-lut-strength.
      {
        final s = DesktopWorkbenchSession();
        addTearDown(s.dispose);
        s.applyPrefab(
          assetId: 'lut.neutral-calibration',
          label: 'Neutral',
          type: 'lutCube',
        );
        await tester.pumpWidget(
          _wrap(
            ListenableBuilder(
              listenable: s,
              builder: (_, _) =>
                  DefaultWorkbenchLivePreview(session: s, controls: true),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final lutSlider = tester.widget<Slider>(
          find.byKey(const Key('default-lut-strength')),
        );
        lutSlider.onChangeStart!(s.previewStrength);
        lutSlider.onChanged!(0.45);
        expect(s.hasActivePanelSession, isTrue);

        // Remove the LUT while the drag is active so the LUT slider disappears.
        s.removePrefab(s.appliedPrefabs.first.id);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(s.hasActivePanelSession, isFalse);
      }
    });
  });

  group('T4: direct programmatic setKeyframe remains 1 undo step per call', () {
    test('direct setKeyframe calls record 1 step each and undo/redo cleanly', () {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);

      s.setKeyframe(AdmittedKeyframeChannel.opacity, 0.8);
      s.setKeyframe(AdmittedKeyframeChannel.opacity, 0.4);
      expect(s.undoDepth, 2);
      expect(s.previewValue(AdmittedKeyframeChannel.opacity), closeTo(0.4, 1e-6));

      s.undo();
      expect(s.previewValue(AdmittedKeyframeChannel.opacity), closeTo(0.8, 1e-6));

      s.redo();
      expect(s.previewValue(AdmittedKeyframeChannel.opacity), closeTo(0.4, 1e-6));
    });
  });

  group('T5: history cap (default 100, custom 3, oldest dropped) & full-stack splitAllAtPlayhead', () {
    test('default maxHistoryEntries is 100 and drops oldest 20 after 120 edits', () {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      expect(DesktopWorkbenchSession.defaultMaxHistoryEntries, 100);
      expect(s.maxHistoryEntries, 100);

      for (var i = 1; i <= 120; i++) {
        s.setPreviewStrength(i / 200.0);
      }
      expect(s.undoDepth, 100);

      for (var i = 0; i < 100; i++) {
        s.undo();
      }
      expect(s.undoDepth, 0);
      expect(s.canUndo, isFalse);
      // Oldest 20 snapshots were dropped, so undoing 100 times lands at edit #20 (not initial 1.0).
      expect(s.previewStrength, closeTo(20 / 200.0, 1e-6));
    });

    test('maxHistoryEntries: 3 caps _undo, _redo, localUndo, localRedo and drops oldest', () {
      final s = DesktopWorkbenchSession(maxHistoryEntries: 3);
      addTearDown(s.dispose);

      // 5 edits -> _undo holds states after edits 2, 3, 4 (state 5 is live).
      for (var i = 1; i <= 5; i++) {
        s.setPreviewStrength(i * 0.1);
      }
      expect(s.undoDepth, 3);

      // Undo 3 times -> _redo has 3 entries (states 3, 4, 5).
      s.undo();
      s.undo();
      s.undo();
      expect(s.undoDepth, 0);
      expect(s.redoDepth, 3);
      expect(s.previewStrength, closeTo(0.2, 1e-6));

      // Verify _redo cap directly with maxHistoryEntries: 2 on a fresh session.
      final sRedo = DesktopWorkbenchSession(maxHistoryEntries: 2);
      addTearDown(sRedo.dispose);
      sRedo.setPreviewStrength(0.1);
      sRedo.setPreviewStrength(0.2);
      sRedo.setPreviewStrength(0.3);
      expect(sRedo.undoDepth, 2);
      sRedo.undo();
      sRedo.undo();
      expect(sRedo.redoDepth, 2);

      // Panel localUndo / localRedo capped at 3.
      s.beginPanelSession(label: 'cap-panel');
      for (var i = 1; i <= 5; i++) {
        s.setPreviewStrength(0.1 + i * 0.15);
      }
      var localUndoSteps = 0;
      while (s.canPanelLocalUndo) {
        s.panelLocalUndo();
        localUndoSteps++;
      }
      expect(localUndoSteps, 3);
      expect(s.canPanelLocalUndo, isFalse);
      // Oldest 2 local entries dropped -> lands at i == 2 (0.1 + 0.30 = 0.40).
      expect(s.previewStrength, closeTo(0.40, 1e-6));

      var localRedoSteps = 0;
      while (s.canPanelLocalRedo) {
        s.panelLocalRedo();
        localRedoSteps++;
      }
      expect(localRedoSteps, 3);
      expect(s.canPanelLocalRedo, isFalse);
      expect(s.previewStrength, closeTo(0.1 + 5 * 0.15, 1e-6));
      s.cancelPanelSession();
    });

    test('full-stack splitAllAtPlayhead preserves original selection on undo() and panelLocalUndo()', () {
      // Global stack full (maxHistoryEntries: 3).
      final s = DesktopWorkbenchSession(maxHistoryEntries: 3);
      addTearDown(s.dispose);
      s.selectClip('clip-v1');
      s.setPreviewStrength(0.2);
      s.setPreviewStrength(0.3);
      s.setPreviewStrength(0.4);
      expect(s.undoDepth, 3);
      expect(s.clips.firstWhere((c) => c.id == 'clip-v1').selected, isTrue);

      s.scrubTo(2000000);
      s.splitAllAtPlayhead();
      expect(s.undoDepth, 3);

      s.undo();
      expect(
        s.clips.firstWhere((c) => c.id == 'clip-v1').selected,
        isTrue,
        reason: 'full-stack global splitAllAtPlayhead + undo() must restore original clip selection',
      );

      // Active panel localUndo stack full (maxHistoryEntries: 3).
      final sp = DesktopWorkbenchSession(maxHistoryEntries: 3);
      addTearDown(sp.dispose);
      sp.selectClip('clip-v1');
      sp.beginPanelSession(label: 'split-panel');
      sp.setPreviewStrength(0.2);
      sp.setPreviewStrength(0.3);
      sp.setPreviewStrength(0.4);
      expect(sp.canPanelLocalUndo, isTrue);
      expect(sp.clips.firstWhere((c) => c.id == 'clip-v1').selected, isTrue);

      sp.scrubTo(2000000);
      sp.splitAllAtPlayhead();
      expect(sp.canPanelLocalUndo, isTrue);

      sp.panelLocalUndo();
      expect(
        sp.clips.firstWhere((c) => c.id == 'clip-v1').selected,
        isTrue,
        reason: 'full-stack panel splitAllAtPlayhead + panelLocalUndo() must restore original clip selection',
      );
      sp.cancelPanelSession();
    });

    test('maxHistoryEntries < 1 throws ArgumentError', () {
      expect(() => DesktopWorkbenchSession(maxHistoryEntries: 0), throwsArgumentError);
      expect(() => DesktopWorkbenchSession(maxHistoryEntries: -5), throwsArgumentError);
    });
  });

  group('T6: ProTimelineEditor zero round-trips on rebuild & scrubTo', () {
    testWidgets('ProTimelineEditor collapsed, expanded, and scrubTo rebuilds add 0 debugProfessionalJsonRoundTrips', (tester) async {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);

      await tester.pumpWidget(
        MaterialApp(
          theme: EditingBayTokens.themeData(),
          home: Scaffold(
            body: SizedBox(
              width: 900,
              height: 420,
              child: ProTimelineEditor(session: s),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Collapsed rebuild + scrubs.
      s.setKeyframesExpanded(false);
      await tester.pumpAndSettle();
      final rt0 = s.debugProfessionalJsonRoundTrips;
      s.scrubTo(1000000);
      await tester.pump();
      s.scrubTo(2500000);
      await tester.pump();
      expect(s.debugProfessionalJsonRoundTrips - rt0, 0);

      // Expanded rebuild + scrubs.
      final rt1 = s.debugProfessionalJsonRoundTrips;
      s.setKeyframesExpanded(true);
      await tester.pump();
      s.scrubTo(3000000);
      await tester.pump();
      s.scrubTo(4000000);
      await tester.pump();
      expect(s.debugProfessionalJsonRoundTrips - rt1, 0);
    });

    test('trackKindFor and isAudioTrack match stored and missing trackKinds with 0 round trips', () {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      final p = s.professional;

      final rt0 = s.debugProfessionalJsonRoundTrips;
      expect(p.trackKindFor('V1'), 'video');
      expect(p.trackKindFor('A1'), 'audio');
      expect(p.trackKindFor('C1'), 'caption');
      expect(p.isAudioTrack('A1'), isTrue);
      expect(p.isAudioTrack('V1'), isFalse);
      expect(s.debugProfessionalJsonRoundTrips - rt0, 0);

      // With explicit stored trackKinds overriding prefix.
      final json = _cloneJson(s.toProjectJson());
      json['professional'] = <String, dynamic>{
        'trackKinds': <String, dynamic>{
          'T_CUSTOM_AUDIO': 'audio',
          'A1': 'video',
          'T_CAP': 'caption',
        },
      };
      expect(s.restoreProjectJson(json), isTrue);

      final rt1 = s.debugProfessionalJsonRoundTrips;
      expect(p.trackKindFor('T_CUSTOM_AUDIO'), 'audio');
      expect(p.isAudioTrack('T_CUSTOM_AUDIO'), isTrue);
      expect(p.trackKindFor('A1'), 'video');
      expect(p.isAudioTrack('A1'), isFalse);
      expect(p.trackKindFor('T_CAP'), 'caption');
      expect(s.debugProfessionalJsonRoundTrips - rt1, 0);
    });
  });

  group('T7: mixer read-only paths add 0 round trips and display values match', () {
    test('isAudioTrack and mixerTwoPass* getters add 0 round trips and return exact values', () {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      final p = s.professional;

      final rt0 = s.debugProfessionalJsonRoundTrips;
      expect(p.isAudioTrack('A1'), isTrue);
      expect(p.mixerTwoPassEnabled, isFalse);
      expect(p.mixerTwoPassTargetLufs, -14.0);
      expect(p.mixerTwoPassCeilingDbTp, -1.0);
      expect(s.debugProfessionalJsonRoundTrips - rt0, 0);

      final json = _cloneJson(s.toProjectJson());
      json['professional'] = <String, dynamic>{
        'mixerTwoPass': <String, dynamic>{
          'enabled': true,
          'targetLufs': -16.0,
          'ceilingDbTp': -1.5,
        },
      };
      expect(s.restoreProjectJson(json), isTrue);

      final rt1 = s.debugProfessionalJsonRoundTrips;
      expect(p.mixerTwoPassEnabled, isTrue);
      expect(p.mixerTwoPassTargetLufs, -16.0);
      expect(p.mixerTwoPassCeilingDbTp, -1.5);
      expect(s.debugProfessionalJsonRoundTrips - rt1, 0);
    });

    testWidgets('mixer panel displays configured mixer gain/pan/ducking values accurately', (tester) async {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      s.professional.setMixer('A1', 'gain', -6.0);
      s.professional.setMixer('A1', 'pan', 0.25);
      s.professional.duck(true);

      await tester.pumpWidget(
        MaterialApp(
          theme: EditingBayTokens.themeData(),
          home: Scaffold(
            body: SizedBox(
              width: 480,
              height: 800,
              child: ProfessionalInspector(
                controller: s.professional,
                tab: '混音',
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final gainSlider = tester.widget<Slider>(
        find.byKey(const Key('pro-mixer-A1-gain')),
      );
      final panSlider = tester.widget<Slider>(
        find.byKey(const Key('pro-mixer-A1-pan')),
      );
      expect(gainSlider.value, closeTo(-6.0, 1e-6));
      expect(panSlider.value, closeTo(0.25, 1e-6));

      final duckSwitch = tester.widget<SwitchListTile>(
        find.widgetWithText(SwitchListTile, '自动闪避（双路 PCM）'),
      );
      expect(duckSwitch.value, isTrue);
    });
  });

  group('T8: Web safety & forbidden barrel import guard on all 5 modified product files', () {
    test('none of the 5 modified product files import dart:io or forbidden barrels', () {
      const files = [
        'lib/workbench_session.dart',
        'lib/default_workbench_live_preview.dart',
        'lib/professional_nle_adapter.dart',
        'lib/professional_workbench_controller.dart',
        'lib/professional_workbench_panels.dart',
      ];
      for (final rel in files) {
        final content = File(rel).readAsStringSync();
        expect(
          content.contains("import 'dart:io'") || content.contains('import "dart:io"'),
          isFalse,
          reason: '$rel must not import dart:io',
        );
        expect(
          content.contains('package:studio_editor_ui/studio_editor_ui.dart'),
          isFalse,
          reason: '$rel must not import studio_editor_ui barrel',
        );
        expect(
          content.contains('package:studio_sdk/studio_sdk.dart'),
          isFalse,
          reason: '$rel must not import studio_sdk barrel',
        );
      }
    });
  });
}
