
// Workbench UI Slice C (2026-12-17): inspector speed curve editor.
// Linux widget tests only; not six-platform acceptance; preview/export
// remain inconsistent.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/inspector_speed_curve_editor.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/professional_workbench_panels.dart';
import 'package:studio_editor_ui/workbench_session.dart';

import '../professional/project_fixture.dart';

doc.ProjectDocument threeClips({bool lockedTrack = false}) {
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

List<Map> speedCurves(DesktopWorkbenchSession s) =>
    doc.speedCurveEffects(s.professional.nleDocument.toJson());

Future<void> pumpInspector(WidgetTester t, DesktopWorkbenchSession s) async {
  const size = Size(900, 4000);
  t.view.physicalSize = size;
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.resetPhysicalSize);
  addTearDown(t.view.resetDevicePixelRatio);
  await t.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: ListenableBuilder(
          listenable: s,
          builder: (context, _) => ProfessionalInspector(
            controller: s.professional,
            tab: '动效',
          ),
        ),
      ),
    ),
  );
  await t.pumpAndSettle();
}

Future<void> tapKey(WidgetTester t, String key) async {
  final f = find.byKey(Key(key));
  await t.ensureVisible(f);
  await t.tap(f);
  await t.pumpAndSettle();
}

void main() {
  test('SpeedMappingDisplay.curvePointEditing is admitted', () {
    final view = const doc.SpeedMappingDisplay().present();
    expect(view.curvePointEditingOpened, isTrue);
    expect(view.technique('curvePointEditing').presentedAsAvailable, isTrue);
  });

  test('parseSpeedCurveQ accepts rationals and decimals', () {
    expect(parseSpeedCurveQ('1/4'), doc.Q.of(1, 4));
    expect(parseSpeedCurveQ('2'), doc.Q.of(2));
    expect(parseSpeedCurveQ('1.5'), doc.Q.of(3, 2));
    expect(parseSpeedCurveQ(''), isNull);
  });

  testWidgets('preset writes studio.fx/speedCurve; remove + undo/redo', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.professional.bindNleDocument(threeClips());
    s.selectClip('clip-0');
    await pumpInspector(t, s);

    expect(find.byKey(const Key('inspector-speed-curve-section')), findsOneWidget);
    expect(find.byKey(const Key('inspector-speed-curve-gate')), findsOneWidget);
    expect(find.textContaining('admitted'), findsOneWidget);
    expect(speedCurves(s), isEmpty);

    await tapKey(t, 'inspector-speed-curve-preset-ease-in-accel');
    expect(speedCurves(s), hasLength(1));
    final effect = speedCurves(s).single;
    expect(effect['type'], doc.speedCurveEffectType);
    expect(effect['pluginVersion'], doc.speedCurvePluginVersion);
    expect(effect['owner']['id'], 'clip-0');
    final points = (effect['parameters'] as Map)['points'] as List;
    expect(points, hasLength(3));

    s.undo();
    await t.pumpAndSettle();
    expect(speedCurves(s), isEmpty);
    s.redo();
    await t.pumpAndSettle();
    expect(speedCurves(s), hasLength(1));

    await tapKey(t, 'inspector-speed-curve-remove');
    expect(speedCurves(s), isEmpty);
    s.undo();
    await t.pumpAndSettle();
    expect(speedCurves(s), hasLength(1));
  });

  testWidgets('add/edit/delete control points then apply', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.professional.bindNleDocument(threeClips());
    s.selectClip('clip-1');
    await pumpInspector(t, s);

    await tapKey(t, 'inspector-speed-curve-add-point');
    // Now 3 draft points (default 2 + 1). Edit middle rate via enterText.
    await t.enterText(
      find.byKey(const Key('inspector-speed-curve-point-1-rate')),
      '2',
    );
    await t.pump();
    await t.enterText(
      find.byKey(const Key('inspector-speed-curve-point-1-u')),
      '1/2',
    );
    await t.pump();
    // Ensure last u stays at duration 1 and first at 0.
    await t.enterText(
      find.byKey(const Key('inspector-speed-curve-point-2-u')),
      '1',
    );
    await t.pump();
    await t.enterText(
      find.byKey(const Key('inspector-speed-curve-point-2-rate')),
      '1',
    );
    await t.pump();

    await tapKey(t, 'inspector-speed-curve-apply');
    expect(speedCurves(s), hasLength(1));
    final pts = [
      for (final p in (speedCurves(s).single['parameters'] as Map)['points'] as List)
        doc.SpeedCurvePoint.fromJson(Map<String, dynamic>.from(p as Map)),
    ];
    expect(pts.length, 3);
    expect(pts[0].u, doc.Q.of(0));
    expect(pts[1].u, doc.Q.of(1, 2));
    expect(pts[1].rate, doc.Q.of(2));
    expect(pts[2].u, doc.Q.of(1));

    // Delete middle point in UI then re-apply constant-ish 2-point curve.
    await tapKey(t, 'inspector-speed-curve-point-1-delete');
    await tapKey(t, 'inspector-speed-curve-apply');
    final pts2 = [
      for (final p in (speedCurves(s).single['parameters'] as Map)['points'] as List)
        doc.SpeedCurvePoint.fromJson(Map<String, dynamic>.from(p as Map)),
    ];
    expect(pts2.length, 2);
  });

  testWidgets('locked track shows FIELD_LOCKED and does not mutate', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.professional.bindNleDocument(threeClips(lockedTrack: true));
    s.selectClip('clip-0');
    await pumpInspector(t, s);

    expect(find.byKey(const Key('inspector-speed-curve-locked')), findsOneWidget);
    expect(
      t.widget<FilledButton>(find.byKey(const Key('inspector-speed-curve-apply'))).onPressed,
      isNull,
    );

    // Adapter-level refusal still honest if invoked directly.
    final outcome = s.professional.applyInspectorSpeedCurve('clip-0', [
      doc.SpeedCurvePoint(doc.Q.of(0), doc.Q.of(1)),
      doc.SpeedCurvePoint(doc.Q.of(1), doc.Q.of(2)),
    ]);
    expect(outcome.ok, isFalse);
    expect(outcome.code, 'FIELD_LOCKED');
    expect(speedCurves(s), isEmpty);
  });

  testWidgets('invalid points refuse UNSUPPORTED_EDIT_TECHNIQUE', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.professional.bindNleDocument(threeClips());
    s.selectClip('clip-0');
    await pumpInspector(t, s);

    await t.enterText(
      find.byKey(const Key('inspector-speed-curve-point-1-u')),
      '0', // not strictly increasing vs first u=0
    );
    await t.pump();
    await tapKey(t, 'inspector-speed-curve-apply');
    expect(speedCurves(s), isEmpty);
    expect(find.byKey(const Key('inspector-speed-curve-error')), findsOneWidget);
    expect(
      t.widget<Text>(find.byKey(const Key('inspector-speed-curve-error'))).data,
      contains('UNSUPPORTED_EDIT_TECHNIQUE'),
    );
  });

  testWidgets('primary controls meet 48x48 touch target', (t) async {
    final s = DesktopWorkbenchSession();
    addTearDown(s.dispose);
    s.professional.bindNleDocument(threeClips());
    s.selectClip('clip-0');
    await pumpInspector(t, s);

    Size sizeOf(String key) => t.getSize(find.byKey(Key(key)));
    expect(sizeOf('inspector-speed-curve-apply').width, greaterThanOrEqualTo(48));
    expect(sizeOf('inspector-speed-curve-apply').height, greaterThanOrEqualTo(48));
    expect(sizeOf('inspector-speed-curve-add-point').width, greaterThanOrEqualTo(48));
    expect(sizeOf('inspector-speed-curve-add-point').height, greaterThanOrEqualTo(48));
    expect(sizeOf('inspector-speed-curve-preset-constant').width, greaterThanOrEqualTo(48));
    expect(sizeOf('inspector-speed-curve-preset-constant').height, greaterThanOrEqualTo(48));
  });
}
