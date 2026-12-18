// Workbench UI Batch 4 Slice 1 (2026-12-18):
// G9 Iris/Circle Wipe transition (studio.fx/irisWipeTransition@1.0.0) inline Inspector controls.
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

List<Map> _irises(DesktopWorkbenchSession s) =>
    doc.irisWipeTransitionEffects(s.professional.nleDocument.toJson());

Future<void> _pumpInspector(
  WidgetTester t,
  DesktopWorkbenchSession s,
  String tab,
) async {
  const size = Size(900, 6200);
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
  group('Batch 4 Slice 1: G9 Iris Wipe inline Inspector controls', () {
    testWidgets(
      'open and close modes write studio.fx/irisWipeTransition@1.0.0 with >=48dp targets; undo/redo & remove',
      (t) async {
        final s = DesktopWorkbenchSession();
        addTearDown(s.dispose);
        s.professional.bindNleDocument(_threeClips());
        s.selectClip('clip-0');
        await _pumpInspector(t, s, '动效');

        expect(find.byKey(const Key('inspector-iris-section')), findsOneWidget);
        expect(_textOf(t, 'inspector-iris-pair'), contains('clip-0'));
        expect(_textOf(t, 'inspector-iris-pair'), contains('clip-1'));
        expect(_textOf(t, 'inspector-iris-state'), contains('无'));

        for (final k in [
          'inspector-iris-mode-open',
          'inspector-iris-mode-close',
          'inspector-iris-apply',
          'inspector-iris-remove',
        ]) {
          final f = find.byKey(Key(k));
          expect(f, findsOneWidget);
          final size = t.getSize(f);
          expect(size.width, greaterThanOrEqualTo(48));
          expect(size.height, greaterThanOrEqualTo(48));
        }

        // Apply default 'open' mode
        await _tapKey(t, 'inspector-iris-mode-open');
        await _tapKey(t, 'inspector-iris-apply');
        expect(_irises(s), hasLength(1));
        expect((_irises(s).single['parameters'] as Map)['mode'], 'open');
        expect(_textOf(t, 'inspector-iris-state'), contains('中心展开'));

        // Switch to 'close' mode
        await _tapKey(t, 'inspector-iris-mode-close');
        await _tapKey(t, 'inspector-iris-apply');
        expect(_irises(s), hasLength(1));
        expect((_irises(s).single['parameters'] as Map)['mode'], 'close');
        expect(_textOf(t, 'inspector-iris-state'), contains('中心收合'));

        // Undo / redo close -> open -> close
        s.undo();
        await t.pumpAndSettle();
        expect((_irises(s).single['parameters'] as Map)['mode'], 'open');
        s.redo();
        await t.pumpAndSettle();
        expect((_irises(s).single['parameters'] as Map)['mode'], 'close');

        // Remove & undo restore
        await _tapKey(t, 'inspector-iris-remove');
        expect(_irises(s), isEmpty);
        expect(_textOf(t, 'inspector-iris-state'), contains('无'));

        s.undo();
        await t.pumpAndSettle();
        expect(_irises(s), hasLength(1));
      },
    );

    testWidgets(
      'mutual exclusion with push, slide, wipe, dipToColor, and speedCurve surfaces UNSUPPORTED_EDIT_TECHNIQUE without mutating doc',
      (t) async {
        // Conflict with dipToColor on same cut via widget tap.
        final s1 = DesktopWorkbenchSession();
        addTearDown(s1.dispose);
        s1.professional.bindNleDocument(_threeClips());
        s1.selectClip('clip-0');
        expect(
          s1.professional
              .applyInspectorDipToColorTransition(
                'clip-0',
                beforeFrames: 6,
                afterFrames: 6,
              )
              .ok,
          isTrue,
        );
        final beforeDip = s1.professional.nleDocument.canonicalJson;
        await _pumpInspector(t, s1, '动效');
        await _tapKey(t, 'inspector-iris-apply');
        expect(
          _textOf(t, 'inspector-iris-error'),
          contains('UNSUPPORTED_EDIT_TECHNIQUE'),
        );
        expect(s1.professional.nleDocument.canonicalJson, beforeDip);
        expect(_irises(s1), isEmpty);

        // Conflict with wipe, slide, push, and speedCurve.
        for (final setup in [
          (DesktopWorkbenchSession s) => s.professional
              .applyInspectorWipeTransition(
                'clip-0',
                beforeFrames: 6,
                afterFrames: 6,
              ),
          (DesktopWorkbenchSession s) => s.professional
              .applyInspectorSlideTransition(
                'clip-0',
                beforeFrames: 6,
                afterFrames: 6,
              ),
          (DesktopWorkbenchSession s) => s.professional
              .applyInspectorPushTransition(
                'clip-0',
                direction: 'left',
                beforeFrames: 6,
                afterFrames: 6,
              ),
          (DesktopWorkbenchSession s) => s.professional
              .applyInspectorSpeedCurve('clip-0', [
            doc.SpeedCurvePoint(doc.Q.of(0), doc.Q.of(1, 2)),
            doc.SpeedCurvePoint(doc.Q.of(1), doc.Q.of(2)),
          ]),
        ]) {
          final s = DesktopWorkbenchSession();
          addTearDown(s.dispose);
          s.professional.bindNleDocument(_threeClips());
          expect(setup(s).ok, isTrue);
          final before = s.professional.nleDocument.canonicalJson;
          final out = s.professional.applyInspectorIrisWipeTransition(
            'clip-0',
            beforeFrames: 6,
            afterFrames: 6,
          );
          expect(out.ok, isFalse);
          expect(out.code, 'UNSUPPORTED_EDIT_TECHNIQUE');
          expect(s.professional.nleDocument.canonicalJson, before);
        }
      },
    );

    testWidgets(
      'invalid frames refuse TRANSITION_RANGE, illegal mode refuses UNSUPPORTED_EDIT_TECHNIQUE, last clip refuses TRANSITION_NOT_ADJACENT, locked track refuses FIELD_LOCKED',
      (t) async {
        final s = DesktopWorkbenchSession();
        addTearDown(s.dispose);
        s.professional.bindNleDocument(_threeClips());
        s.selectClip('clip-0');
        final before = s.professional.nleDocument.canonicalJson;

        await _pumpInspector(t, s, '动效');
        await t.enterText(find.byKey(const Key('inspector-iris-before')), '0');
        await t.enterText(find.byKey(const Key('inspector-iris-after')), '0');
        await _tapKey(t, 'inspector-iris-apply');
        expect(
          _textOf(t, 'inspector-iris-error'),
          contains('TRANSITION_RANGE'),
        );
        expect(s.professional.nleDocument.canonicalJson, before);

        // Illegal mode via controller
        final badMode = s.professional.applyInspectorIrisWipeTransition(
          'clip-0',
          mode: 'star',
          beforeFrames: 6,
          afterFrames: 6,
        );
        expect(badMode.ok, isFalse);
        expect(badMode.code, 'UNSUPPORTED_EDIT_TECHNIQUE');
        expect(s.professional.nleDocument.canonicalJson, before);

        // Last clip has no right neighbour
        s.selectClip('clip-2');
        await t.pumpAndSettle();
        await t.enterText(find.byKey(const Key('inspector-iris-before')), '6');
        await t.enterText(find.byKey(const Key('inspector-iris-after')), '6');
        await _tapKey(t, 'inspector-iris-apply');
        expect(
          _textOf(t, 'inspector-iris-error'),
          contains('TRANSITION_NOT_ADJACENT'),
        );
        expect(s.professional.nleDocument.canonicalJson, before);

        // Locked track
        final sLocked = DesktopWorkbenchSession();
        addTearDown(sLocked.dispose);
        sLocked.professional.bindNleDocument(_threeClips(lockedTrack: true));
        final beforeLocked = sLocked.professional.nleDocument.canonicalJson;
        final lockedOut = sLocked.professional.applyInspectorIrisWipeTransition(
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
