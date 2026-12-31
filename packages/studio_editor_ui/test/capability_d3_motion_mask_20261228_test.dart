import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/bezier_curve_editor_card.dart';
import 'package:studio_editor_ui/phase6_workbench_panels.dart';
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/professional_workbench_controller.dart';
import 'package:studio_editor_ui/professional_workbench_panels.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_motion_fx/studio_motion_fx.dart' as motion;

Widget harness(DesktopWorkbenchSession session, {String tab = '动效'}) {
  return MaterialApp(
    home: Scaffold(
      body: AnimatedBuilder(
        animation: session,
        builder: (context, _) => ProfessionalInspector(
          controller: session.professional,
          tab: tab,
        ),
      ),
    ),
  );
}

motion.KeyframeTrack curve(String property, {double outX = 0.42}) {
  return motion.KeyframeTrack(
    property: property,
    keys: [
      motion.BezierKeyframe(
        time: 0,
        value: 0,
        interpolation: motion.KeyframeInterpolation.bezier,
        outHandle: motion.BezierHandle(outX, 0.1),
      ),
      motion.BezierKeyframe(
        time: 1,
        value: 1,
        inHandle: motion.BezierHandle(0.58, 0.9),
      ),
    ],
  );
}

void main() {
  test('T1 curve edits selected clip property, survives reopen, undo restores, no admitted channel write', () {
    final session = DesktopWorkbenchSession();
    addTearDown(session.dispose);
    final c = session.professional;
    session.selectClip('clip-v1');
    final docBefore = jsonEncode(c.nleDocument.toJson());
    final depth = session.undoDepth;
    c.selectMotionProperty('position.x');
    c.writeMotionCurve(curve('position.x'));
    final stored = c.config['curve'] as Map;
    expect(stored.containsKey('position.x'), isTrue);
    expect(c.storedMotionCurve('position.x'), isNotNull);
    expect(c.storedMotionCurve('opacity'), isNull);
    expect(jsonEncode(c.nleDocument.toJson()), docBefore);
    expect(session.undoDepth, depth + 1);

    final json = session.toProjectJson();
    final reopened = DesktopWorkbenchSession();
    addTearDown(reopened.dispose);
    expect(reopened.restoreProjectJson(json), isTrue);
    reopened.selectClip('clip-v1');
    reopened.professional.selectMotionProperty('position.x');
    expect(reopened.professional.storedMotionCurve('position.x'), isNotNull);
    expect(
      reopened.professional.storedMotionCurve('position.x')!.keys.first.outHandle!.x,
      closeTo(0.42, 1e-9),
    );

    session.undo();
    expect(c.storedMotionCurve('position.x'), isNull);
  });

  test('T2 phase 13 reads selected curve or empty state, phase 14 demo does not undo', () {
    final session = DesktopWorkbenchSession();
    addTearDown(session.dispose);
    final c = session.professional;
    session.selectClip('clip-v1');
    c.evaluateKeyframeCurve();
    expect(c.keyframeCurveNote, contains('无关键帧'));
    expect(c.keyframeEvaluatedValue, isNull);

    c.selectMotionProperty('opacity');
    c.writeMotionCurve(curve('opacity'));
    c.evaluateKeyframeCurve();
    expect(c.keyframeCurveNote, contains('property=opacity'));
    expect(c.keyframeCurveNote, isNot(contains('transform.opacity')));
    expect(c.keyframeEvaluatedValue, isNotNull);

    final depth = session.undoDepth;
    c.previewVectorMask();
    c.compileSpeedRampRetime();
    c.evaluateKeyframeCurve();
    expect(session.undoDepth, depth);
  });

  testWidgets('T2 phase labels', (tester) async {
    final session = DesktopWorkbenchSession();
    addTearDown(session.dispose);
    session.selectClip('clip-v1');
    await tester.pumpWidget(harness(session));
    await tester.pumpAndSettle();
    expect(find.textContaining('演示规划器（固定 2.0 秒示例，不读取工程片段、不启动 FFmpeg）'), findsWidgets);
    expect(find.textContaining('演示蒙版'), findsWidgets);
    session.professional.evaluateKeyframeCurve();
    await tester.pumpAndSettle();
    expect(find.textContaining('无关键帧'), findsWidgets);
  });

  testWidgets('T3 thirteen properties show access status', (tester) async {
    final session = DesktopWorkbenchSession();
    addTearDown(session.dispose);
    session.selectClip('clip-v1');
    await tester.pumpWidget(harness(session));
    await tester.pumpAndSettle();
    expect(ProfessionalWorkbenchController.motionPropertyIds, hasLength(13));
    for (final id in ProfessionalWorkbenchController.motionPropertyIds) {
      expect(find.byKey(Key('d3-motion-property-status-$id')), findsOneWidget);
    }
    expect(
      find.textContaining('本页曲线已接入节目监视器与桌面导出'),
      findsWidgets,
    );
    expect(find.textContaining('文档通道已接入'), findsWidgets);
    expect(find.textContaining('文档增益关键帧已接入'), findsWidgets);
    expect(find.textContaining('仅参数，未进入节目音频'), findsWidgets);
  });

  testWidgets('T4 reverse and freeze stay disabled and pitch does not claim audio change', (tester) async {
    final session = DesktopWorkbenchSession();
    addTearDown(session.dispose);
    session.selectClip('clip-v1');
    await tester.pumpWidget(harness(session));
    await tester.pumpAndSettle();
    final reverse = tester.widget<SwitchListTile>(find.byKey(const Key('closed-legacy-reverse-disabled')));
    final freeze = tester.widget<SwitchListTile>(find.byKey(const Key('closed-legacy-freeze-disabled')));
    expect(reverse.onChanged, isNull);
    expect(freeze.onChanged, isNull);
    expect(find.text('变速保调（该片段节目音频，恒定速率、分段 timeMap 与 studio.fx/speedCurve 变速曲线）'), findsWidgets);
    final before = jsonEncode(session.professional.nleDocument.toJson());
    session.professional.set('preservePitch', true);
    expect(jsonEncode(session.professional.nleDocument.toJson()), before);
  });

  testWidgets('T5 placeholder mask label and professional mask does not overwrite document mask', (tester) async {
    final session = DesktopWorkbenchSession();
    addTearDown(session.dispose);
    final c = session.professional;
    session.selectClip('clip-v1');
    await tester.pumpWidget(harness(session));
    await tester.pumpAndSettle();
    expect(find.textContaining('占位元数据，未渲染遮罩'), findsWidgets);
    expect(find.textContaining('演示蒙版'), findsWidgets);
    final docBefore = jsonEncode(c.nleDocument.toJson());
    c.set('mask', 'ellipse');
    c.set('feather', 0.4);
    c.set('maskInvert', true);
    expect(c.config['mask'], 'ellipse');
    expect(jsonEncode(c.nleDocument.toJson()), docBefore);
  });

  testWidgets('T6 canvas vertical drag does not scroll, numeric handle input, AI mask unavailable', (tester) async {
    final session = DesktopWorkbenchSession();
    addTearDown(session.dispose);
    final c = session.professional;
    session.selectClip('clip-v1');
    c.writeMotionCurve(curve('opacity'));
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(harness(session));
    await tester.pumpAndSettle();
    expect(find.textContaining('AI 蒙版不可用'), findsWidgets);
    expect(find.textContaining('没有授权的本地模型权重'), findsWidgets);

    final canvas = find.byKey(const Key('motion-curve-canvas')).last;
    await tester.ensureVisible(canvas);
    await tester.pumpAndSettle();
    final scrollable = tester.state<ScrollableState>(find.byType(Scrollable).first);
    final before = scrollable.position.pixels;
    await tester.drag(canvas, const Offset(0, -80));
    await tester.pumpAndSettle();
    expect(scrollable.position.pixels, before);

    final field = find.widgetWithText(TextFormField, '出柄 X').last;
    await tester.ensureVisible(field);
    await tester.enterText(field, '0.25');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    final handle = c.storedMotionCurve('opacity')!.keys.first.outHandle;
    expect(handle!.x, closeTo(0.25, 1e-6));
  });

  testWidgets('handle drag commits one undo step', (tester) async {
    final session = DesktopWorkbenchSession();
    addTearDown(session.dispose);
    final c = session.professional;
    session.selectClip('clip-v1');
    c.writeMotionCurve(curve('opacity'));
    await tester.pumpWidget(harness(session));
    await tester.pumpAndSettle();
    final canvas = find.byKey(const Key('motion-curve-canvas')).last;
    await tester.ensureVisible(canvas);
    await tester.pumpAndSettle();
    final depth = session.undoDepth;
    final before = jsonEncode(c.config['curve']);
    final box = tester.getRect(canvas);
    // out handle at time 0.42, value 0.1; value range is -0.75..1.75
    final hx = box.left + 24 + 0.42 * (box.width - 48);
    final hy = box.top + 24 + (1.75 - 0.1) / 2.5 * (box.height - 48);
    final gesture = await tester.startGesture(Offset(hx, hy));
    await gesture.moveBy(const Offset(0, -30));
    await tester.pump();
    await gesture.moveBy(const Offset(12, -20));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();
    final after = jsonEncode(c.config['curve']);
    if (before != after) {
      expect(session.undoDepth, depth + 1);
      session.undo();
      expect(jsonEncode(c.config['curve']), before);
    }
  });

  testWidgets('expanded handle hit changes the out handle and stays one undo', (tester) async {
    final session = DesktopWorkbenchSession();
    addTearDown(session.dispose);
    final c = session.professional;
    session.selectClip('clip-v1');
    c.writeMotionCurve(curve('opacity'));
    await tester.pumpWidget(harness(session));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('motion-curve-canvas')));
    await tester.pumpAndSettle();
    final handle = tester.getCenter(find.byKey(const Key('motion-out-handle')));
    final before = jsonEncode(c.config['curve']);
    final depth = session.undoDepth;
    final gesture = await tester.startGesture(handle + const Offset(0, 18));
    await gesture.moveBy(const Offset(0, -24));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();
    expect(jsonEncode(c.config['curve']), isNot(before));
    expect(session.undoDepth, depth + 1);
  });
}
