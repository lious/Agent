import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/shell_panel_host.dart';
import 'package:studio_editor_ui/studio_platform_ux.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/compact_workbench_drawer.dart';
import 'package:studio_editor_ui/creation_drafts.dart';
import 'package:studio_editor_ui/desktop_interaction.dart';
import 'package:studio_editor_ui/desktop_workbench_shell.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/workbench_motion_language.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_media_cache/studio_media_cache.dart';

Map<String, dynamic> _normalizedPersisted(DesktopWorkbenchSession s) {
  final json = jsonDecode(jsonEncode(s.toProjectJson())) as Map<String, dynamic>;
  json.remove('playheadUs');
  json.remove('snapping');
  final clips = json['clips'] as List? ?? const [];
  for (final c in clips) {
    if (c is Map) c.remove('selected');
  }
  final media = json['media'] as List? ?? const [];
  for (final m in media) {
    if (m is Map) m.remove('offline');
  }
  final captions = json['captionSidecars'] as List? ?? const [];
  for (final cap in captions) {
    if (cap is Map) cap.remove('offline');
  }
  return json;
}

String _fp(DesktopWorkbenchSession s) => jsonEncode(_normalizedPersisted(s));

({double p50, double p95, double max}) _statsMs(List<int> micros) {
  final sorted = List<int>.of(micros)..sort();
  double at(double q) {
    final idx = ((sorted.length - 1) * q).round().clamp(0, sorted.length - 1);
    return sorted[idx] / 1000.0;
  }
  return (p50: at(0.50), p95: at(0.95), max: sorted.last / 1000.0);
}

void main() {
  group('Group A Step 1: T1 item-by-item undo/redo & snapshot completion', () {
    test('T1: caption sidecar, font ref, in/out points, snapping preference', () {
      final s = DesktopWorkbenchSession();

      // 1. Caption sidecar
      final beforeCap = _fp(s);
      s.putCaptionSidecar(
        const WorkbenchCaptionSidecar(
          id: 'cap-1',
          uri: '/tmp/a.srt',
          format: 'srt',
          hash: 'sha256-a',
        ),
      );
      final afterCap = _fp(s);
      expect(afterCap, isNot(beforeCap));
      expect(s.captionSidecars.length, 1);
      s.undo();
      expect(s.captionSidecars, isEmpty);
      expect(_fp(s), beforeCap);
      s.redo();
      expect(s.captionSidecars.length, 1);
      expect(_fp(s), afterCap);

      // 2. Font ref URI
      final beforeFont = _fp(s);
      s.putFontRefUri('font-zh', '/tmp/noto.ttf');
      final afterFont = _fp(s);
      expect(afterFont, isNot(beforeFont));
      expect(s.fontRefUriById['font-zh'], '/tmp/noto.ttf');
      s.undo();
      expect(s.fontRefUriById.containsKey('font-zh'), isFalse);
      expect(_fp(s), beforeFont);
      s.redo();
      expect(s.fontRefUriById['font-zh'], '/tmp/noto.ttf');
      expect(_fp(s), afterFont);

      // 3. In/Out points via shortcuts
      s.playheadUs = 1500000;
      final beforeIn = _fp(s);
      s.handleShortcut(DesktopShortcutId.markIn);
      expect(s.inPointUs, 1500000);
      final afterIn = _fp(s);
      expect(afterIn, isNot(beforeIn));
      s.undo();
      expect(s.inPointUs, isNull);
      expect(_fp(s), beforeIn);
      s.redo();
      expect(s.inPointUs, 1500000);
      expect(_fp(s), afterIn);

      s.playheadUs = 3500000;
      final beforeOut = _fp(s);
      s.handleShortcut(DesktopShortcutId.markOut);
      expect(s.outPointUs, 3500000);
      final afterOut = _fp(s);
      s.undo();
      expect(s.outPointUs, isNull);
      expect(_fp(s), beforeOut);
      s.redo();
      expect(s.outPointUs, 3500000);
      expect(_fp(s), afterOut);

      // 4. Snapping is an edit preference: undoing another edit keeps current snapping
      expect(s.snapping, isTrue);
      s.toggleMarker();
      s.toggleSnapping();
      expect(s.snapping, isFalse);
      s.undo();
      expect(s.snapping, isFalse, reason: 'snapping preference must be kept across undo');
    });

    test('T1b: clip, track, marker, media import & relink undo/redo', () {
      final s = DesktopWorkbenchSession();
      final clipId = s.clips.first.id;
      final trackId = s.tracks.first.id;

      // Clip gain
      final beforeGain = _fp(s);
      s.setClipGain(clipId, -6.0);
      final afterGain = _fp(s);
      s.undo();
      expect(_fp(s), beforeGain);
      s.redo();
      expect(_fp(s), afterGain);

      // Track mute
      final beforeTrack = _fp(s);
      s.setTrack(trackId, muted: true);
      final afterTrack = _fp(s);
      s.undo();
      expect(_fp(s), beforeTrack);
      s.redo();
      expect(_fp(s), afterTrack);

      // Marker
      final beforeMarker = _fp(s);
      s.playheadUs = 500000;
      s.toggleMarker();
      final afterMarker = _fp(s);
      s.undo();
      expect(_fp(s), beforeMarker);
      s.redo();
      expect(_fp(s), afterMarker);

      // Media import & relink
      final beforeMedia = _fp(s);
      final entry1 = MediaBinEntry(
        source: MediaCacheSource(
          assetId: 'm-t1',
          uri: '/tmp/clip.mp4',
          sourceHash: '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef',
          durationUs: 2000000,
        ),
        name: 'clip.mp4',
        type: MediaBinType.video,
        offline: true,
      );
      s.putMedia(entry1);
      final afterImport = _fp(s);
      s.undo();
      expect(_fp(s), beforeMedia);
      s.redo();
      expect(_fp(s), afterImport);

      final beforeRelink = _fp(s);
      s.relinkMedia(
        'm-t1',
        MediaBinEntry(
          source: MediaCacheSource(
            assetId: 'm-t1-new',
            uri: '/tmp/clip_moved.mp4',
            sourceHash: '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef',
            durationUs: 2000000,
          ),
          name: 'clip_moved.mp4',
          type: MediaBinType.video,
        ),
      );
      final afterRelink = _fp(s);
      s.undo();
      expect(_fp(s), beforeRelink);
      s.redo();
      expect(_fp(s), afterRelink);

      // Keyframe
      final beforeKf = _fp(s);
      s.playheadUs = 250000;
      s.setKeyframe(AdmittedKeyframeChannel.values.first, 1.25);
      final afterKf = _fp(s);
      expect(afterKf, isNot(beforeKf));
      s.undo();
      expect(_fp(s), beforeKf);
      s.redo();
      expect(_fp(s), afterKf);

      // D5 audio (ducking)
      final beforeDuck = _fp(s);
      s.professional.duck(true);
      final afterDuck = _fp(s);
      expect(afterDuck, isNot(beforeDuck));
      s.undo();
      expect(_fp(s), beforeDuck);
      s.redo();
      expect(_fp(s), afterDuck);

      // D6 caption text
      final beforeCaption = _fp(s);
      s.professional.setPrimaryCaptionText('第一句动态字幕');
      final afterCaption = _fp(s);
      expect(afterCaption, isNot(beforeCaption));
      s.undo();
      expect(_fp(s), beforeCaption);
      s.redo();
      expect(_fp(s), afterCaption);

      // Real export/pre-render edit: finisherBake stays persisted & undoable
      final beforeBake = _fp(s);
      s.professional.planFinisherBake();
      final afterBake = _fp(s);
      expect(afterBake, isNot(beforeBake));
      expect(s.professionalData.containsKey('finisherBake'), isTrue);
      s.undo();
      expect(_fp(s), beforeBake);
      s.redo();
      expect(_fp(s), afterBake);
    });
  });

  group('Group A Step 1: T2 & T3 mobile panel auto session & leave guards', () {
    testWidgets('T2: compact drawer auto-starts session, 5 edits -> Apply = 1 step, Cancel preserves redo', (tester) async {
      final s = DesktopWorkbenchSession();
      final drafts = CreationDraftsController();
      drafts.open(drafts.drafts.first.id);

      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final controllers = ShellPanelControllers();
      final profile = StudioPlatformUxProfile.resolve(width: 390);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
              body: DesktopWorkbenchShell(
                session: s,
                drafts: drafts,
                profile: profile,
                controllers: controllers,
                onBackToHub: () {},
                onOpenSettings: () {},
              ),
            ),
          ),
        );
      await tester.pumpAndSettle();

      final beforeOpenFp = _fp(s);
      expect(s.hasActivePanelSession, isFalse);

      // Tap bottom category to open compact drawer -> session auto-starts
      await tester.tap(find.byKey(Key(CompactBottomCategory.audio.keyName)));
      await tester.pumpAndSettle();
      expect(s.hasActivePanelSession, isTrue, reason: 'mobile drawer must auto-start panel session');

      // Perform 5 edits across category tab switches inside ONE outer mobile panel session
      s.setClipGain(s.clips.first.id, -3.0);
      await tester.tap(find.byKey(Key(CompactBottomCategory.effects.keyName)));
      await tester.pumpAndSettle();
      expect(s.hasActivePanelSession, isTrue, reason: 'switching category tab must stay in same outer session');
      expect(s.canUndo, isFalse, reason: 'switching category tab must not commit a global undo step');
      s.setTrack(s.tracks.first.id, muted: true);
      s.playheadUs = 1000000;
      s.toggleMarker();
      s.putFontRefUri('f-mobile', '/tmp/f.ttf');
      s.putCaptionSidecar(
        const WorkbenchCaptionSidecar(
          id: 'cap-mobile',
          uri: '/tmp/m.srt',
          format: 'srt',
          hash: 'sha256-m',
        ),
      );

      // Test local undo/redo inside panel session
      expect(s.canPanelLocalUndo, isTrue);
      s.panelLocalUndo();
      expect(s.captionSidecars, isEmpty);
      expect(s.canPanelLocalRedo, isTrue);
      s.panelLocalRedo();
      expect(s.captionSidecars.length, 1);

      // Tap Apply -> 1 global undo step, drawer closes
      await tester.tap(find.byKey(const Key('panel-session-apply-btn')));
      await tester.pumpAndSettle();
      expect(s.hasActivePanelSession, isFalse);
      expect(find.byKey(const Key('compact-inspector-drawer')), findsNothing, reason: 'Apply must close mobile drawer');
      expect(s.canUndo, isTrue);

      // Single undo returns to pre-open state, creating a redo entry
      s.undo();
      expect(_fp(s), beforeOpenFp);
      expect(s.canRedo, isTrue);

      // Round 2: open drawer, edit, then Cancel -> restores pre-open and preserves redo stack
      await tester.tap(find.byKey(Key(CompactBottomCategory.effects.keyName)));
      await tester.pumpAndSettle();
      expect(s.hasActivePanelSession, isTrue);

      s.setClipGain(s.clips.first.id, -9.0);
      await tester.tap(find.byKey(const Key('panel-session-cancel-btn')));
      await tester.pumpAndSettle();
      expect(s.hasActivePanelSession, isFalse);
      expect(_fp(s), beforeOpenFp);
      expect(s.canRedo, isTrue, reason: 'Cancel must preserve existing redo stack');
    });

    testWidgets('T3: compact drawer leave paths (close, re-tap, export, settings) guard unsaved edits', (tester) async {
      final s = DesktopWorkbenchSession();
      final drafts = CreationDraftsController();
      drafts.open(drafts.drafts.first.id);
      var settingsOpened = 0;

      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final controllers = ShellPanelControllers();
      final profile = StudioPlatformUxProfile.resolve(width: 390);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
              body: DesktopWorkbenchShell(
                session: s,
                drafts: drafts,
                profile: profile,
                controllers: controllers,
                onBackToHub: () {},
                onOpenSettings: () => settingsOpened++,
              ),
            ),
          ),
        );
      await tester.pumpAndSettle();

      // Open drawer, make NO edits (only select clip) -> close directly leaves no active session
      await tester.tap(find.byKey(Key(CompactBottomCategory.audio.keyName)));
      await tester.pumpAndSettle();
      expect(s.hasActivePanelSession, isTrue);
      s.selectClip(s.clips.first.id);
      expect(s.activePanelSessionHasChanges, isFalse, reason: 'selection alone must not count as panel change');

      // Re-tap same category -> closes cleanly without blocking
      await tester.tap(find.byKey(Key(CompactBottomCategory.audio.keyName)));
      await tester.pumpAndSettle();
      expect(s.hasActivePanelSession, isFalse);

      // Open drawer, make an edit, then tap Export -> blocked with inline leave buttons
      await tester.tap(find.byKey(Key(CompactBottomCategory.audio.keyName)));
      await tester.pumpAndSettle();
      s.setClipGain(s.clips.first.id, -4.0);
      await tester.pumpAndSettle();

      final exportBtn = find.byKey(const Key('compact-bottom-export-btn'));
      await tester.ensureVisible(exportBtn);
      await tester.tap(exportBtn);
      await tester.pumpAndSettle();
      expect(s.hasActivePanelSession, isTrue, reason: 'Export must not bypass active panel session with changes');
      expect(s.rightRail, isNot(WorkbenchRightRailKind.export));
      expect(find.text('应用并离开'), findsOneWidget);
      expect(find.text('取消并离开'), findsOneWidget);

      // Choose 取消并离开 -> rolls back and enters Export
      await tester.tap(find.byKey(const Key('panel-session-cancel-btn')));
      await tester.pumpAndSettle();
      expect(s.hasActivePanelSession, isFalse);
      expect(s.rightRail, WorkbenchRightRailKind.export);
      expect(s.clips.first.gainDb, 0.0);

      // Close export rail, open drawer, edit, tap Settings -> blocked, then 应用并离开
      s.closeRightRail();
      await tester.pumpAndSettle();
      final effectsBtn = find.byKey(Key(CompactBottomCategory.effects.keyName));
      await tester.ensureVisible(effectsBtn);
      await tester.tap(effectsBtn);
      await tester.pumpAndSettle();
      s.setClipGain(s.clips.first.id, -5.0);
      await tester.pumpAndSettle();

      final settingsBtn = find.byKey(const Key('compact-bottom-settings-btn'));
      await tester.ensureVisible(settingsBtn);
      await tester.tap(settingsBtn);
      await tester.pumpAndSettle();
      expect(settingsOpened, 0);
      expect(s.hasActivePanelSession, isTrue);

      await tester.tap(find.byKey(const Key('panel-session-apply-btn')));
      await tester.pumpAndSettle();
      expect(s.hasActivePanelSession, isFalse);
      expect(settingsOpened, 1);
      expect(s.clips.first.gainDb, -5.0);

      // Open drawer, edit, trigger external leave (e.g. switch project) -> Apply & Leave closes drawer
      final audioBtn = find.byKey(Key(CompactBottomCategory.audio.keyName));
      await tester.ensureVisible(audioBtn);
      await tester.tap(audioBtn);
      await tester.pumpAndSettle();
      s.setClipGain(s.clips.first.id, -6.5);
      await tester.pumpAndSettle();
      var switched = false;
      final allowed = s.professional.requestLeavePanelSession(
        destinationLabel: '切换工程',
        onLeave: () => switched = true,
      );
      expect(allowed, isFalse);
      await tester.pumpAndSettle();
      expect(find.text('应用并离开'), findsOneWidget);
      await tester.tap(find.byKey(const Key('panel-session-apply-btn')));
      await tester.pumpAndSettle();
      expect(switched, isTrue);
      expect(s.hasActivePanelSession, isFalse);
      expect(find.byKey(const Key('panel-session-mobile-bar')), findsNothing);
    });
  });

  group('Group A Step 1: T4 no-op, failed transaction, splitAllAtPlayhead', () {
    test('T4a: no-op edits and failed runEditTransaction keep undo/redo intact', () {
      final s = DesktopWorkbenchSession();
      final clipId = s.clips.first.id;
      final trackId = s.tracks.first.id;

      // Create 1 undo and 1 redo entry
      s.setClipGain(clipId, -2.0);
      s.setClipGain(clipId, -4.0);
      s.undo();
      expect(s.canUndo, isTrue);
      expect(s.canRedo, isTrue);
      final fpMid = _fp(s);

      // No-op setTrack
      final t0 = s.trackById(trackId);
      s.setTrack(trackId, muted: t0.muted, solo: t0.solo, locked: t0.locked);
      expect(s.canRedo, isTrue, reason: 'no-op setTrack must not clear redo');

      // No-op commitProfessional
      s.commitProfessional(s.professionalData, message: 'noop');
      expect(s.canRedo, isTrue, reason: 'no-op commitProfessional must not clear redo');

      // No-op transaction
      final committedNoop = s.runEditTransaction('noop', () {
        s.playheadUs = 123456;
      });
      expect(committedNoop, isFalse);
      expect(s.canRedo, isTrue);

      // Failed transaction rolls back completely and keeps redo intact
      expect(
        () => s.runEditTransaction('fail', () {
          s.setClipGain(clipId, -12.0);
          s.toggleMarker();
          throw StateError('boom');
        }),
        throwsStateError,
      );
      expect(_fp(s), fpMid);
      expect(s.canRedo, isTrue, reason: 'failed transaction must preserve redo stack');
    });

    test('T4b: splitAllAtPlayhead preserves in/out/captions/fonts and does not corrupt pre-panel history', () {
      final s = DesktopWorkbenchSession();
      s.playheadUs = 1000000;
      s.handleShortcut(DesktopShortcutId.markIn);
      s.playheadUs = 4000000;
      s.handleShortcut(DesktopShortcutId.markOut);
      s.putFontRefUri('f1', '/tmp/f1.ttf');
      s.putCaptionSidecar(
        const WorkbenchCaptionSidecar(
          id: 'c1',
          uri: '/tmp/c1.srt',
          format: 'srt',
          hash: 'sha256-c1',
        ),
      );
      final beforeSplit = _fp(s);
      s.playheadUs = s.clips.first.startUs + s.clips.first.durationUs ~/ 2;
      s.splitAllAtPlayhead();
      expect(_fp(s), isNot(beforeSplit));
      s.undo();
      expect(s.inPointUs, 1000000);
      expect(s.outPointUs, 4000000);
      expect(s.fontRefUriById['f1'], '/tmp/f1.ttf');
      expect(s.captionSidecars.length, 1);
      expect(_fp(s), beforeSplit);

      // Now inside a panel session: splitAllAtPlayhead must NOT corrupt pre-panel _undo.last
      s.setClipGain(s.clips.first.id, -3.0);
      final beforePanelEdit = _fp(s);
      s.beginPanelSession(label: '基础');
      s.playheadUs = s.clips.first.startUs + s.clips.first.durationUs ~/ 2;
      s.splitAllAtPlayhead();
      s.cancelPanelSession();
      expect(_fp(s), beforePanelEdit);
      // Undoing the pre-panel gain edit must still restore to beforeSplit (unsplit!)
      s.undo();
      expect(_fp(s), beforeSplit);
    });
  });

  group('Group A Step 1: T5 two-layer nested local undo, writeback, discard', () {
    test('T5: two-layer nested local undo/redo, discard preserves parent working copy, writeback = 1 step', () {
      final s = DesktopWorkbenchSession();
      final p = s.professional;

      // Create Layer 1 compound via real product path
      s.selectClip(s.clips.first.id);
      p.compound();

      // Clone Layer 1 child sequence into Layer 2 and point Layer 1's clip to it
      final docJson = jsonDecode(jsonEncode(p.nleDocument.toJson())) as Map<String, dynamic>;
      final seqs = docJson['sequences'] as List;
      final rootId = docJson['rootSequenceId'] as String;
      final l1Seq = seqs.firstWhere((sq) => (sq as Map)['id'] != rootId) as Map<String, dynamic>;
      final l2Seq = jsonDecode(jsonEncode(l1Seq)) as Map<String, dynamic>;
      l2Seq['id'] = 'seq_layer2';
      l2Seq['name'] = 'Layer 2';
      l2Seq['version'] = l1Seq['version'];
      for (final tr in l2Seq['tracks'] as List) {
        final trMap = tr as Map<String, dynamic>;
        trMap['id'] = 'tr_l2_${trMap['id']}';
        trMap['sequenceId'] = 'seq_layer2';
        for (final it in trMap['items'] as List) {
          final itMap = it as Map<String, dynamic>;
          itMap['trackId'] = trMap['id'];
          if (itMap['source'] != null) {
            itMap['id'] = 'clip_l2';
          } else {
            itMap['id'] = 'gap_l2_${itMap['id']}';
          }
        }
      }
      // Clone the root compound item schema to build nest_l2 inside Layer 1
      final rootSeq = seqs.firstWhere((sq) => (sq as Map)['id'] == rootId) as Map<String, dynamic>;
      Map<String, dynamic>? rootNestItem;
      for (final tr in rootSeq['tracks'] as List) {
        for (final it in (tr as Map)['items'] as List) {
          if (it is Map && it['source'] is Map && (it['source'] as Map)['kind'] == 'sequence') {
            rootNestItem = jsonDecode(jsonEncode(it)) as Map<String, dynamic>;
          }
        }
      }
      String? nestL2ClipId;
      for (final tr in l1Seq['tracks'] as List) {
        final items = (tr as Map)['items'] as List;
        for (var i = 0; i < items.length; i++) {
          final it = items[i];
          if (it is Map && it['source'] != null && nestL2ClipId == null && rootNestItem != null) {
            final cloned = jsonDecode(jsonEncode(rootNestItem)) as Map<String, dynamic>;
            cloned['id'] = 'nest_l2';
            cloned['trackId'] = tr['id'];
            cloned['timelineRange'] = it['timelineRange'];
            cloned['sourceRange'] = it['sourceRange'];
            cloned['source'] = {
              ...Map<String, dynamic>.from(cloned['source'] as Map),
              'id': 'seq_layer2',
              'version': l2Seq['version'],
            };
            items[i] = cloned;
            nestL2ClipId = 'nest_l2';
          }
        }
      }
      seqs.add(l2Seq);
      // Validate and seed
      final twoLayerDoc = doc.ProjectDocument.fromJson(docJson);
      final d = Map<String, dynamic>.from(s.professionalData);
      d['nleDocument'] = twoLayerDoc.toJson();
      s.commitProfessional(d, message: 'seed two-layer nested doc');

      // Enter Layer 1 and edit its working copy duration
      p.enterNestedEditable();
      expect(p.nestedEntryStack.length, 1);
      p.trimNestedChildClip('nest_l2', -10);
      final l1EditedDur = '${p.nestedChildWorkingCopy!['duration']}';

      // Enter Layer 2 from Layer 1
      p.enterNestedEditable(nestClipId: 'nest_l2');
      expect(p.nestedEntryStack.length, 2);
      final l2InitialDur = '${p.nestedChildWorkingCopy!['duration']}';

      // Edit Layer 2 twice and test local undo/redo
      p.trimNestedChildClip('clip_l2', -10);
      final l2After1 = '${p.nestedChildWorkingCopy!['duration']}';
      expect(l2After1, isNot(l2InitialDur));
      p.trimNestedChildClip('clip_l2', -10);
      final l2After2 = '${p.nestedChildWorkingCopy!['duration']}';
      expect(l2After2, isNot(l2After1));

      expect(p.canNestedLocalUndo, isTrue);
      expect(p.undoNestedLocal(), isTrue);
      expect('${p.nestedChildWorkingCopy!['duration']}', l2After1);
      expect(p.canNestedLocalRedo, isTrue);
      expect(p.redoNestedLocal(), isTrue);
      expect('${p.nestedChildWorkingCopy!['duration']}', l2After2);

      // Discard Layer 2 -> must restore Layer 1's unsaved working copy, not saved doc
      p.discardNestedExit();
      expect(p.nestedEntryStack.length, 1);
      expect('${p.nestedChildWorkingCopy!['duration']}', l1EditedDur);

      // Commit Layer 1 writeback with clamp policy -> 1 global undo step
      final beforeWritebackFp = _fp(s);
      p.setNestedLengthPolicy('clamp');
      p.commitNestedExit();
      expect(p.nestedEntryStack, isEmpty);
      expect(_fp(s), isNot(beforeWritebackFp));

      s.undo();
      expect(_fp(s), beforeWritebackFp);
    });
  });

  group('Group A Step 1: T6 undoable autosave restore', () {
    test('T6: restoreAutosaveRecord is undoable and redoable', () {
      final s = DesktopWorkbenchSession();
      final p = s.professional;
      final clipId = s.clips.first.id;

      s.setClipGain(clipId, -2.0);
      final rec = s.recordAutosaveSnapshot(label: 'snap-1');
      final snapFp = _fp(s);

      s.setClipGain(clipId, -8.0);
      final beforeRestoreFp = _fp(s);
      expect(beforeRestoreFp, isNot(snapFp));

      expect(p.restoreAutosaveRecord(rec.id), isTrue);
      expect(_fp(s), snapFp);
      expect(s.canUndo, isTrue);

      s.undo();
      expect(_fp(s), beforeRestoreFp, reason: 'undo after autosave restore must recover pre-restore state');

      s.redo();
      expect(_fp(s), snapFp);
    });
  });

  group('Group A Step 1: T7 demo and diagnostic operations', () {
    test('T7: demo/diagnostic/planning actions do not write project data or add undo history', () {
      final s = DesktopWorkbenchSession();
      final p = s.professional;
      final clipId = s.clips.first.id;

      // Seed 1 undo + 1 redo so we also verify redo is preserved
      s.setClipGain(clipId, -1.0);
      s.setClipGain(clipId, -3.0);
      s.undo();
      expect(s.canUndo, isTrue);
      expect(s.canRedo, isTrue);
      final beforeFp = _fp(s);

      p.runLoudnessComplianceAudit();
      expect(p.loudnessComplianceReport, isNotNull);
      p.runBusMixPreview();
      expect(p.busMixPlan, isNotNull);
      p.analyzeMasterQc();
      expect(p.qcReport, isNotNull);
      p.planSilenceJumpCut();
      expect(p.jumpCutNote, isNotNull);
      p.planCaptionBurnin();
      expect(p.captionBurninNote, isNotNull);
      p.planSplitEditHandle();
      expect(p.splitEditHandleNote, isNotNull);
      p.applyBatchColorPreview();
      expect(p.batchNote, isNotNull);

      expect(_fp(s), beforeFp, reason: 'demo/diagnostic actions must not mutate persisted project data');
      expect(s.canRedo, isTrue, reason: 'demo/diagnostic actions must not clear redo stack');
    });
  });

  group('Group A Step 1: T8 default workbench undo performance', () {
    for (final clipCount in [20, 200, 1000]) {
      test('T8 benchmark: $clipCount clips, 500 keyframes, embedded LUT (5 warmup, 50 samples)', () {
        final s = DesktopWorkbenchSession();
        // Seed embedded LUT (~100 KB)
        final lutText = List.generate(3000, (i) => '0.500000 0.500000 0.500000').join('\n');
        final clips = <WorkbenchClip>[
          for (var i = 0; i < clipCount; i++)
            WorkbenchClip(
              id: 'bench-c-$i',
              trackId: 't1',
              label: 'C$i',
              startUs: i * 1000000,
              durationUs: 900000,
            ),
        ];
        final prof = Map<String, dynamic>.from(s.professionalData)
          ..['embeddedLutText'] = lutText;
        s.commitProfessional(prof, clips: clips, message: 'seed bench');
        s.keyframes = [
          for (var i = 0; i < 500; i++)
            AdmittedKeyframeMark(
              channel: AdmittedKeyframeChannel.opacity,
              timeSeconds: i * 0.1,
              value: (i % 100) / 100.0,
              interpolation: AdmittedKeyframeInterpolation.linear,
            ),
        ];

        final editUs = <int>[];
        final undoUs = <int>[];
        final redoUs = <int>[];
        final applyUs = <int>[];
        final cancelUs = <int>[];

        const warmup = 5;
        const samples = 50;
        final sw = Stopwatch();

        for (var i = 0; i < warmup + samples; i++) {
          final gain = -((i % 10) + 1).toDouble();
          sw..reset()..start();
          s.setClipGain('bench-c-0', gain);
          sw.stop();
          if (i >= warmup) editUs.add(sw.elapsedMicroseconds);

          sw..reset()..start();
          s.undo();
          sw.stop();
          if (i >= warmup) undoUs.add(sw.elapsedMicroseconds);

          sw..reset()..start();
          s.redo();
          sw.stop();
          if (i >= warmup) redoUs.add(sw.elapsedMicroseconds);
        }

        // 50-step panel Apply & Cancel
        for (var i = 0; i < warmup + samples; i++) {
          s.beginPanelSession(label: 'bench-apply');
          for (var step = 0; step < 50; step++) {
            s.setClipGain('bench-c-0', -((step % 10) + 1).toDouble());
          }
          sw..reset()..start();
          s.applyPanelSession();
          sw.stop();
          if (i >= warmup) applyUs.add(sw.elapsedMicroseconds);
          s.undo();

          s.beginPanelSession(label: 'bench-cancel');
          for (var step = 0; step < 50; step++) {
            s.setClipGain('bench-c-0', -((step % 10) + 1).toDouble());
          }
          sw..reset()..start();
          s.cancelPanelSession();
          sw.stop();
          if (i >= warmup) cancelUs.add(sw.elapsedMicroseconds);
        }

        final editS = _statsMs(editUs);
        final undoS = _statsMs(undoUs);
        final redoS = _statsMs(redoUs);
        final applyS = _statsMs(applyUs);
        final cancelS = _statsMs(cancelUs);
        final rssMb = ProcessInfo.currentRss / (1024 * 1024);

        // ignore: avoid_print
        print(
          'T8 [$clipCount clips, 500 kf, LUT=${lutText.length}B, rss=${rssMb.toStringAsFixed(1)}MiB] '
          'edit p50/p95/max=${editS.p50.toStringAsFixed(2)}/${editS.p95.toStringAsFixed(2)}/${editS.max.toStringAsFixed(2)}ms | '
          'undo=${undoS.p50.toStringAsFixed(2)}/${undoS.p95.toStringAsFixed(2)}/${undoS.max.toStringAsFixed(2)}ms | '
          'redo=${redoS.p50.toStringAsFixed(2)}/${redoS.p95.toStringAsFixed(2)}/${redoS.max.toStringAsFixed(2)}ms | '
          'apply50=${applyS.p50.toStringAsFixed(2)}/${applyS.p95.toStringAsFixed(2)}/${applyS.max.toStringAsFixed(2)}ms | '
          'cancel50=${cancelS.p50.toStringAsFixed(2)}/${cancelS.p95.toStringAsFixed(2)}/${cancelS.max.toStringAsFixed(2)}ms',
        );

        expect(undoS.p95, lessThanOrEqualTo(50.0));
        expect(redoS.p95, lessThanOrEqualTo(50.0));
        expect(applyS.p95, lessThanOrEqualTo(80.0));
        expect(cancelS.p95, lessThanOrEqualTo(10.0));
      });
    }
  });
}
