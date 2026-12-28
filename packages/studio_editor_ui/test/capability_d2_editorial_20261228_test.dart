import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/phase6_workbench_panels.dart';
import 'package:studio_editor_ui/pro_timeline_editor.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/professional_workbench_controller.dart';
import 'package:studio_editor_ui/professional_workbench_panels.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_interchange/studio_interchange.dart' as exchange;

String canon(DesktopWorkbenchSession s) {
  final stored = s.professional.data['nleDocument'];
  if (stored is Map) return jsonEncode(stored);
  return s.professional.nleDocument.canonicalJson;
}

void main() {
  test('T1 ripple edge drag uses dragged edge and toolbar edge selection', () {
    final session = DesktopWorkbenchSession();
    addTearDown(session.dispose);
    final c = session.professional;
    session.selectClip('clip-v1');
    c.setMode(ProfessionalEditMode.ripple);
    final before = canon(session);
    final depth = session.undoDepth;
    expect(
      c.commitProfessionalEdgeDrag(clipId: 'clip-v1', side: 'right', deltaUs: -200000),
      isTrue,
    );
    expect(session.editMessage ?? '', isNot(contains('工程未改动')));
    final afterOut = canon(session);
    expect(afterOut, isNot(before));
    expect(session.undoDepth, depth + 1);
    session.undo();
    expect(canon(session), before);
    c.setMode(ProfessionalEditMode.ripple);
    final beforeIn = canon(session);

    c.commitProfessionalEdgeDrag(clipId: 'clip-v1', side: 'left', deltaUs: 100000);
    final afterIn = canon(session);
    expect(afterIn, isNot(beforeIn));
    expect(afterIn, isNot(afterOut));
    session.undo();
    c.setMode(ProfessionalEditMode.ripple);

    c.selectedTrimEdge = null;
    expect(c.toolbarTrimEdge, 'out');
    c.stepProfessional(1);
    final steppedOut = canon(session);
    session.undo();
    c.selectedTrimEdge = 'in';
    c.stepProfessional(1);
    expect(canon(session), isNot(steppedOut));
    session.undo();
    expect(canon(session), before);
  });

  test('T2 roll slip slide edge drags and select mode stays editClip', () {
    final session = DesktopWorkbenchSession();
    addTearDown(session.dispose);
    final c = session.professional;
    session.selectClip('clip-v1');
    final before = canon(session);
    c.setMode(ProfessionalEditMode.select);
    expect(
      c.commitProfessionalEdgeDrag(clipId: 'clip-v1', side: 'right', deltaUs: 100000),
      isFalse,
    );
    expect(canon(session), before);

    for (final mode in [
      ProfessionalEditMode.roll,
      ProfessionalEditMode.slip,
      ProfessionalEditMode.slide,
    ]) {
      c.setMode(mode);
      final start = canon(session);
      final handled = c.commitProfessionalEdgeDrag(
        clipId: 'clip-v1',
        side: 'right',
        deltaUs: 80000,
      );
      expect(handled, isTrue, reason: mode.name);
      if (canon(session) != start) {
        session.undo();
        expect(canon(session), start);
      }
    }
  });

  test('T3 25fps sequence step is 1/25 second', () {
    final session = DesktopWorkbenchSession();
    addTearDown(session.dispose);
    final c = session.professional;
    c.sequenceFrameRate = exchange.FrameRate(numerator: 25, denominator: 1);
    final delta = c.sequenceFrameDelta(1);
    expect(delta.toString(), contains('1'));
    expect((delta.n.toDouble() / delta.d.toDouble()), closeTo(1 / 25, 1e-9));
  });

  test('T4 J/L cut accepts frame count and refuses locked tracks without partial write', () {
    final session = DesktopWorkbenchSession();
    addTearDown(session.dispose);
    final c = session.professional;
    session.selectClip('clip-v1');
    session.selectClip('clip-a1', additive: true);
    c.linkOrCut();
    final linked = canon(session);
    c.jlCutFrames = -5;
    c.linkOrCut(cut: true, out: true);
    final cut = canon(session);
    expect(cut, isNot(linked));
    session.undo();
    expect(canon(session), linked);

    session.setTrack('A1', locked: true);
    final lockedBefore = canon(session);
    final depth = session.undoDepth;
    c.linkOrCut(cut: true, out: true);
    expect(canon(session), lockedBefore);
    expect(session.undoDepth, depth);
  });

  test('T5 nested entry stack writeback, cycle, and stale pin', () {
    final session = DesktopWorkbenchSession();
    addTearDown(session.dispose);
    final c = session.professional;
    session.selectClip('clip-v1');
    c.compound();
    expect(c.nestedEntryStack, isEmpty);
    c.enterNestedEditable();
    expect(c.nestedEntryStack, isNotEmpty);
    final before = canon(session);
    final depth = session.undoDepth;
    expect(canon(session), before);
    c.commitNestedExit();
    expect(c.nestedEntryStack, isEmpty);
    expect(session.undoDepth, depth + 1);
    session.undo();
    expect(canon(session), before);

    c.enterNestedEditable();
    c.discardNestedExit();

    c.enterNestedEditable();
    expect(c.nestedEntryStack, isNotEmpty);
    c.nestedEntryStack.last.pinnedVersion = '999999';
    final staleBefore = canon(session);
    final staleDepth = session.undoDepth;
    c.commitNestedExit();
    expect(session.editMessage, contains('pinnedVersion'));
    expect(canon(session), staleBefore);
    expect(session.undoDepth, staleDepth);
    expect(c.nestedEntryStack, isNotEmpty);
    c.discardNestedExit();

    c.enterNestedEditable();
    c.enterNestedEditable(nestClipId: c.nestedEntryStack.last.nestClipId);
    expect(session.editMessage, contains('NEST_CYCLE_DETECTED'));
    expect(c.nestedEntryStack.length, 1);
    c.discardNestedExit();
  });

  test('T6 multicam panel uses project clips and preview does not add undo', () {
    final session = DesktopWorkbenchSession();
    addTearDown(session.dispose);
    final c = session.professional;
    final depth = session.undoDepth;
    c.runMulticamSync();
    c.flattenMulticamToTimeline();
    c.packCompoundClipPreview();
    c.stepInCompoundClipPreview();
    expect(session.undoDepth, depth);
    expect(c.projectMulticamAngles().any((a) => a.mediaRef.startsWith('cam-')), isFalse);
    expect(c.multicamSyncPlan, isNull);
    expect(c.multicamNote, contains('真实 PCM'));
    final clipsBefore = session.clips.map((e) => e.id).join(',');
    c.confirmMulticamFlatten();
    expect(session.clips.map((e) => e.id).join(','), clipsBefore);
    expect(session.undoDepth, depth);
  });

  testWidgets('T6 panel does not show demo cam-a', (tester) async {
    final session = DesktopWorkbenchSession();
    addTearDown(session.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView(children: phase12MulticamWidgets(session.professional)),
        ),
      ),
    );
    expect(find.textContaining('cam-a'), findsNothing);
    session.selectClip('clip-v1');
    expect(find.textContaining('cam-a'), findsNothing);
  });

  testWidgets('T7 second pointer cancels edge drag with zero commit', (tester) async {
    final session = DesktopWorkbenchSession();
    addTearDown(session.dispose);
    final before = canon(session);
    final depth = session.undoDepth;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(height: 280, child: ProTimelineEditor(session: session)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final handle = find.byKey(const Key('trim-right-clip-v1'));
    expect(handle, findsOneWidget);
    final gesture = await tester.startGesture(tester.getCenter(handle));
    await gesture.moveBy(const Offset(30, 0));
    await tester.pump();
    final second = await tester.startGesture(tester.getCenter(handle) + const Offset(0, 8), pointer: 2);
    await tester.pump();
    await gesture.up();
    await second.up();
    await tester.pumpAndSettle();
    expect(canon(session), before);
    expect(session.undoDepth, depth);
  });

  testWidgets('toolbar shows active edge', (tester) async {
    final session = DesktopWorkbenchSession();
    addTearDown(session.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: ProfessionalEditingToolbar(controller: session.professional)),
      ),
    );
    expect(find.byKey(const Key('pro-step-edge')), findsOneWidget);
    expect(find.text('作用边缘：出点'), findsOneWidget);
  });
  test('child timeline edits stay on the working copy until writeback', () {
    final session = DesktopWorkbenchSession();
    addTearDown(session.dispose);
    final c = session.professional;
    session.selectClip('clip-v1');
    c.compound();
    c.enterNestedEditable();
    final parentBefore = canon(session);
    final rows = c.nestedChildClipRows();
    expect(rows, isNotEmpty);
    final beforeDur = rows.first['durationUs'];
    c.trimNestedChildClip(rows.first['id']!, -1);
    expect(canon(session), parentBefore);
    expect(c.nestedChildClipRows().first['durationUs'], isNot(beforeDur));
    c.setNestedLengthPolicy('clamp');
    c.commitNestedExit();
    expect(c.nestedEntryStack, isEmpty);
    expect(canon(session), isNot(parentBefore));
    session.undo();
    expect(canon(session), parentBefore);
  });

  test('frame-step edit keeps rebuilt NLE document on the frame grid', () {
    final session = DesktopWorkbenchSession();
    addTearDown(session.dispose);
    final c = session.professional;
    session.selectClip('clip-v1');
    c.setMode(ProfessionalEditMode.ripple);
    c.selectedTrimEdge = 'in';
    c.stepProfessional(1);
    expect(() => c.nleDocument.canonicalJson, returnsNormally);
  });

  testWidgets('long press cancels edge drag with zero commit', (tester) async {
    final session = DesktopWorkbenchSession();
    addTearDown(session.dispose);
    session.professional.setMode(ProfessionalEditMode.ripple);
    final before = canon(session);
    final depth = session.undoDepth;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(height: 280, child: ProTimelineEditor(session: session)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final handle = find.byKey(const Key('trim-right-clip-v1'));
    final gesture = await tester.startGesture(tester.getCenter(handle));
    await gesture.moveBy(const Offset(-24, 0));
    await tester.pump(const Duration(milliseconds: 600));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(canon(session), before);
    expect(session.undoDepth, depth);
  });

  test('extend writeback sets nest duration to child duration at rate 1 without shifting later clips', () {
    final session = DesktopWorkbenchSession();
    addTearDown(session.dispose);
    final c = session.professional;
    session.selectClip('clip-v1');
    c.compound();
    final beforeDoc = Map<String, dynamic>.from(
      (c.data['nleDocument'] as Map?) ?? c.nleDocument.toJson(),
    );
    String? laterStart(Map doc) {
      for (final seq in doc['sequences'] as List) {
        if (seq['id'] != doc['rootSequenceId']) continue;
        for (final track in seq['tracks'] as List) {
          for (final item in track['items'] as List) {
            if (item['id'] == 'clip-v2') return '${item['timelineRange']['start']}';
          }
        }
      }
      return null;
    }
    String? nestDuration(Map doc) {
      for (final seq in doc['sequences'] as List) {
        if (seq['id'] != doc['rootSequenceId']) continue;
        for (final track in seq['tracks'] as List) {
          for (final item in track['items'] as List) {
            final source = item['source'];
            if (source is Map && source['kind'] == 'sequence') {
              return '${item['timelineRange']['duration']}|${item['timeMap']['rate']}';
            }
          }
        }
      }
      return null;
    }
    final laterBefore = laterStart(beforeDoc);
    c.enterNestedEditable();
    final rows = c.nestedChildClipRows();
    c.trimNestedChildClip(rows.first['id']!, -3);
    c.setNestedLengthPolicy('extend');
    final parentBefore = canon(session);
    final depth = session.undoDepth;
    c.commitNestedExit();
    expect(session.editMessage, contains('写回'));
    expect(session.undoDepth, depth + 1);
    final afterDoc = Map<String, dynamic>.from(c.data['nleDocument'] as Map);
    expect(laterStart(afterDoc), laterBefore);
    expect(laterBefore, '{d: 1, n: 5}');
    expect(nestDuration(afterDoc), '{d: 10, n: 39}|{d: 1, n: 1}');
    expect('${c.nestedChildWorkingCopy}', 'null');
    expect(canon(session), isNot(parentBefore));
    session.undo();
    expect(canon(session), parentBefore);
  });

  test('extend can lengthen the nest to the child duration without shifting later clips', () {
    final session = DesktopWorkbenchSession();
    addTearDown(session.dispose);
    final c = session.professional;
    session.selectClip('clip-v1');
    c.compound();
    c.enterNestedEditable();
    c.editNestedChildDurationUs(4500000);
    c.setNestedLengthPolicy('extend');
    final parentBefore = canon(session);
    final depth = session.undoDepth;
    c.commitNestedExit();
    expect(session.editMessage, contains('extend'));
    expect(session.undoDepth, depth + 1);
    final afterDoc = Map<String, dynamic>.from(c.data['nleDocument'] as Map);
    String? nest;
    String? later;
    for (final seq in afterDoc['sequences'] as List) {
      if (seq['id'] != afterDoc['rootSequenceId']) continue;
      for (final track in seq['tracks'] as List) {
        for (final item in track['items'] as List) {
          final source = item['source'];
          if (source is Map && source['kind'] == 'sequence') {
            nest = '${item['timelineRange']['duration']}|${item['timeMap']['rate']}';
          }
          if (item['id'] == 'clip-v2') later = '${item['timelineRange']['start']}';
        }
      }
    }
    expect(nest, '{d: 2, n: 9}|{d: 1, n: 1}');
    expect(later, '{d: 1, n: 5}');
    expect(c.nleDocument.canonicalJson, isNotEmpty);
    session.undo();
    expect(canon(session), parentBefore);
  });

  test('extend refuses when the lengthened nest would overlap a later clip', () {
    final session = DesktopWorkbenchSession();
    addTearDown(session.dispose);
    final c = session.professional;
    session.selectClip('clip-v1');
    c.compound();
    c.enterNestedEditable();
    c.editNestedChildDurationUs(7000000);
    c.setNestedLengthPolicy('extend');
    final parentBefore = canon(session);
    final depth = session.undoDepth;
    c.commitNestedExit();
    expect(session.editMessage, contains('extend 无法应用'));
    expect(session.editMessage, contains('工程未改动'));
    expect(canon(session), parentBefore);
    expect(session.undoDepth, depth);
    expect(c.nestedEntryStack, isNotEmpty);
  });

  test('extend writeback keeps a moved child-sequence clip start', () {
    final session = DesktopWorkbenchSession();
    addTearDown(session.dispose);
    final c = session.professional;
    session.selectClip('clip-v1');
    c.compound();
    c.enterNestedEditable();
    final copy = c.nestedChildWorkingCopy!;
    for (final track in copy['tracks'] as List) {
      final items = track['items'] as List;
      for (final item in items) {
        if (item is Map && item['id'] == 'clip-v1') {
          item['timelineRange']['start'] = {'n': '1', 'd': 2};
          item['timelineRange']['duration'] = {'n': '3', 'd': 1};
          item['sourceRange']['duration'] = {'n': '3', 'd': 1};
        }
      }
      items.insert(0, {
        'id': 'child-lead-gap',
        'trackId': track['id'],
        'timelineRange': {
          'start': {'n': '0', 'd': 1},
          'duration': {'n': '1', 'd': 2},
        },
      });
    }
    copy['duration'] = {'n': '7', 'd': 2};
    c.setNestedLengthPolicy('extend');
    c.commitNestedExit();
    expect(session.editMessage, contains('写回'));
    final afterDoc = Map<String, dynamic>.from(c.data['nleDocument'] as Map);
    String? childStart;
    String? later;
    for (final seq in afterDoc['sequences'] as List) {
      for (final track in seq['tracks'] as List) {
        for (final item in track['items'] as List) {
          if (item['id'] == 'clip-v1' && seq['id'] != afterDoc['rootSequenceId']) {
            childStart = '${item['timelineRange']['start']}';
          }
          if (item['id'] == 'clip-v2') later = '${item['timelineRange']['start']}';
        }
      }
    }
    expect(childStart, '{d: 2, n: 1}');
    expect(later, '{d: 1, n: 5}');
  });

}
