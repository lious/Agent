import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/pro_timeline_editor.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/professional_workbench_controller.dart';
import 'package:studio_editor_ui/professional_workbench_panels.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_interchange/studio_interchange.dart' as exchange;
import 'package:studio_media_cache/studio_media_cache.dart';

Map<String, dynamic> _trackInDoc(doc.ProjectDocument document, String trackId) {
  final raw = document.toJson();
  final seq = (raw['sequences'] as List).firstWhere(
    (s) => (s as Map)['id'] == raw['rootSequenceId'],
  ) as Map;
  return (seq['tracks'] as List)
      .cast<Map<String, dynamic>>()
      .firstWhere((t) => t['id'] == trackId);
}

String _canon(DesktopWorkbenchSession s) {
  final stored = s.professional.data['nleDocument'];
  if (stored is Map) return jsonEncode(stored);
  return s.professional.nleDocument.canonicalJson;
}

void main() {
  test('T1 default syncLock=true, toggle roundtrip, no-op & TRACK_NOT_FOUND', () {
    final session = DesktopWorkbenchSession();
    addTearDown(session.dispose);
    final c = session.professional;

    expect(session.tracks, isNotEmpty);
    for (final t in session.tracks) {
      expect(t.syncLock, isTrue, reason: 'default syncLock for ${t.id}');
      expect(_trackInDoc(c.nleDocument, t.id)['syncLock'], isTrue);
    }

    final depth0 = session.undoDepth;
    c.setTrackSyncLock('A1', syncLock: false);
    expect(session.trackById('A1').syncLock, isFalse);
    expect(_trackInDoc(c.nleDocument, 'A1')['syncLock'], isFalse);
    expect(session.trackById('V1').syncLock, isTrue);
    expect(_trackInDoc(c.nleDocument, 'V1')['syncLock'], isTrue);
    expect(session.undoDepth, depth0 + 1);

    // Setting same value is a no-op and does not push undo.
    final depth1 = session.undoDepth;
    c.setTrackSyncLock('A1', syncLock: false);
    expect(session.undoDepth, depth1);

    // Invalid trackId reports TRACK_NOT_FOUND without mutating project.
    final beforeInvalid = _canon(session);
    c.setTrackSyncLock('NO_SUCH_TRACK', syncLock: false);
    expect(session.editMessage, 'TRACK_NOT_FOUND');
    expect(session.undoDepth, depth1);
    expect(_canon(session), beforeInvalid);
  });

  testWidgets('T2 locked track still toggles syncLock while M/S report FIELD_LOCKED', (
    tester,
  ) async {
    final session = DesktopWorkbenchSession();
    addTearDown(session.dispose);
    session.setTrack('A1', locked: true);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 1200,
            height: 360,
            child: ListenableBuilder(
              listenable: session,
              builder: (context, _) => ProTimelineEditor(session: session),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final slFinder = find.byKey(const Key('workbench-track-synclock-A1'));
    expect(slFinder, findsOneWidget);
    await tester.ensureVisible(slFinder);
    await tester.pumpAndSettle();
    await tester.tap(slFinder);
    await tester.pumpAndSettle();

    expect(session.trackById('A1').syncLock, isFalse);
    expect(session.editMessage, isNot('FIELD_LOCKED'));

    await tester.tap(slFinder);
    await tester.pumpAndSettle();
    expect(session.trackById('A1').syncLock, isTrue);
    expect(session.editMessage, isNot('FIELD_LOCKED'));

    final muteFinder = find.byKey(const Key('workbench-track-mute-A1'));
    final headerScroll = find.ancestor(
      of: slFinder,
      matching: find.byType(Scrollable),
    ).first;
    await tester.scrollUntilVisible(muteFinder, -80, scrollable: headerScroll);
    await tester.pumpAndSettle();
    await tester.tap(muteFinder);
    await tester.pumpAndSettle();
    expect(session.editMessage, 'FIELD_LOCKED');

    final soloFinder = find.byKey(const Key('workbench-track-solo-A1'));
    await tester.ensureVisible(soloFinder);
    await tester.pumpAndSettle();
    await tester.tap(soloFinder);
    await tester.pumpAndSettle();
    expect(session.editMessage, 'FIELD_LOCKED');
  });

  test('T3 undo/redo and toProjectJson/restoreProjectJson roundtrip & legacy fallback', () {
    final session = DesktopWorkbenchSession();
    addTearDown(session.dispose);
    final c = session.professional;

    expect(session.trackById('A1').syncLock, isTrue);
    c.setTrackSyncLock('A1', syncLock: false);
    expect(session.trackById('A1').syncLock, isFalse);
    expect(_trackInDoc(c.nleDocument, 'A1')['syncLock'], isFalse);

    session.undo();
    expect(session.trackById('A1').syncLock, isTrue);
    expect(_trackInDoc(c.nleDocument, 'A1')['syncLock'], isTrue);

    session.redo();
    expect(session.trackById('A1').syncLock, isFalse);
    expect(_trackInDoc(c.nleDocument, 'A1')['syncLock'], isFalse);

    final exported = session.toProjectJson();
    final exportedTracks = (exported['tracks'] as List).cast<Map<String, dynamic>>();
    final exportedA1 = exportedTracks.firstWhere((t) => t['id'] == 'A1');
    final exportedV1 = exportedTracks.firstWhere((t) => t['id'] == 'V1');
    expect(exportedA1['syncLock'], isFalse);
    expect(exportedV1['syncLock'], isTrue);

    final restored = DesktopWorkbenchSession();
    addTearDown(restored.dispose);
    expect(restored.restoreProjectJson(exported), isTrue);
    expect(restored.trackById('A1').syncLock, isFalse);
    expect(restored.trackById('V1').syncLock, isTrue);
    expect(_trackInDoc(restored.professional.nleDocument, 'A1')['syncLock'], isFalse);

    // Legacy JSON without syncLock field falls back to true.
    final legacy = jsonDecode(jsonEncode(exported)) as Map<String, dynamic>;
    for (final t in (legacy['tracks'] as List).cast<Map<String, dynamic>>()) {
      t.remove('syncLock');
    }
    final legacySession = DesktopWorkbenchSession();
    addTearDown(legacySession.dispose);
    expect(legacySession.restoreProjectJson(legacy), isTrue);
    for (final t in legacySession.tracks) {
      expect(t.syncLock, isTrue, reason: 'legacy fallback for ${t.id}');
    }
  });

  test('T4 matrix M3/M4 ripple trim refused on locked syncLock track, succeeds after turning off syncLock', () {
    final session = DesktopWorkbenchSession();
    addTearDown(session.dispose);
    final c = session.professional;

    // Append non-overlapping trailing clips on V1 and A1 after all existing clips.
    final maxEndUs = session.clips.fold<int>(
      0,
      (acc, e) => e.endUs > acc ? e.endUs : acc,
    );
    session.commitProfessional(
      session.professionalData,
      clips: [
        ...session.clips,
        WorkbenchClip(
          id: 'clip-v1-tail',
          trackId: 'V1',
          label: 'V1 Tail',
          startUs: maxEndUs,
          durationUs: 1000000,
        ),
        WorkbenchClip(
          id: 'clip-a1-tail',
          trackId: 'A1',
          label: 'A1 Tail',
          startUs: maxEndUs,
          durationUs: 1000000,
        ),
      ],
    );

    // M3: lock A1 while keeping syncLock == true.
    session.setTrack('A1', locked: true);
    expect(session.trackById('A1').locked, isTrue);
    expect(session.trackById('A1').syncLock, isTrue);

    session.selectClip('clip-v1');
    c.setMode(ProfessionalEditMode.ripple);
    final beforeM3 = _canon(session);
    final depthBeforeM3 = session.undoDepth;
    final a1TailStartBefore =
        session.clips.firstWhere((e) => e.id == 'clip-a1-tail').startUs;

    c.commitProfessionalEdgeDrag(clipId: 'clip-v1', side: 'right', deltaUs: -200000);
    expect(_canon(session), beforeM3);
    expect(session.undoDepth, depthBeforeM3);
    expect(session.editMessage ?? '', contains('同步锁冲突'));
    expect(session.editMessage ?? '', contains('SYNC_LOCK_VIOLATION'));

    // M4: do NOT unlock A1; only turn off A1 syncLock.
    c.setTrackSyncLock('A1', syncLock: false);
    expect(session.trackById('A1').locked, isTrue);
    expect(session.trackById('A1').syncLock, isFalse);

    final v1TailStartBefore =
        session.clips.firstWhere((e) => e.id == 'clip-v1-tail').startUs;
    c.commitProfessionalEdgeDrag(clipId: 'clip-v1', side: 'right', deltaUs: -200000);

    final v1TailStartAfter =
        session.clips.firstWhere((e) => e.id == 'clip-v1-tail').startUs;
    final a1TailStartAfter =
        session.clips.firstWhere((e) => e.id == 'clip-a1-tail').startUs;
    expect(v1TailStartAfter, lessThan(v1TailStartBefore));
    expect(a1TailStartAfter, a1TailStartBefore);
  });

  test('T5 matrix M5/M6 allowDesyncForTrim ignores linkGroupId but still enforces locked syncLock', () {
    final session = DesktopWorkbenchSession();
    addTearDown(session.dispose);
    final c = session.professional;

    // Link clip-v1 and clip-a1.
    session.selectClip('clip-v1');
    session.selectClip('clip-a1', additive: true);
    c.linkOrCut();

    final a1DurLinked = session.clips.firstWhere((e) => e.id == 'clip-a1').durationUs;
    final v1DurLinked = session.clips.firstWhere((e) => e.id == 'clip-v1').durationUs;

    // Default: allowDesyncForTrim == false -> ripple trim on V1 trims linked A1 too.
    expect(c.allowDesyncForTrim, isFalse);
    session.selectClip('clip-v1');
    c.setMode(ProfessionalEditMode.ripple);
    c.commitProfessionalEdgeDrag(clipId: 'clip-v1', side: 'right', deltaUs: -200000);
    expect(
      session.clips.firstWhere((e) => e.id == 'clip-v1').durationUs,
      lessThan(v1DurLinked),
    );
    expect(
      session.clips.firstWhere((e) => e.id == 'clip-a1').durationUs,
      lessThan(a1DurLinked),
    );

    // Undo back to linked state.
    session.undo();
    expect(session.clips.firstWhere((e) => e.id == 'clip-v1').durationUs, v1DurLinked);
    expect(session.clips.firstWhere((e) => e.id == 'clip-a1').durationUs, a1DurLinked);

    // M5: turn off A1 syncLock, enable allowDesyncForTrim -> only V1 trims, A1 untouched.
    c.setTrackSyncLock('A1', syncLock: false);
    c.setAllowDesyncForTrim(true);
    expect(c.allowDesyncForTrim, isTrue);

    c.commitProfessionalEdgeDrag(clipId: 'clip-v1', side: 'right', deltaUs: -200000);
    final v1AfterDrag =
        session.clips.firstWhere((e) => e.id == 'clip-v1').durationUs;
    expect(v1AfterDrag, lessThan(v1DurLinked));
    expect(
      session.clips.firstWhere((e) => e.id == 'clip-a1').durationUs,
      a1DurLinked,
    );

    // Also verify stepProfessional path respects allowDesyncForTrim.
    c.selectedTrimEdge = 'out';
    c.stepProfessional(-1);
    expect(
      session.clips.firstWhere((e) => e.id == 'clip-v1').durationUs,
      lessThan(v1AfterDrag),
    );
    expect(
      session.clips.firstWhere((e) => e.id == 'clip-a1').durationUs,
      a1DurLinked,
    );

    // M6: with allowDesyncForTrim == true, another locked+syncLock track with a moving clip
    // still refuses with SYNC_LOCK_VIOLATION and zero partial write.
    session.addTrack('A'); // adds A2 with default syncLock == true
    final maxEndUs = session.clips.fold<int>(
      0,
      (acc, e) => e.endUs > acc ? e.endUs : acc,
    );
    final alignedStartUs = ((maxEndUs + 999999) ~/ 1000000) * 1000000;
    session.commitProfessional(
      session.professionalData,
      clips: [
        ...session.clips,
        WorkbenchClip(
          id: 'clip-a2-tail',
          trackId: 'A2',
          label: 'A2 Tail',
          startUs: alignedStartUs,
          durationUs: 1000000,
        ),
      ],
    );
    session.setTrack('A2', locked: true);
    expect(session.trackById('A2').locked, isTrue);
    expect(session.trackById('A2').syncLock, isTrue);

    final beforeM6 = _canon(session);
    final depthBeforeM6 = session.undoDepth;
    c.commitProfessionalEdgeDrag(clipId: 'clip-v1', side: 'right', deltaUs: -100000);
    expect(_canon(session), beforeM6);
    expect(session.undoDepth, depthBeforeM6);
    expect(session.editMessage ?? '', contains('SYNC_LOCK_VIOLATION'));
  });

  test('T6 bindDraft resets allowDesyncForTrim to false across project switch', () {
    final session = DesktopWorkbenchSession();
    addTearDown(session.dispose);
    final c = session.professional;

    c.setAllowDesyncForTrim(true);
    expect(c.allowDesyncForTrim, isTrue);

    session.bindDraft(draftId: 'draft-other-project');
    expect(session.professional.allowDesyncForTrim, isFalse);
  });

  test('T7 structured SetTrackState persists syncLock and is not overwritten by nleDocument getter', () {
    final session = DesktopWorkbenchSession();
    addTearDown(session.dispose);
    final c = session.professional;

    final outcome = c.applyDocumentEditOperation(
      doc.SetTrackState('A1', syncLock: false),
      okMessage: '设置轨道同步锁',
    );
    expect(outcome.ok, isTrue);
    expect(session.trackById('A1').syncLock, isFalse);
    // Re-reading nleDocument must keep A1.syncLock == false.
    expect(_trackInDoc(c.nleDocument, 'A1')['syncLock'], isFalse);
  });

  test('T8 pure syncLock toggle does not emit ChangeDomain.videoEffect across all starting states', () {
    // 1. Fresh empty _professional (no nleDocument yet)
    final s1 = DesktopWorkbenchSession();
    addTearDown(s1.dispose);
    expect(s1.professionalData.containsKey('nleDocument'), isFalse);
    final events1 = <ChangeDomain>[];
    s1.addProjectChangeListener((e) => events1.add(e.domain));

    s1.professional.setTrackSyncLock('A1', syncLock: false);
    expect(events1, isNot(contains(ChangeDomain.videoEffect)));

    // 2. Subsequent toggle when nleDocument is already stored
    events1.clear();
    expect(s1.professionalData.containsKey('nleDocument'), isTrue);
    s1.professional.setTrackSyncLock('A1', syncLock: true);
    expect(events1, isNot(contains(ChangeDomain.videoEffect)));

    // Structured SetTrackState when nleDocument is already stored
    events1.clear();
    s1.professional.applyDocumentEditOperation(
      doc.SetTrackState('A1', syncLock: false),
    );
    expect(events1, isNot(contains(ChangeDomain.videoEffect)));

    // Structured SetTrackState when nleDocument is NOT yet stored
    final s1b = DesktopWorkbenchSession();
    addTearDown(s1b.dispose);
    expect(s1b.professionalData.containsKey('nleDocument'), isFalse);
    final events1b = <ChangeDomain>[];
    s1b.addProjectChangeListener((e) => events1b.add(e.domain));
    final capRes = s1b.professional.applyDocumentEditOperation(
      doc.SetTrackState('A1', syncLock: false),
    );
    expect(capRes.ok, isTrue);
    expect(events1b, isNot(contains(ChangeDomain.videoEffect)));

    // 3. _professional has NO nleDocument, but already has clips and other visual keys
    final s2 = DesktopWorkbenchSession();
    addTearDown(s2.dispose);
    s2.professional.set('exposure', 0.25);
    s2.commitProfessional({
      ...s2.professionalData,
      'clips': {
        'clip-v1': {'exposure': 0.25},
      },
      'colorWheels': {'lift': 0.1},
    });
    expect(s2.professionalData.containsKey('nleDocument'), isFalse);
    final events2 = <ChangeDomain>[];
    s2.addProjectChangeListener((e) => events2.add(e.domain));

    s2.professional.setTrackSyncLock('A1', syncLock: false);
    expect(events2, isNot(contains(ChangeDomain.videoEffect)));
    expect(s2.professionalData['colorWheels'], {'lift': 0.1});
    expect(
      (s2.professionalData['clips'] as Map)['clip-v1'],
      {'exposure': 0.25},
    );

    // 4. importTimeline deletes nleDocument, leaves stale trackKinds + caption track C1
    final s3 = DesktopWorkbenchSession();
    addTearDown(s3.dispose);
    s3.addTrack('C'); // adds C1
    // Seed professional with trackKinds including C1: caption and a stale track id.
    s3.commitProfessional({
      ...s3.professionalData,
      'trackKinds': {
        'V1': 'video',
        'A1': 'audio',
        'C1': 'caption',
        'STALE_TRACK': 'video',
      },
      'motion': {'scale': 1.1},
    });
    final otio = s3.professional.exportProject('OTIO').document;
    final parsed = s3.professional.importPreview('OTIO', otio).timeline!;
    // Ensure imported timeline contains V1, A1, C1
    final timelineWithCaption = exchange.InterchangeTimeline(
      id: parsed.id,
      name: parsed.name,
      frameRate: parsed.frameRate,
      tracks: [
        ...parsed.tracks,
        if (!parsed.tracks.any((t) => t.id == 'C1'))
          exchange.InterchangeTrack(
            id: 'C1',
            name: 'C1',
            kind: parsed.tracks.first.kind,
          ),
      ],
    );
    s3.professional.importTimeline(timelineWithCaption);
    expect(s3.professionalData.containsKey('nleDocument'), isFalse);
    expect((s3.professionalData['trackKinds'] as Map)['C1'], 'caption');
    expect((s3.professionalData['trackKinds'] as Map)['STALE_TRACK'], 'video');

    final events3 = <ChangeDomain>[];
    s3.addProjectChangeListener((e) => events3.add(e.domain));

    s3.professional.setTrackSyncLock('A1', syncLock: false);
    expect(events3, isNot(contains(ChangeDomain.videoEffect)));
    // C1 must remain caption in both nleDocument and trackKinds.
    expect(_trackInDoc(s3.professional.nleDocument, 'C1')['kind'], 'caption');
    expect((s3.professionalData['trackKinds'] as Map)['C1'], 'caption');
    expect(s3.professionalData['motion'], {'scale': 1.1});

    // 5. Control: real visual change (inspector & NLE publish) still emits ChangeDomain.videoEffect.
    events3.clear();
    s3.professional.set('exposure', 0.6);
    expect(events3, contains(ChangeDomain.videoEffect));

    final eventsRipple = <ChangeDomain>[];
    s1.addProjectChangeListener((e) => eventsRipple.add(e.domain));
    s1.selectClip('clip-v1');
    s1.professional.setMode(ProfessionalEditMode.ripple);
    s1.professional.commitProfessionalEdgeDrag(
      clipId: 'clip-v1',
      side: 'right',
      deltaUs: -100000,
    );
    expect(eventsRipple, contains(ChangeDomain.videoEffect));
  });

  testWidgets('T9 track header SL & toolbar allow-desync widgets exist, >=48px, and toggle cleanly', (
    tester,
  ) async {
    final session = DesktopWorkbenchSession();
    addTearDown(session.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 1280,
            height: 600,
            child: ListenableBuilder(
              listenable: session,
              builder: (context, _) => Column(
                children: [
                  ProfessionalEditingToolbar(controller: session.professional),
                  Expanded(child: ProTimelineEditor(session: session)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final slV1 = find.byKey(const Key('workbench-track-synclock-V1'));
    final slA1 = find.byKey(const Key('workbench-track-synclock-A1'));
    final desyncToggle = find.byKey(const Key('pro-allow-desync-toggle'));

    expect(slV1, findsOneWidget);
    expect(slA1, findsOneWidget);
    expect(desyncToggle, findsOneWidget);

    for (final finder in [slV1, slA1, desyncToggle]) {
      final size = tester.getSize(finder);
      expect(size.width, greaterThanOrEqualTo(48));
      expect(size.height, greaterThanOrEqualTo(48));
    }

    // Tooltip on SL button
    expect(
      find.ancestor(of: slA1, matching: find.byWidgetPredicate((w) => w is Tooltip && w.message == '同步锁')),
      findsOneWidget,
    );

    // Initial SL text is bold (syncLock == true)
    Text slA1Text() => tester.widget<Text>(find.descendant(of: slA1, matching: find.text('SL')));
    expect(slA1Text().style?.fontWeight, FontWeight.bold);

    await tester.ensureVisible(slA1);
    await tester.pumpAndSettle();
    await tester.tap(slA1);
    await tester.pumpAndSettle();

    expect(session.trackById('A1').syncLock, isFalse);
    expect(slA1Text().style?.fontWeight, FontWeight.normal);

    // Toggle allowDesyncForTrim via toolbar FilterChip
    FilterChip chip() => tester.widget<FilterChip>(desyncToggle);
    expect(chip().selected, isFalse);

    await tester.ensureVisible(desyncToggle);
    await tester.pumpAndSettle();
    await tester.tap(desyncToggle);
    await tester.pumpAndSettle();

    expect(session.professional.allowDesyncForTrim, isTrue);
    expect(chip().selected, isTrue);
    expect(session.editMessage, '允许不同步（波纹修剪忽略音画链接）');

    await tester.tap(desyncToggle);
    await tester.pumpAndSettle();

    expect(session.professional.allowDesyncForTrim, isFalse);
    expect(chip().selected, isFalse);
    expect(session.editMessage, '已恢复同步链接（默认）');
  });
}
