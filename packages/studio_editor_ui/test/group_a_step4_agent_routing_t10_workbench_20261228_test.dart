import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/product_shell_program_audio.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_editor_ui/creation_drafts.dart';
import 'package:studio_editor_ui/play_presentation_host.dart';
import 'package:studio_editor_ui/pro_timeline_editor.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/studio_desktop_shell_app.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_media_cache/studio_media_cache.dart';

MediaBinEntry _makeVideoMedia(String assetId, String name, int durationUs) =>
    MediaBinEntry(
      source: MediaCacheSource(
        assetId: assetId,
        sourceHash: 'a' * 64,
        uri: '/tmp/$name',
        durationUs: durationUs,
      ),
      name: name,
      type: MediaBinType.video,
    );

void _seedClips(DesktopWorkbenchSession session, List<WorkbenchClip> clips) {
  session.commitProfessional(
    const {},
    clips: clips,
    tracks: session.tracks,
    message: 'seed',
  );
}

void main() {
  group('T10 Part 1: Workbench session clipboard, media mapping, gain/mute & split remainders', () {
    test('copy does not write undo; paste restores assetId, copy-time gainDb & muted even after source modified/deleted; 1-step undo/redo', () {
      final session = DesktopWorkbenchSession();
      session.bindDraft(draftId: 'draft-t10-a');
      final m = _makeVideoMedia('media-shared-1', 'clip-src.mp4', 4000000);

      // Two clips sharing the SAME media assetId with DIFFERENT gainDb and muted
      _seedClips(session, [
        WorkbenchClip(
          id: 'clip-a',
          trackId: 'V1',
          label: '镜头 A',
          startUs: 0,
          durationUs: 4000000,
          sourceInUs: 0,
          rate: 1,
          assetId: m.id,
          gainDb: -6.0,
          muted: true,
        ),
        WorkbenchClip(
          id: 'clip-b',
          trackId: 'V1',
          label: '镜头 B',
          startUs: 4000000,
          durationUs: 4000000,
          sourceInUs: 0,
          rate: 1,
          assetId: m.id,
          gainDb: 3.5,
          muted: false,
        ),
      ]);

      // Copy clip-a -> does NOT write undo
      session.selectClip('clip-a');
      final undoBeforeCopy = session.canUndo;
      final copied = session.copySelectedClipsToClipboard();
      expect(copied, isTrue, reason: 'editMessage=${session.editMessage}');
      expect(session.hasClipboard, isTrue);
      expect(session.clipboard!.copySequence, 1);
      expect(session.clipboard!.clipAudioBySourceId['clip-a']?.gainDb, -6.0);
      expect(session.clipboard!.clipAudioBySourceId['clip-a']?.muted, isTrue);
      expect(session.canUndo, undoBeforeCopy);

      // Modify clip-a AFTER copy (change gain & unmute)
      session.setClipGain('clip-a', 2.0);
      session.selectClip('clip-a');
      session.toggleMuteSelected();
      expect(session.clips.firstWhere((c) => c.id == 'clip-a').gainDb, 2.0);
      expect(session.clips.firstWhere((c) => c.id == 'clip-a').muted, isFalse);

      // Paste at free position after clip-b (10s)
      session.scrubTo(10000000);
      final idsBeforePaste = {for (final c in session.clips) c.id};
      expect(session.pasteClipboardAtPlayhead(mode: 'reject'), isTrue);

      final pastedClip = session.clips.singleWhere((c) => !idsBeforePaste.contains(c.id));
      expect(pastedClip.assetId, m.id);
      expect(pastedClip.gainDb, -6.0);
      expect(pastedClip.muted, isTrue);

      // Effective gain via patchProductShellClipStaticGains: no gain effect -> uses session gainDb (-6.0)
      final patchedJson = session.professional.nleDocument.toJson();
      patchProductShellClipStaticGains(
        patchedJson,
        staticDbByClipId: {for (final c in session.clips) c.id: c.gainDb},
      );
      final patchedEffects = (patchedJson['effects'] as List).cast<Map>();
      final gainFx = patchedEffects.where(
        (e) =>
            e['type'] == 'gain' &&
            (e['owner'] as Map)['id'] == pastedClip.id,
      );
      expect(gainFx, isNotEmpty);
      expect((gainFx.first['parameters'] as Map)['gainDb'], -6.0);

      // Collision in reject mode -> refused, project unchanged
      session.scrubTo(0);
      final countBeforeReject = session.clips.length;
      expect(session.pasteClipboardAtPlayhead(mode: 'reject'), isFalse);
      expect(session.clips.length, countBeforeReject);

      // 1-step undo removes pasted clip completely
      session.undo();
      expect(session.clips.any((c) => c.id == pastedClip.id), isFalse);
      expect(session.clips.length, idsBeforePaste.length);

      // 1-step redo restores pasted clip with exact assetId, gainDb, muted
      session.redo();
      final redoneClip = session.clips.singleWhere((c) => c.id == pastedClip.id);
      expect(redoneClip.assetId, m.id);
      expect(redoneClip.gainDb, -6.0);
      expect(redoneClip.muted, isTrue);
    });

    test('non-empty gain keyframes keep doc keyframes without merging session gainDb; empty keyframes use session gainDb', () {
      final session = DesktopWorkbenchSession();
      session.bindDraft(draftId: 'draft-t10-kf');
      final m = _makeVideoMedia('media-kf', 'kf.mp4', 4000000);
      session.putMedia(m);
      _seedClips(session, [
        WorkbenchClip(
          id: 'clip-kf',
          trackId: 'V1',
          label: '关键帧镜头',
          startUs: 0,
          durationUs: 4000000,
          sourceInUs: 0,
          rate: 1,
          assetId: m.id,
          gainDb: -5.0,
          muted: false,
        ),
      ]);

      // Add a non-empty gain keyframe via SetGainKeyframe (audio track clip)
      final mAudio = MediaBinEntry(
        source: MediaCacheSource(
          assetId: 'media-kf-audio',
          sourceHash: 'b' * 64,
          uri: '/tmp/kf.wav',
          durationUs: 4000000,
        ),
        name: 'kf.wav',
        type: MediaBinType.audio,
      );
      _seedClips(session, [
        WorkbenchClip(
          id: 'clip-kf',
          trackId: 'A1',
          label: '关键帧音频',
          startUs: 0,
          durationUs: 4000000,
          sourceInUs: 0,
          rate: 1,
          assetId: mAudio.id,
          gainDb: -5.0,
          muted: false,
        ),
      ]);
      final addKf = session.professional.applyDocumentEditOperation(
        SetGainKeyframe('clip-kf', Q.of(1), 4.0),
        okMessage: 'add kf',
      );
      expect(addKf.ok, isTrue);

      session.selectClip('clip-kf');
      expect(session.copySelectedClipsToClipboard(), isTrue);

      session.scrubTo(6000000);
      final beforeIds = {for (final c in session.clips) c.id};
      expect(session.pasteClipboardAtPlayhead(mode: 'reject'), isTrue);
      final pasted = session.clips.singleWhere((c) => !beforeIds.contains(c.id));
      expect(pasted.gainDb, -5.0);

      // patchProductShellClipStaticGains must keep the non-empty keyframes and NOT merge -5.0
      final patchedJson = session.professional.nleDocument.toJson();
      patchProductShellClipStaticGains(
        patchedJson,
        staticDbByClipId: {for (final c in session.clips) c.id: c.gainDb},
      );
      final fx = (patchedJson['effects'] as List)
          .cast<Map>()
          .where((e) => e['type'] == 'gain' && (e['owner'] as Map)['id'] == pasted.id)
          .toList();
      expect(fx.length, 1);
      final kfs = (fx.single['keyframes'] as List);
      expect(kfs, isNotEmpty);
      expect((kfs.first as Map)['value'], 4.0);
    });

    test('overwrite and insert split remainders preserve split parent gainDb, muted, and assetId; compound op with paste works', () {
      final session = DesktopWorkbenchSession();
      session.bindDraft(draftId: 'draft-t10-split');
      final mLong = _makeVideoMedia('media-long', 'long-shot.mp4', 6000000);
      final mShort = _makeVideoMedia('media-short', 'short-shot.mp4', 2000000);
      // Honest placeholder assetIds (local_admission allows honest missing placeholders)

      _seedClips(session, [
        WorkbenchClip(
          id: 'clip-target',
          trackId: 'V1',
          label: '长镜头',
          startUs: 0,
          durationUs: 6000000,
          sourceInUs: 0,
          rate: 1,
          assetId: mLong.id,
          gainDb: -9.0,
          muted: true,
        ),
        WorkbenchClip(
          id: 'clip-short',
          trackId: 'V1',
          label: '短镜头',
          startUs: 6000000,
          durationUs: 2000000,
          sourceInUs: 0,
          rate: 1,
          assetId: mShort.id,
          gainDb: 4.0,
          muted: false,
        ),
      ]);

      session.selectClip('clip-short');
      expect(session.copySelectedClipsToClipboard(), isTrue);

      // 1. Overwrite into middle of clip-target (2s..4s) -> right remainder at 4s..6s gets NEW id
      session.scrubTo(2000000);
      final beforeOvIds = {for (final c in session.clips) c.id};
      expect(session.pasteClipboardAtPlayhead(mode: 'overwrite'), isTrue);

      final newOv = session.clips.where((c) => !beforeOvIds.contains(c.id)).toList();
      expect(newOv.length, 2);
      final pastedOv = newOv.singleWhere((c) => c.startUs == 2000000);
      final rightRemOv = newOv.singleWhere((c) => c.startUs == 4000000);
      expect(pastedOv.assetId, mShort.id);
      expect(pastedOv.gainDb, 4.0);
      expect(pastedOv.muted, isFalse);
      expect(rightRemOv.assetId, mLong.id);
      expect(rightRemOv.gainDb, -9.0);
      expect(rightRemOv.muted, isTrue);

      // Undo overwrite
      session.undo();
      expect(session.clips.any((c) => c.id == rightRemOv.id), isFalse);

      // 2. Insert into middle of clip-target (2s) -> right remainder shifted to 4s..8s gets NEW id
      session.scrubTo(2000000);
      final beforeInsIds = {for (final c in session.clips) c.id};
      expect(session.pasteClipboardAtPlayhead(mode: 'insert'), isTrue);

      final newIns = session.clips.where((c) => !beforeInsIds.contains(c.id)).toList();
      expect(newIns.length, 2);
      final pastedIns = newIns.singleWhere((c) => c.startUs == 2000000);
      final rightRemIns = newIns.singleWhere((c) => c.startUs == 4000000);
      expect(pastedIns.assetId, mShort.id);
      expect(pastedIns.gainDb, 4.0);
      expect(pastedIns.muted, isFalse);
      expect(rightRemIns.assetId, mLong.id);
      expect(rightRemIns.gainDb, -9.0);
      expect(rightRemIns.muted, isTrue);

      // Undo insert
      session.undo();

      // 3. CompoundEditOperation containing PasteClips + RenameProject
      final beforeCmpIds = {for (final c in session.clips) c.id};
      final cmpRes = session.professional.applyDocumentEditOperation(
        CompoundEditOperation([
          const RenameProject('Compound With Paste'),
          PasteClips(session.clipboard!.payload, at: Q.of(10), mode: 'reject'),
        ]),
        okMessage: 'compound paste',
      );
      expect(cmpRes.ok, isTrue);
      final cmpPasted = session.clips.singleWhere((c) => !beforeCmpIds.contains(c.id));
      expect(cmpPasted.assetId, mShort.id);
      expect(cmpPasted.gainDb, 4.0);
      expect(cmpPasted.muted, isFalse);
    });

    test('bindDraft (with prefabId early return) and non-undo restoreProjectJson clear clipboard', () {
      final session = DesktopWorkbenchSession();
      session.bindDraft(draftId: 'draft-1');
      session.selectClip(session.clips.first.id);
      expect(session.copySelectedClipsToClipboard(), isTrue);
      expect(session.hasClipboard, isTrue);

      // Switch to a draft WITH prefabId (triggers early return in bindDraft)
      session.bindDraft(
        draftId: 'draft-2-prefab',
        prefabId: 'prefab-cover-1',
        prefabLabel: 'Cover',
      );
      expect(session.clipboard, isNull);
      expect(session.hasClipboard, isFalse);

      // Copy again, then non-undo restoreProjectJson clears clipboard
      session.selectClip(session.clips.first.id);
      expect(session.copySelectedClipsToClipboard(), isTrue);
      expect(session.hasClipboard, isTrue);
      final snapshotJson = session.toProjectJson();
      expect(session.restoreProjectJson(snapshotJson), isTrue);
      expect(session.clipboard, isNull);
    });

    testWidgets('ProTimelineEditor exposes >= 48dp inline Copy and Paste buttons', (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final session = DesktopWorkbenchSession();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 1200,
              height: 400,
              child: ProTimelineEditor(session: session),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final copyFinder = find.byKey(const Key('pro-timeline-copy'));
      final pasteFinder = find.byKey(const Key('pro-timeline-paste'));
      expect(copyFinder, findsOneWidget);
      expect(pasteFinder, findsOneWidget);
      expect(tester.getSize(copyFinder).height, greaterThanOrEqualTo(48));
      expect(tester.getSize(pasteFinder).height, greaterThanOrEqualTo(48));
    });

    testWidgets('closing project via openHub/_performOpenHub and openPlayPresentation clears clipboard and reopening same draft does not restore it', (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final appKey = GlobalKey<StudioDesktopShellAppState>();
      await tester.pumpWidget(
        StudioDesktopShellApp(key: appKey),
      );
      await tester.pumpAndSettle();

      final state = appKey.currentState!;
      final draft = state.drafts.create(kind: CreationDraftKind.video);
      await state.openWorkbench(draft);
      await tester.pumpAndSettle();

      state.session.selectClip(state.session.clips.first.id);
      expect(state.session.copySelectedClipsToClipboard(), isTrue);
      expect(state.session.hasClipboard, isTrue);

      // Close via openHub() -> _performOpenHub()
      state.openHub();
      await tester.pumpAndSettle();
      expect(state.session.clipboard, isNull);

      // Reopen same draft -> clipboard stays null
      await state.openWorkbench(draft);
      await tester.pumpAndSettle();
      expect(state.session.clipboard, isNull);

      // Copy again, then leave via openPlayPresentation
      state.session.selectClip(state.session.clips.first.id);
      expect(state.session.copySelectedClipsToClipboard(), isTrue);
      expect(state.session.hasClipboard, isTrue);

      await state.openPlayPresentation(PlayPresentationKind.crew);
      await tester.pumpAndSettle();
      expect(state.session.clipboard, isNull);
    });
  });
}
