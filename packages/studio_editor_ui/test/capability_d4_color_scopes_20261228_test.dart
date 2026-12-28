import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/professional_workbench_controller.dart';
import 'package:studio_editor_ui/inspector_file_lut_push_controls.dart';
import 'package:studio_editor_ui/professional_workbench_panels.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_media_cache/studio_media_cache.dart';

const cube = '''
TITLE "invert"
LUT_3D_SIZE 2
1 1 1
0 1 1
1 0 1
0 0 1
1 1 0
0 1 0
1 0 0
0 0 0
''';

Widget harness(DesktopWorkbenchSession session, {FileLutCubeTextPicker? picker}) {
  return MaterialApp(
    home: Scaffold(
      body: AnimatedBuilder(
        animation: session,
        builder: (context, _) => ProfessionalInspector(
          controller: session.professional,
          tab: '调色',
          fileLutCubeTextPicker: picker,
        ),
      ),
    ),
  );
}

void seed(ProfessionalWorkbenchController c) {
  c.pixels[c.clipId] = ProfessionalPixels(
    2,
    1,
    Uint8List.fromList([40, 120, 210, 255, 180, 90, 30, 255]),
  );
}

void main() {
  testWidgets('T1 cube import via picker or paste, unavailable picker, invalid text', (tester) async {
    final session = DesktopWorkbenchSession();
    addTearDown(session.dispose);
    final c = session.professional;
    seed(c);
    await tester.pumpWidget(harness(session, picker: () async => cube));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('pro-inputLut-pick-cube')));
    await tester.tap(find.byKey(const Key('pro-inputLut-pick-cube')));
    await tester.pumpAndSettle();
    expect(c.config['inputLutData'], isA<Map>());
    expect((c.config['inputLutData'] as Map)['cubeText'], contains('LUT_3D_SIZE 2'));
    final imported = Uint8List.fromList(c.gradedPixels!.rgba);

    final session2 = DesktopWorkbenchSession();
    addTearDown(session2.dispose);
    seed(session2.professional);
    await tester.pumpWidget(harness(session2));
    await tester.pumpAndSettle();
    final pick = tester.widget<OutlinedButton>(find.byKey(const Key('pro-inputLut-pick-cube')));
    expect(pick.onPressed, isNull);
    expect(find.text('此平台未配置文件选择器，请在下方粘贴 .cube 文本'), findsWidgets);
    await tester.enterText(find.byKey(const Key('pro-creativeLut-paste-cube')), cube);
    await tester.ensureVisible(find.byKey(const Key('pro-creativeLut-apply-cube')));
    await tester.tap(find.byKey(const Key('pro-creativeLut-apply-cube')));
    await tester.pumpAndSettle();
    expect(session2.professional.config['creativeLutData'], isA<Map>());

    await tester.enterText(find.byKey(const Key('pro-outputLut-paste-cube')), 'not a cube');
    await tester.ensureVisible(find.byKey(const Key('pro-outputLut-apply-cube')));
    await tester.tap(find.byKey(const Key('pro-outputLut-apply-cube')));
    await tester.pumpAndSettle();
    expect(session2.professional.config['outputLutData'], isNull);
    expect(session2.professional.config['outputLut'], isNot('warm'));
    expect(find.byKey(const Key('pro-outputLut-cube-error')), findsOneWidget);
    expect(imported, isNotEmpty);
  });

  test('T2 bypass and zero strength equal identity for that stage', () {
    final session = DesktopWorkbenchSession();
    addTearDown(session.dispose);
    final c = session.professional;
    seed(c);
    final identity = Uint8List.fromList(c.gradedPixels!.rgba);
    expect(c.importStageCube('inputLut', cube), isNull);
    final graded = Uint8List.fromList(c.gradedPixels!.rgba);
    expect(graded, isNot(orderedEquals(identity)));
    c.set('inputLutBypass', true);
    expect(c.gradedPixels!.rgba, orderedEquals(identity));
    c.set('inputLutBypass', false);
    c.set('inputLutStrength', 0);
    expect(c.gradedPixels!.rgba, orderedEquals(identity));
  });

  test('T3 curve points stay monotonic, middle drag cannot cross neighbors, wheel keys stay', () {
    final session = DesktopWorkbenchSession();
    addTearDown(session.dispose);
    final c = session.professional;
    seed(c);
    c.set('liftR', 0.11);
    c.set('gammaG', 0.22);
    c.set('gainB', 0.33);
    final linear = Uint8List.fromList(c.gradedPixels!.rgba);
    c.set('rgbCurve', 'contrast');
    final contrast = Uint8List.fromList(c.gradedPixels!.rgba);
    expect(contrast, isNot(orderedEquals(linear)));
    c.set('rgbCurve', 'linear');
    expect(c.gradedPixels!.rgba, orderedEquals(linear));

    c.addCurvePoint('lumaCurvePoints');
    final points = c.curvePoints('lumaCurvePoints');
    expect(points.length, 3);
    c.setCurvePoint('lumaCurvePoints', 1, 0.99, 0.4);
    final moved = c.curvePoints('lumaCurvePoints');
    expect(moved.first['x'], 0);
    expect(moved.last['x'], 1);
    expect(moved[1]['x']!, lessThanOrEqualTo(moved[2]['x']! - 0.01 + 1e-9));
    expect(moved[1]['x']!, greaterThanOrEqualTo(moved[0]['x']! + 0.01 - 1e-9));
    var previous = -1.0;
    for (var i = 0; i <= 20; i++) {
      final y = c.evaluateCurve('lumaCurvePoints', i / 20);
      expect(y, greaterThanOrEqualTo(previous - 1e-6));
      previous = y;
    }
    c.deleteCurvePoint('lumaCurvePoints', 0);
    expect(c.curvePoints('lumaCurvePoints').first['x'], 0);
    expect(c.config['liftR'], 0.11);
    expect(c.config['gammaG'], 0.22);
    expect(c.config['gainB'], 0.33);
  });

  test('T4 red curve changes only red channel', () {
    final session = DesktopWorkbenchSession();
    addTearDown(session.dispose);
    final c = session.professional;
    seed(c);
    final before = Uint8List.fromList(c.gradedPixels!.rgba);
    c.set('redCurvePoints', [
      {'x': 0.0, 'y': 0.0},
      {'x': 0.5, 'y': 0.2},
      {'x': 1.0, 'y': 1.0},
    ]);
    final after = c.gradedPixels!.rgba;
    expect(after[0], isNot(before[0]));
    expect(after[1], before[1]);
    expect(after[2], before[2]);
  });

  testWidgets('T4 numeric input edits a curve point and canvas drag does not throw', (tester) async {
    final session = DesktopWorkbenchSession();
    addTearDown(session.dispose);
    await tester.pumpWidget(harness(session));
    await tester.pumpAndSettle();
    final field = find.byKey(const Key('pro-curve-lumaCurvePoints-y'));
    await tester.ensureVisible(field);
    await tester.enterText(find.byKey(const Key('pro-curve-lumaCurvePoints-x')), '0');
    await tester.enterText(field, '0.25');
    await tester.tap(find.byKey(const Key('pro-curve-lumaCurvePoints-apply')));
    await tester.pumpAndSettle();
    expect(session.professional.curvePoints('lumaCurvePoints').first['y'], closeTo(0.25, 0.001));
    final canvas = find.byKey(const Key('pro-curve-lumaCurvePoints'));
    await tester.ensureVisible(canvas);
    await tester.drag(canvas, const Offset(0, -30));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  test('T5 playhead move marks scope sample stale and resample records playhead source time', () async {
    final session = DesktopWorkbenchSession();
    addTearDown(session.dispose);
    final c = session.professional;
    final clip = c.clip!;
    session.putMedia(
      MediaBinEntry(
        source: MediaCacheSource(
          assetId: clip.assetId ?? clip.id,
          sourceHash: 'a' * 64,
          uri: 'fixture',
          durationUs: 4000000,
        ),
        name: 'fixture',
        type: MediaBinType.video,
      ),
    );
    final cache = _OneFrameCache();
    c.filmstripCache = cache;
    await c.readPixels();
    expect(c.scopesStale, isFalse);
    final firstSource = c.sampledSourceUs;
    session.scrubTo(1000000);
    expect(c.scopesStale, isTrue);
    await c.readPixels();
    expect(c.scopesStale, isFalse);
    expect(c.sampledSourceUs, isNot(firstSource));
    expect(cache.requested, isNotEmpty);
    expect(cache.requested.last, c.sampledSourceUs);
    expect(cache.requested.last, greaterThan(cache.requested.first));
  });

  test('T6 missing real frame cache keeps rejection path', () async {
    final session = DesktopWorkbenchSession();
    addTearDown(session.dispose);
    final c = session.professional;
    c.filmstripCache = null;
    await c.readPixels();
    expect(c.gradedPixels, isNull);
    expect(c.scopes, isNull);
  });

  test('T7 color page edits do not change the program document', () {
    final session = DesktopWorkbenchSession();
    addTearDown(session.dispose);
    final c = session.professional;
    seed(c);
    final before = session.professional.workbenchProgramDocument?.call().toJson().toString();
    c.importStageCube('inputLut', cube);
    c.set('saturation', 0.2);
    c.addCurvePoint('lumaCurvePoints');
    final after = session.professional.workbenchProgramDocument?.call().toJson().toString();
    expect(after, before);
  });

  testWidgets('T4 vertical curve drag does not scroll the outer inspector', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final session = DesktopWorkbenchSession();
    addTearDown(session.dispose);
    final c = session.professional;
    c.addCurvePoint('lumaCurvePoints');
    await tester.pumpWidget(harness(session));
    await tester.pumpAndSettle();
    final canvas = find.byKey(const Key('pro-curve-lumaCurvePoints'));
    await tester.ensureVisible(canvas);
    await tester.pumpAndSettle();
    final scrollable = tester.state<ScrollableState>(
      find.descendant(
        of: find.byKey(const Key('pro-inspector-调色')),
        matching: find.byType(Scrollable),
      ).first,
    );
    final beforeOffset = scrollable.position.pixels;
    final beforeY = c.curvePoints('lumaCurvePoints')[1]['y'];
    final box = tester.getRect(canvas);
    final start = Offset(box.left + box.width * 0.5, box.top + box.height * 0.5);
    await tester.dragFrom(start, const Offset(0, -40));
    await tester.pumpAndSettle();
    expect(scrollable.position.pixels, closeTo(beforeOffset, 0.5));
    expect(c.curvePoints('lumaCurvePoints')[1]['y'], isNot(closeTo(beforeY!, 0.001)));
  });

  test('curve drag is one undo step', () {
    final session = DesktopWorkbenchSession();
    addTearDown(session.dispose);
    final c = session.professional;
    c.addCurvePoint('lumaCurvePoints');
    final before = c.curvePoints('lumaCurvePoints')[1]['y'];
    final depth = session.undoDepth;
    c.beginSliderGesture('lumaCurvePoints');
    c.setCurvePoint('lumaCurvePoints', 1, 0.5, 0.2);
    c.setCurvePoint('lumaCurvePoints', 1, 0.5, 0.3);
    c.endSliderGesture();
    expect(session.undoDepth, depth + 1);
    session.undo();
    expect(c.curvePoints('lumaCurvePoints')[1]['y'], closeTo(before!, 0.001));
  });

}

class _OneFrameCache implements FilmstripCachePort {
  final requested = <int>[];
  @override
  Future<List<Uint8List>?> read(FilmstripRequest request) async {
    requested.add(request.sourceInUs);
    // 1x1 PNG
    return [
      Uint8List.fromList([
        137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82,
        0, 0, 0, 1, 0, 0, 0, 1, 8, 2, 0, 0, 0, 144, 119, 83, 222,
        0, 0, 0, 12, 73, 68, 65, 84, 8, 215, 99, 248, 207, 192, 0, 0,
        3, 1, 1, 0, 24, 221, 141, 176, 0, 0, 0, 0, 73, 69, 78, 68,
        174, 66, 96, 130,
      ]),
    ];
  }
}
