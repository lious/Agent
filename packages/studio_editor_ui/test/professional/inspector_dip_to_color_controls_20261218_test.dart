// Workbench UI Batch 3 Slice 2 (2026-12-18):
// G8 Dip-to-Color transition (studio.fx/dipToColorTransition@1.0.0) inline Inspector controls.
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

List<Map> _dips(DesktopWorkbenchSession s) =>
    doc.dipToColorTransitionEffects(s.professional.nleDocument.toJson());

Future<void> _pumpInspector(
  WidgetTester t,
  DesktopWorkbenchSession s,
  String tab,
) async {
  const size = Size(900, 5600);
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
  group('Batch 3 Slice 2: G8 Dip-to-Color inline Inspector controls', () {
    testWidgets(
      'black/white presets and custom RGB write studio.fx/dipToColorTransition@1.0.0 with >=48dp targets; undo/redo & remove',
      (t) async {
        final s = DesktopWorkbenchSession();
        addTearDown(s.dispose);
        s.professional.bindNleDocument(_threeClips());
        s.selectClip('clip-0');
        await _pumpInspector(t, s, '动效');

        expect(find.byKey(const Key('inspector-dip-section')), findsOneWidget);
        expect(_textOf(t, 'inspector-dip-pair'), contains('clip-0'));
        expect(_textOf(t, 'inspector-dip-pair'), contains('clip-1'));
        expect(_textOf(t, 'inspector-dip-state'), contains('无'));
        expect(find.byKey(const Key('inspector-dip-swatch')), findsOneWidget);

        for (final k in [
          'inspector-dip-preset-black',
          'inspector-dip-preset-white',
          'inspector-dip-apply',
          'inspector-dip-remove',
        ]) {
          final f = find.byKey(Key(k));
          expect(f, findsOneWidget);
          final size = t.getSize(f);
          expect(size.width, greaterThanOrEqualTo(48));
          expect(size.height, greaterThanOrEqualTo(48));
        }

        // Preset 1: Dip to Black [0, 0, 0]
        await _tapKey(t, 'inspector-dip-preset-black');
        await _tapKey(t, 'inspector-dip-apply');
        expect(_dips(s), hasLength(1));
        expect(
          (_dips(s).single['parameters'] as Map)['colorRgb'],
          equals(const [0, 0, 0]),
        );
        expect(_textOf(t, 'inspector-dip-state'), contains('0, 0, 0'));

        // Preset 2: Dip to White [255, 255, 255]
        await _tapKey(t, 'inspector-dip-preset-white');
        await _tapKey(t, 'inspector-dip-apply');
        expect(_dips(s), hasLength(1));
        expect(
          (_dips(s).single['parameters'] as Map)['colorRgb'],
          equals(const [255, 255, 255]),
        );
        expect(_textOf(t, 'inspector-dip-state'), contains('255, 255, 255'));

        // Custom RGB [24, 96, 200]
        await t.enterText(find.byKey(const Key('inspector-dip-rgb-r')), '24');
        await t.enterText(find.byKey(const Key('inspector-dip-rgb-g')), '96');
        await t.enterText(find.byKey(const Key('inspector-dip-rgb-b')), '200');
        await _tapKey(t, 'inspector-dip-apply');
        expect(_dips(s), hasLength(1));
        expect(
          (_dips(s).single['parameters'] as Map)['colorRgb'],
          equals(const [24, 96, 200]),
        );
        expect(_textOf(t, 'inspector-dip-state'), contains('24, 96, 200'));

        // Undo / redo custom RGB -> white -> custom RGB
        s.undo();
        await t.pumpAndSettle();
        expect(
          (_dips(s).single['parameters'] as Map)['colorRgb'],
          equals(const [255, 255, 255]),
        );
        s.redo();
        await t.pumpAndSettle();
        expect(
          (_dips(s).single['parameters'] as Map)['colorRgb'],
          equals(const [24, 96, 200]),
        );

        // Remove & undo restore
        await _tapKey(t, 'inspector-dip-remove');
        expect(_dips(s), isEmpty);
        expect(_textOf(t, 'inspector-dip-state'), contains('无'));

        s.undo();
        await t.pumpAndSettle();
        expect(_dips(s), hasLength(1));
      },
    );

    testWidgets(
      'out-of-range or non-integer RGB refuses UNSUPPORTED_EDIT_TECHNIQUE without mutating document',
      (t) async {
        final s = DesktopWorkbenchSession();
        addTearDown(s.dispose);
        s.professional.bindNleDocument(_threeClips());
        s.selectClip('clip-0');
        final before = s.professional.nleDocument.canonicalJson;

        await _pumpInspector(t, s, '动效');
        for (final bad in [
          ['256', '0', '0'],
          ['0', '-1', '0'],
          ['0', '0', 'abc'],
        ]) {
          await t.enterText(
            find.byKey(const Key('inspector-dip-rgb-r')),
            bad[0],
          );
          await t.enterText(
            find.byKey(const Key('inspector-dip-rgb-g')),
            bad[1],
          );
          await t.enterText(
            find.byKey(const Key('inspector-dip-rgb-b')),
            bad[2],
          );
          await _tapKey(t, 'inspector-dip-apply');
          expect(
            _textOf(t, 'inspector-dip-error'),
            contains('UNSUPPORTED_EDIT_TECHNIQUE'),
          );
          expect(s.professional.nleDocument.canonicalJson, before);
          expect(_dips(s), isEmpty);
        }
      },
    );

    testWidgets(
      'mutual exclusion with push, slide, wipe, irisWipe, and speedCurve surfaces UNSUPPORTED_EDIT_TECHNIQUE without mutating doc',
      (t) async {
        // Conflict with wipe on same cut (via widget tap).
        final s1 = DesktopWorkbenchSession();
        addTearDown(s1.dispose);
        s1.professional.bindNleDocument(_threeClips());
        s1.selectClip('clip-0');
        expect(
          s1.professional
              .applyInspectorWipeTransition(
                'clip-0',
                beforeFrames: 6,
                afterFrames: 6,
              )
              .ok,
          isTrue,
        );
        final beforeWipe = s1.professional.nleDocument.canonicalJson;
        await _pumpInspector(t, s1, '动效');
        await _tapKey(t, 'inspector-dip-apply');
        expect(
          _textOf(t, 'inspector-dip-error'),
          contains('UNSUPPORTED_EDIT_TECHNIQUE'),
        );
        expect(s1.professional.nleDocument.canonicalJson, beforeWipe);
        expect(_dips(s1), isEmpty);

        // Conflict with push & slide.
        final s2 = DesktopWorkbenchSession();
        addTearDown(s2.dispose);
        s2.professional.bindNleDocument(_threeClips());
        expect(
          s2.professional
              .applyInspectorPushTransition(
                'clip-0',
                direction: 'left',
                beforeFrames: 6,
                afterFrames: 6,
              )
              .ok,
          isTrue,
        );
        final beforePush = s2.professional.nleDocument.canonicalJson;
        final dipOnPush = s2.professional.applyInspectorDipToColorTransition(
          'clip-0',
          beforeFrames: 6,
          afterFrames: 6,
        );
        expect(dipOnPush.ok, isFalse);
        expect(dipOnPush.code, 'UNSUPPORTED_EDIT_TECHNIQUE');
        expect(s2.professional.nleDocument.canonicalJson, beforePush);

        final s3 = DesktopWorkbenchSession();
        addTearDown(s3.dispose);
        s3.professional.bindNleDocument(_threeClips());
        expect(
          s3.professional
              .applyInspectorSlideTransition(
                'clip-0',
                beforeFrames: 6,
                afterFrames: 6,
              )
              .ok,
          isTrue,
        );
        final beforeSlide = s3.professional.nleDocument.canonicalJson;
        final dipOnSlide = s3.professional.applyInspectorDipToColorTransition(
          'clip-0',
          beforeFrames: 6,
          afterFrames: 6,
        );
        expect(dipOnSlide.ok, isFalse);
        expect(dipOnSlide.code, 'UNSUPPORTED_EDIT_TECHNIQUE');
        expect(s3.professional.nleDocument.canonicalJson, beforeSlide);

        // Conflict with G9 irisWipe on same cut.
        final s4 = DesktopWorkbenchSession();
        addTearDown(s4.dispose);
        s4.professional.bindNleDocument(_threeClips());
        final fps = s4.professional.sequenceFrameRateQ;
        final withIris = doc.applyEdit(
          s4.professional.nleDocument,
          doc.SetIrisWipeTransition(
            'clip-0',
            'clip-1',
            fps.frameTime(BigInt.from(6)),
            fps.frameTime(BigInt.from(6)),
          ),
          nextVersion: (_) => '2',
          newId: () => 'iris-existing',
        );
        s4.professional.bindNleDocument(withIris);
        final beforeIris = s4.professional.nleDocument.canonicalJson;
        final dipOnIris = s4.professional.applyInspectorDipToColorTransition(
          'clip-0',
          beforeFrames: 6,
          afterFrames: 6,
        );
        expect(dipOnIris.ok, isFalse);
        expect(dipOnIris.code, 'UNSUPPORTED_EDIT_TECHNIQUE');
        expect(s4.professional.nleDocument.canonicalJson, beforeIris);

        // Conflict with speedCurve on left clip.
        final s5 = DesktopWorkbenchSession();
        addTearDown(s5.dispose);
        s5.professional.bindNleDocument(_threeClips());
        expect(
          s5.professional.applyInspectorSpeedCurve('clip-0', [
            doc.SpeedCurvePoint(doc.Q.of(0), doc.Q.of(1, 2)),
            doc.SpeedCurvePoint(doc.Q.of(1), doc.Q.of(2)),
          ]).ok,
          isTrue,
        );
        final beforeSpeed = s5.professional.nleDocument.canonicalJson;
        final dipOnSpeed = s5.professional.applyInspectorDipToColorTransition(
          'clip-0',
          beforeFrames: 6,
          afterFrames: 6,
        );
        expect(dipOnSpeed.ok, isFalse);
        expect(dipOnSpeed.code, 'UNSUPPORTED_EDIT_TECHNIQUE');
        expect(s5.professional.nleDocument.canonicalJson, beforeSpeed);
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
        await t.enterText(find.byKey(const Key('inspector-dip-before')), '0');
        await t.enterText(find.byKey(const Key('inspector-dip-after')), '0');
        await _tapKey(t, 'inspector-dip-apply');
        expect(
          _textOf(t, 'inspector-dip-error'),
          contains('TRANSITION_RANGE'),
        );
        expect(s.professional.nleDocument.canonicalJson, before);

        s.selectClip('clip-2');
        await t.pumpAndSettle();
        await t.enterText(find.byKey(const Key('inspector-dip-before')), '6');
        await t.enterText(find.byKey(const Key('inspector-dip-after')), '6');
        await _tapKey(t, 'inspector-dip-apply');
        expect(
          _textOf(t, 'inspector-dip-error'),
          contains('TRANSITION_NOT_ADJACENT'),
        );
        expect(s.professional.nleDocument.canonicalJson, before);

        final sLocked = DesktopWorkbenchSession();
        addTearDown(sLocked.dispose);
        sLocked.professional.bindNleDocument(_threeClips(lockedTrack: true));
        final beforeLocked = sLocked.professional.nleDocument.canonicalJson;
        final lockedOut =
            sLocked.professional.applyInspectorDipToColorTransition(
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
