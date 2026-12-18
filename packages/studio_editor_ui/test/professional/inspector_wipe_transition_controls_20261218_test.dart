// Workbench UI Batch 3 Slice 1 (2026-12-18):
// G7 hard-edge directional wipe transition (studio.fx/wipeTransition@1.0.0)
// inline Inspector controls.
// Linux widget tests only; not six-platform acceptance; preview/export remain inconsistent.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/professional_workbench_panels.dart';
import 'package:studio_editor_ui/workbench_session.dart';

import 'project_fixture.dart';

doc.ProjectDocument _threeClips({bool lockedTrack = false}) {
  final raw = jsonDecode(projectFixture) as Map<String, dynamic>,
      track = raw['sequences'][0]['tracks'][0] as Map;
  final template = track['items'][0];
  track['locked'] = lockedTrack;
  track['items'] = [
    for (var i = 0; i < 3; i++)
      {
        ...jsonDecode(jsonEncode(template)) as Map<String, dynamic>,
        'id': 'clip-$i',
        'sourceRange': {
          'start': doc.Q.of(i).toJson(),
          'duration': doc.Q.of(1).toJson(),
        },
        'timelineRange': {
          'start': doc.Q.of(i).toJson(),
          'duration': doc.Q.of(1).toJson(),
        },
      },
  ];
  return doc.ProjectDocument.fromJson(raw);
}

List<Map> _wipes(DesktopWorkbenchSession s) =>
    doc.wipeTransitionEffects(s.professional.nleDocument.toJson());

Future<void> _pumpInspector(
  WidgetTester t,
  DesktopWorkbenchSession s,
  String tab,
) async {
  const size = Size(900, 4800);
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
  await t.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: ListenableBuilder(
          listenable: s,
          builder: (context, _) =>
              ProfessionalInspector(controller: s.professional, tab: tab),
        ),
      ),
    ),
  );
  await t.pumpAndSettle();
}

Future<void> _tapKey(WidgetTester t, String key) async {
  final f = find.byKey(Key(key));
  await t.ensureVisible(f);
  await t.tap(f);
  await t.pumpAndSettle();
}

String _textOf(WidgetTester t, String key) =>
    t.widget<Text>(find.byKey(Key(key))).data ?? '';

void main() {
  group('Batch 3 Slice 1: G7 wipe 4-direction transition controls', () {
    testWidgets(
      'four directions write studio.fx/wipeTransition@1.0.0 with >=48dp targets; undo/redo & remove',
      (t) async {
        final s = DesktopWorkbenchSession();
        addTearDown(s.dispose);
        s.professional.bindNleDocument(_threeClips());
        s.selectClip('clip-0');
        await _pumpInspector(t, s, '动效');

        expect(find.byKey(const Key('inspector-wipe-section')), findsOneWidget);
        expect(_textOf(t, 'inspector-wipe-pair'), contains('clip-0'));
        expect(_textOf(t, 'inspector-wipe-pair'), contains('clip-1'));
        expect(_textOf(t, 'inspector-wipe-state'), contains('无'));

        for (final d in ['left', 'right', 'up', 'down']) {
          final f = find.byKey(Key('inspector-wipe-dir-$d'));
          expect(f, findsOneWidget);
          final size = t.getSize(f);
          expect(size.width, greaterThanOrEqualTo(48));
          expect(size.height, greaterThanOrEqualTo(48));
        }
        expect(
          t.getSize(find.byKey(const Key('inspector-wipe-apply'))).height,
          greaterThanOrEqualTo(48),
        );
        expect(
          t.getSize(find.byKey(const Key('inspector-wipe-remove'))).height,
          greaterThanOrEqualTo(48),
        );

        for (final d in ['right', 'up', 'down', 'left']) {
          await _tapKey(t, 'inspector-wipe-dir-$d');
          await _tapKey(t, 'inspector-wipe-apply');
          final wipes = _wipes(s);
          expect(wipes, hasLength(1));
          expect((wipes.first['parameters'] as Map)['direction'], d);
          expect(_textOf(t, 'inspector-wipe-state'), contains(d));
        }

        // Undo reverts direction 'left' -> 'down'; redo restores 'left'.
        s.undo();
        await t.pumpAndSettle();
        expect((_wipes(s).first['parameters'] as Map)['direction'], 'down');

        s.redo();
        await t.pumpAndSettle();
        expect((_wipes(s).first['parameters'] as Map)['direction'], 'left');

        // Remove & undo/redo remove.
        await _tapKey(t, 'inspector-wipe-remove');
        expect(_wipes(s), isEmpty);
        expect(_textOf(t, 'inspector-wipe-state'), contains('无'));

        s.undo();
        await t.pumpAndSettle();
        expect(_wipes(s), hasLength(1));
      },
    );

    testWidgets(
      'mutual exclusion with push, slide, dipToColor, and speedCurve surfaces UNSUPPORTED_EDIT_TECHNIQUE without mutating doc',
      (t) async {
        // Conflict with push transition on same cut.
        final s1 = DesktopWorkbenchSession();
        addTearDown(s1.dispose);
        s1.professional.bindNleDocument(_threeClips());
        s1.selectClip('clip-0');
        final pushOut = s1.professional.applyInspectorPushTransition(
          'clip-0',
          direction: 'left',
          beforeFrames: 6,
          afterFrames: 6,
        );
        expect(pushOut.ok, isTrue);
        final beforePush = s1.professional.nleDocument.canonicalJson;

        await _pumpInspector(t, s1, '动效');
        await _tapKey(t, 'inspector-wipe-apply');
        expect(
          _textOf(t, 'inspector-wipe-error'),
          contains('UNSUPPORTED_EDIT_TECHNIQUE'),
        );
        expect(s1.professional.nleDocument.canonicalJson, beforePush);
        expect(_wipes(s1), isEmpty);

        // Conflict with slide transition on same cut.
        final s2 = DesktopWorkbenchSession();
        addTearDown(s2.dispose);
        s2.professional.bindNleDocument(_threeClips());
        s2.selectClip('clip-0');
        final slideOut = s2.professional.applyInspectorSlideTransition(
          'clip-0',
          beforeFrames: 6,
          afterFrames: 6,
        );
        expect(slideOut.ok, isTrue);
        final beforeSlide = s2.professional.nleDocument.canonicalJson;
        final wipeOnSlide = s2.professional.applyInspectorWipeTransition(
          'clip-0',
          beforeFrames: 6,
          afterFrames: 6,
        );
        expect(wipeOnSlide.ok, isFalse);
        expect(wipeOnSlide.code, 'UNSUPPORTED_EDIT_TECHNIQUE');
        expect(s2.professional.nleDocument.canonicalJson, beforeSlide);

        // Conflict with dipToColor on same cut.
        final s3 = DesktopWorkbenchSession();
        addTearDown(s3.dispose);
        s3.professional.bindNleDocument(_threeClips());
        final fps = s3.professional.sequenceFrameRateQ;
        final withDip = doc.applyEdit(
          s3.professional.nleDocument,
          doc.SetDipToColorTransition(
            'clip-0',
            'clip-1',
            fps.frameTime(BigInt.from(6)),
            fps.frameTime(BigInt.from(6)),
          ),
          nextVersion: (_) => '2',
          newId: () => 'dip-existing',
        );
        s3.professional.bindNleDocument(withDip);
        final beforeDip = s3.professional.nleDocument.canonicalJson;
        final wipeOnDip = s3.professional.applyInspectorWipeTransition(
          'clip-0',
          beforeFrames: 6,
          afterFrames: 6,
        );
        expect(wipeOnDip.ok, isFalse);
        expect(wipeOnDip.code, 'UNSUPPORTED_EDIT_TECHNIQUE');
        expect(s3.professional.nleDocument.canonicalJson, beforeDip);

        // Conflict with speedCurve on left clip.
        final s4 = DesktopWorkbenchSession();
        addTearDown(s4.dispose);
        s4.professional.bindNleDocument(_threeClips());
        final speedOut = s4.professional.applyInspectorSpeedCurve(
          'clip-0',
          [
            doc.SpeedCurvePoint(doc.Q.of(0), doc.Q.of(1, 2)),
            doc.SpeedCurvePoint(doc.Q.of(1), doc.Q.of(2)),
          ],
        );
        expect(speedOut.ok, isTrue);
        final beforeSpeed = s4.professional.nleDocument.canonicalJson;
        final wipeOnSpeed = s4.professional.applyInspectorWipeTransition(
          'clip-0',
          beforeFrames: 6,
          afterFrames: 6,
        );
        expect(wipeOnSpeed.ok, isFalse);
        expect(wipeOnSpeed.code, 'UNSUPPORTED_EDIT_TECHNIQUE');
        expect(s4.professional.nleDocument.canonicalJson, beforeSpeed);
      },
    );

    testWidgets(
      'invalid frames refuse TRANSITION_RANGE, last clip refuses TRANSITION_NOT_ADJACENT, locked track refuses FIELD_LOCKED',
      (t) async {
        final s = DesktopWorkbenchSession();
        addTearDown(s.dispose);
        s.professional.bindNleDocument(_threeClips());
        s.selectClip('clip-0');
        final before = s.professional.nleDocument.canonicalJson;

        await _pumpInspector(t, s, '动效');
        await t.enterText(find.byKey(const Key('inspector-wipe-before')), '0');
        await t.enterText(find.byKey(const Key('inspector-wipe-after')), '0');
        await _tapKey(t, 'inspector-wipe-apply');
        expect(
          _textOf(t, 'inspector-wipe-error'),
          contains('TRANSITION_RANGE'),
        );
        expect(s.professional.nleDocument.canonicalJson, before);

        await t.enterText(
          find.byKey(const Key('inspector-wipe-before')),
          'abc',
        );
        await _tapKey(t, 'inspector-wipe-apply');
        expect(
          _textOf(t, 'inspector-wipe-error'),
          contains('TRANSITION_RANGE'),
        );
        expect(s.professional.nleDocument.canonicalJson, before);

        // Last clip has no right neighbour.
        s.selectClip('clip-2');
        await t.pumpAndSettle();
        await t.enterText(find.byKey(const Key('inspector-wipe-before')), '6');
        await t.enterText(find.byKey(const Key('inspector-wipe-after')), '6');
        await _tapKey(t, 'inspector-wipe-apply');
        expect(
          _textOf(t, 'inspector-wipe-error'),
          contains('TRANSITION_NOT_ADJACENT'),
        );
        expect(s.professional.nleDocument.canonicalJson, before);

        // Locked track refuses TRACK_LOCKED.
        final sLocked = DesktopWorkbenchSession();
        addTearDown(sLocked.dispose);
        sLocked.professional.bindNleDocument(_threeClips(lockedTrack: true));
        final beforeLocked = sLocked.professional.nleDocument.canonicalJson;
        final lockedOut = sLocked.professional.applyInspectorWipeTransition(
          'clip-0',
          beforeFrames: 6,
          afterFrames: 6,
        );
        expect(lockedOut.ok, isFalse);
        expect(lockedOut.code, 'FIELD_LOCKED');
        expect(sLocked.professional.nleDocument.canonicalJson, beforeLocked);
      },
    );
  });
}
