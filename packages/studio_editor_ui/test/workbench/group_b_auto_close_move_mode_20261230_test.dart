import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/pro_timeline_editor.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/workbench_session.dart';

import '../professional/project_fixture.dart';

Future<void> pumpTimeline(
  WidgetTester tester,
  DesktopWorkbenchSession s,
) async {
  tester.view.physicalSize = const Size(1600, 900);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: ListenableBuilder(
          listenable: s,
          builder: (context, _) => ProTimelineEditor(session: s),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

int startOf(DesktopWorkbenchSession s, String id) =>
    s.clips.firstWhere((c) => c.id == id).startUs;

double ppsFor(WidgetTester tester, DesktopWorkbenchSession s, String id) {
  final c = s.clips.firstWhere((c) => c.id == id);
  final w = tester.getSize(find.byKey(Key('workbench-clip-$id'))).width;
  return w / (c.durationUs / 1e6);
}

void main() {
  testWidgets(
    'T5 toggle default OFF, >=48dp, no undo, resets on bindDraft/restore, kept on undo/redo',
    (tester) async {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      await pumpTimeline(tester, s);
      final btn = find.byKey(const ValueKey('pro-timeline-auto-close-move'));
      expect(btn, findsOneWidget);
      expect(s.autoCloseMoveEnabled, isFalse);
      expect(find.text('磁吸闭合：关'), findsOneWidget);
      final size = tester.getSize(btn);
      expect(size.width, greaterThanOrEqualTo(48));
      expect(size.height, greaterThanOrEqualTo(48));

      final undo0 = s.undoDepth;
      await tester.ensureVisible(btn);
      await tester.tap(btn);
      await tester.pumpAndSettle();
      expect(s.autoCloseMoveEnabled, isTrue);
      expect(find.text('磁吸闭合：开'), findsOneWidget);
      expect(s.undoDepth, undo0);

      // undo/redo keep the toggle.
      // Default A1 carries clip-a1 [0,8) with syncLock on, which crosses the
      // vacated [0,1) and is correctly refused; turn A1 syncLock off here.
      s.setTrack('A1', syncLock: false);
      final undoA = s.undoDepth;
      final ok = s.professional.commitProfessionalAutoCloseMove(
        'clip-v1',
        1000000,
      );
      expect(ok, isTrue, reason: s.editMessage);
      expect(s.undoDepth, undoA + 1);
      s.undo();
      expect(s.autoCloseMoveEnabled, isTrue);
      s.redo();
      expect(s.autoCloseMoveEnabled, isTrue);

      final json = s.toProjectJson();
      s.bindDraft(draftId: 'other-draft');
      expect(s.autoCloseMoveEnabled, isFalse);

      s.setAutoCloseMoveEnabled(true);
      expect(s.restoreProjectJson(json), isTrue);
      expect(s.autoCloseMoveEnabled, isFalse);

      s.setAutoCloseMoveEnabled(true);
      expect(s.restoreProjectJsonUndoable(json), isTrue);
      expect(s.autoCloseMoveEnabled, isTrue);
    },
  );

  testWidgets(
    'T5 default empty _professional: drag move closes source gap, single undo, undo/redo',
    (tester) async {
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      expect(s.professionalPanelPreview, isEmpty);
      s.setAutoCloseMoveEnabled(true);
      await pumpTimeline(tester, s);
      s.setTrack('A1', syncLock: false);
      final before = jsonEncode(s.professional.nleDocument.toJson());
      final undo0 = s.undoDepth;
      final pps = ppsFor(tester, s, 'clip-v1');
      // Move clip-v1 [0,4) right by 1s: vacated [0,1) closes, clip-v2 [5,8) -> [4,7).
      final g = await tester.startGesture(
        tester.getCenter(find.byKey(const Key('workbench-clip-clip-v1'))),
      );
      await g.moveBy(const Offset(30, 0));
      await tester.pump();
      await g.moveBy(Offset(pps * 1.0, 0));
      await tester.pump();
      await g.up();
      await tester.pumpAndSettle();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(startOf(s, 'clip-v1'), 0);
      expect(startOf(s, 'clip-v2'), 4000000);
      expect(s.undoDepth, undo0 + 1);
      expect(s.professionalPanelPreview['lastNleOp'], 'MoveClips:autoClose');
      final after = jsonEncode(s.professional.nleDocument.toJson());
      s.undo();
      expect(jsonEncode(s.professional.nleDocument.toJson()), before);
      expect(startOf(s, 'clip-v2'), 5000000);
      s.redo();
      expect(jsonEncode(s.professional.nleDocument.toJson()), after);
      expect(startOf(s, 'clip-v2'), 4000000);
    },
  );

  Future<void> dragBy(WidgetTester tester, Finder f, double dx) async {
    final g = await tester.startGesture(tester.getCenter(f));
    await g.moveBy(Offset(dx.isNegative ? -30 : 30, 0));
    await tester.pump();
    await g.moveBy(Offset(dx, 0));
    await tester.pump();
    await g.up();
    await tester.pumpAndSettle();
  }

  Map<String, dynamic> fixture3() {
    final raw = jsonDecode(projectFixture) as Map<String, dynamic>;
    final seq = raw['sequences'][0] as Map<String, dynamic>;
    final v1 = (seq['tracks'] as List)[0] as Map<String, dynamic>;
    final template = (v1['items'] as List)[0] as Map<String, dynamic>;
    final asset = (raw['assets'] as List)[0] as Map<String, dynamic>;
    ((asset['streams'] as List)[0] as Map)['duration'] = doc.Q.of(10).toJson();
    v1['items'] = [
      for (var i = 0; i < 3; i++)
        {
          ...jsonDecode(jsonEncode(template)) as Map<String, dynamic>,
          'id': 'clip-$i',
          'trackId': v1['id'],
          'timelineRange': {
            'start': doc.Q.of(i).toJson(),
            'duration': doc.Q.of(1).toJson(),
          },
          'sourceRange': {
            'start': doc.Q.of(i + 1).toJson(),
            'duration': doc.Q.of(1).toJson(),
          },
        },
    ];
    seq['duration'] = doc.Q.of(3).toJson();
    return raw;
  }

  testWidgets(
    'T5 edge trims unchanged with toggle ON; OFF drag equals baseline',
    (tester) async {
      Future<(int, int, int, int)> trimRun(bool on, String side) async {
        final s = DesktopWorkbenchSession();
        s.setTrack('A1', syncLock: false);
        s.setAutoCloseMoveEnabled(on);
        await pumpTimeline(tester, s);
        final u = s.undoDepth;
        await dragBy(
          tester,
          find.byKey(Key('trim-$side-clip-v1')),
          side == 'left' ? 40 : -40,
        );
        final c = s.clips.firstWhere((c) => c.id == 'clip-v1');
        final r = (
          c.startUs,
          c.durationUs,
          s.undoDepth - u,
          startOf(s, 'clip-v2'),
        );
        await tester.pumpWidget(const SizedBox());
        s.dispose();
        return r;
      }

      for (final side in ['left', 'right']) {
        final off = await trimRun(false, side);
        final on = await trimRun(true, side);
        expect(on, off, reason: side);
        expect(off.$3, 1, reason: '$side trim should commit once');
      }

      Future<(int, int, int)> moveRun(bool on) async {
        final s = DesktopWorkbenchSession();
        s.setTrack('A1', syncLock: false);
        s.setAutoCloseMoveEnabled(on);
        await pumpTimeline(tester, s);
        final u = s.undoDepth;
        final rt = s.debugProfessionalJsonRoundTrips;
        final pps = ppsFor(tester, s, 'clip-v1');
        await dragBy(
          tester,
          find.byKey(const Key('workbench-clip-clip-v1')),
          pps,
        );
        if (!on) {
          expect(
            s.debugProfessionalJsonRoundTrips - rt,
            0,
            reason: 'OFF drag must not round-trip professional JSON',
          );
        }
        final r = (
          startOf(s, 'clip-v1'),
          startOf(s, 'clip-v2'),
          s.undoDepth - u,
        );
        await tester.pumpWidget(const SizedBox());
        s.dispose();
        return r;
      }

      final offMove = await moveRun(false);
      expect(offMove, (1000000, 5000000, 1));
      final onMove = await moveRun(true);
      expect(onMove, (0, 4000000, 1));
    },
  );

  test('T5 OFF browsing does not add professional JSON round trips', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    final n = s.debugProfessionalJsonRoundTrips;
    final preview = s.professionalPanelPreview;
    expect(preview, isEmpty);
    expect(s.autoCloseMoveEnabled, isFalse);
    expect(s.debugProfessionalJsonRoundTrips, n);
  });

  test('T5 30fps non-integer microseconds quantize to frame grid; zero delta skips publish', () {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.setTrack('A1', syncLock: false);
    doc.Q start(String id) => doc.Q.fromJson(
      [
        for (final t
            in s.professional.nleDocument.toJson()['sequences'][0]['tracks']
                as List)
          for (final c in t['items'] as List)
            if (c['id'] == id) c as Map,
      ].single['timelineRange']['start'],
    );
    expect(start('clip-v1'), doc.Q.of(0));
    final u = s.undoDepth;
    // 66667us is the rounded microsecond of 30fps frame 2.
    expect(
      s.professional.commitProfessionalAutoCloseMove('clip-v1', 66667),
      isTrue,
      reason: s.editMessage,
    );
    expect(s.undoDepth, u + 1);
    // clip-v1 [0,4) -> target 2/30; vacated [0, 2/30) closes again, and the
    // downstream clip-v2 [5,8) shifts left by exactly 2 frames.
    final fps = doc.FrameRate(30, 1);
    expect(start('clip-v1'), doc.Q.of(0));
    expect(start('clip-v2'), doc.Q.of(5) - doc.Q.of(2, 30));
    expect(
      fps.quantize(start('clip-v2'), doc.Rounding.tiesToEven),
      start('clip-v2'),
    );

    // Document clip on frame 1: move to 66667us (== frame 2) then repeat.
    final s2 = DesktopWorkbenchSession();
    addTearDown(s2.dispose);
    s2.setTrack('A1', syncLock: false);
    expect(
      s2.professional.commitProfessionalAutoCloseMove('clip-v1', 33333),
      isTrue,
      reason: s2.editMessage,
    );
    final u2 = s2.undoDepth;
    final v2Before = startOf(s2, 'clip-v2');
    expect(
      s2.professional.commitProfessionalAutoCloseMove('clip-v1', 66667),
      isTrue,
      reason: s2.editMessage,
    );
    expect(s2.undoDepth, u2 + 1);
    // Moved right by 2 frames from 0, vacated [0, 2/30) re-closes, clip-v2
    // shifts left by 2 frames.
    expect(startOf(s2, 'clip-v2'), v2Before - 66667);
    // 10000us quantizes to frame 0 == current start of clip-v1:
    // delta == 0 -> no publish, no undo step.
    final u3 = s2.undoDepth;
    final snap = jsonEncode(s2.professionalPanelPreview);
    expect(
      s2.professional.commitProfessionalAutoCloseMove('clip-v1', 10000),
      isTrue,
    );
    expect(s2.undoDepth, u3);
    expect(jsonEncode(s2.professionalPanelPreview), snap);
  });

  test('T6 refusals show code and 工程未改动, zero write, zero undo, no editClip fallback', () {
    // Target overlap -> COLLISION.
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.setTrack('A1', syncLock: false);
    s.setAutoCloseMoveEnabled(true);
    var before = jsonEncode(s.professional.nleDocument.toJson());
    var u = s.undoDepth;
    // clip-v2 [5,8) moved left to 3s overlaps clip-v1 [0,4).
    expect(
      s.professional.commitProfessionalAutoCloseMove('clip-v2', 3000000),
      isFalse,
    );
    expect(s.editMessage, contains('COLLISION'));
    expect(s.editMessage, contains('工程未改动'));
    expect(jsonEncode(s.professional.nleDocument.toJson()), before);
    expect(s.undoDepth, u);
    expect(startOf(s, 'clip-v2'), 5000000);

    // syncLock blocking audio.
    final s2 = DesktopWorkbenchSession();
    addTearDown(s2.dispose);
    before = jsonEncode(s2.professional.nleDocument.toJson());
    u = s2.undoDepth;
    expect(
      s2.professional.commitProfessionalAutoCloseMove('clip-v1', 1000000),
      isFalse,
    );
    expect(s2.editMessage, contains('AUTO_CLOSE_BLOCKED'));
    expect(s2.editMessage, contains('工程未改动'));
    expect(jsonEncode(s2.professional.nleDocument.toJson()), before);
    expect(s2.undoDepth, u);

    // Locked track.
    final s3 = DesktopWorkbenchSession();
    addTearDown(s3.dispose);
    s3.setTrack('A1', syncLock: false);
    s3.setTrack('V1', locked: true);
    before = jsonEncode(s3.professional.nleDocument.toJson());
    u = s3.undoDepth;
    expect(
      s3.professional.commitProfessionalAutoCloseMove('clip-v1', 1000000),
      isFalse,
    );
    expect(s3.editMessage, contains('FIELD_LOCKED'));
    expect(s3.editMessage, contains('工程未改动'));
    expect(jsonEncode(s3.professional.nleDocument.toJson()), before);
    expect(s3.undoDepth, u);
  });

  test(
    'T6 transition broken refuses with TRANSITION_RANGE_EDIT_REQUIRES_REMOVAL',
    () {
      var project = doc.ProjectDocument.fromJson(fixture3());
      var serial = 700;
      project = doc.applyEdit(
        project,
        doc.SetDissolve('clip-0', 'clip-1', doc.Q.of(1, 5), doc.Q.of(1, 5)),
        nextVersion: (_) => '${serial++}',
        newId: () => 'tr-${serial++}',
      );
      final s = DesktopWorkbenchSession();
      addTearDown(s.dispose);
      s.professional.bindNleDocument(project);
      final before = jsonEncode(s.professional.nleDocument.toJson());
      final u = s.undoDepth;
      expect(s.professional.nleDocument.toJson()['transitions'], hasLength(1));
      expect(
        s.professional.commitProfessionalAutoCloseMove('clip-0', 3000000),
        isFalse,
      );
      expect(s.editMessage, contains('TRANSITION_RANGE_EDIT_REQUIRES_REMOVAL'));
      expect(s.editMessage, contains('工程未改动'));
      expect(jsonEncode(s.professional.nleDocument.toJson()), before);
      expect(s.undoDepth, u);
    },
  );
}
