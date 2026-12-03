import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_motion_fx/studio_motion_fx.dart';
import 'package:studio_editor_ui/bezier_curve_editor_card.dart';
import 'package:studio_editor_ui/motion_fx_inspector_panel.dart';

KeyframeTrack initialTrack() => KeyframeTrack(
  property: 'position.x',
  keys: [
    BezierKeyframe(
      time: 0,
      value: 0,
      interpolation: KeyframeInterpolation.bezier,
      preset: EasingPreset.easeInOut,
    ),
    BezierKeyframe(time: 2, value: 1),
  ],
);
Widget harness(Widget child) => MaterialApp(
  theme: ThemeData(splashFactory: NoSplash.splashFactory),
  home: Scaffold(body: SingleChildScrollView(child: child)),
);
Finder field(String label) => find.byWidgetPredicate(
  (w) =>
      w is TextFormField &&
      w.key is ValueKey<String> &&
      (w.key! as ValueKey<String>).value.startsWith('$label:'),
);
void main() {
  testWidgets('cancelled handle drag writes no callback or undo command', (
    tester,
  ) async {
    final commits = <KeyframeTrack>[];
    await tester.pumpWidget(
      harness(
        BezierCurveEditorCard(track: initialTrack(), onChanged: commits.add),
      ),
    );
    final gesture = await tester.startGesture(
      tester.getCenter(find.byKey(const Key('motion-out-handle'))),
    );
    await gesture.moveBy(const Offset(20, -15));
    await tester.pump();
    await gesture.cancel();
    await tester.pump();
    expect(commits, isEmpty);
    expect(
      tester.widget<IconButton>(find.byKey(const Key('motion-undo'))).onPressed,
      isNull,
    );
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'compact reduced-motion surface keeps host theme and avoids overflow',
    (tester) async {
      tester.view.physicalSize = const Size(340, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        harness(
          MediaQuery(
            data: const MediaQueryData(
              disableAnimations: true,
              highContrast: true,
            ),
            child: BezierCurveEditorCard(track: initialTrack()),
          ),
        ),
      );
      final canvas = find.byKey(const Key('motion-curve-canvas'));
      final painter =
          tester.widget<CustomPaint>(canvas).painter! as MotionCurvePainter;
      expect(
        painter.color,
        Theme.of(tester.element(canvas)).colorScheme.primary,
      );
      expect(find.byKey(const Key('motion-node-1')), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('preset, speed/value graph and exact undo/redo snapshots', (
    tester,
  ) async {
    final commits = <KeyframeTrack>[], original = initialTrack();
    await tester.pumpWidget(
      harness(BezierCurveEditorCard(track: original, onChanged: commits.add)),
    );
    expect(find.byKey(const Key('motion-node-0')), findsOneWidget);
    expect(find.byKey(const Key('motion-in-handle')), findsOneWidget);
    await tester.tap(find.byKey(const Key('motion-easing-preset')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('overshoot').last);
    await tester.pumpAndSettle();
    expect(commits, hasLength(1));
    expect(commits.last.keys.first.preset, EasingPreset.overshoot);
    final edited = jsonEncode(commits.last.toJson());
    await tester.tap(find.byKey(const Key('motion-undo')));
    await tester.pump();
    expect(commits.last.toJson(), original.toJson());
    await tester.tap(find.byKey(const Key('motion-redo')));
    await tester.pump();
    expect(jsonEncode(commits.last.toJson()), edited);
    await tester.tap(find.byKey(const Key('motion-speed-toggle')));
    await tester.pump();
    expect(
      tester
          .widget<CustomPaint>(find.byKey(const Key('motion-curve-canvas')))
          .painter,
      isA<MotionCurvePainter>().having((p) => p.speed, 'speed view', true),
    );
    expect(find.byKey(const Key('motion-node-0')), findsNothing);
    await tester.tap(find.byKey(const Key('motion-speed-toggle')));
    await tester.pump();
    expect(find.byKey(const Key('motion-node-0')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  for (final incoming in [false, true]) {
    testWidgets(
      '${incoming ? "in" : "out"} handle gesture previews then commits once, reversible',
      (tester) async {
        final commits = <KeyframeTrack>[], original = initialTrack();
        await tester.pumpWidget(
          harness(
            BezierCurveEditorCard(track: original, onChanged: commits.add),
          ),
        );
        final target = find.byKey(
          Key(incoming ? 'motion-in-handle' : 'motion-out-handle'),
        );
        final gesture = await tester.startGesture(tester.getCenter(target));
        await gesture.moveBy(Offset(incoming ? -20 : 20, incoming ? 15 : -15));
        await tester.pump();
        expect(commits, isEmpty, reason: 'No history command while dragging');
        await gesture.up();
        await tester.pump();
        expect(commits, hasLength(1));
        if (incoming) {
          expect(commits.last.keys.last.inHandle!.x, lessThan(.58));
        } else {
          expect(commits.last.keys.first.outHandle!.x, greaterThan(.42));
        }
        final changed = commits.last.toJson();
        await tester.tap(find.byKey(const Key('motion-undo')));
        await tester.pump();
        expect(commits.last.toJson(), original.toJson());
        await tester.tap(find.byKey(const Key('motion-redo')));
        await tester.pump();
        expect(commits.last.toJson(), changed);
        expect(tester.takeException(), isNull);
      },
    );
  }
  testWidgets('node dragging changes value/time with one undoable command', (
    tester,
  ) async {
    final original = initialTrack(), commits = <KeyframeTrack>[];
    await tester.pumpWidget(
      harness(BezierCurveEditorCard(track: original, onChanged: commits.add)),
    );
    await tester.drag(
      find.byKey(const Key('motion-node-1')),
      const Offset(-45, -20),
    );
    await tester.pump();
    expect(commits, hasLength(1));
    expect(commits.last.keys.last.time, lessThan(2));
    expect(commits.last.keys.last.value, greaterThan(1));
    await tester.tap(find.byKey(const Key('motion-undo')));
    await tester.pump();
    expect(commits.last.toJson(), original.toJson());
  });
  testWidgets(
    'numeric keyboard alternatives edit handles and reject invalid time/handle',
    (tester) async {
      final commits = <KeyframeTrack>[];
      await tester.pumpWidget(
        harness(
          BezierCurveEditorCard(track: initialTrack(), onChanged: commits.add),
        ),
      );
      await tester.enterText(field('出柄 X'), '.25');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(commits.last.keys.first.outHandle!.x, .25);
      final last = commits.last.toJson(), count = commits.length;
      await tester.enterText(field('入柄 X'), '2');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(find.textContaining('数值越界'), findsOneWidget);
      expect(commits, hasLength(count));
      expect(commits.last.toJson(), last);
      await tester.enterText(field('节点时间'), '3');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(commits, hasLength(count));
      await tester.enterText(field('节点数值'), '.3');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(commits.last.keys.first.value, .3);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'hold interpolation and external track replacement remain supported',
    (tester) async {
      final commits = <KeyframeTrack>[];
      await tester.pumpWidget(
        harness(
          BezierCurveEditorCard(track: initialTrack(), onChanged: commits.add),
        ),
      );
      await tester.tap(find.byKey(const Key('motion-interpolation')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('hold').last);
      await tester.pumpAndSettle();
      expect(commits.last.keys.first.interpolation, KeyframeInterpolation.hold);
      final replacement = KeyframeTrack(
        property: 'opacity',
        keys: [BezierKeyframe(time: 0, value: .5)],
      );
      await tester.pumpWidget(
        harness(
          BezierCurveEditorCard(track: replacement, onChanged: commits.add),
        ),
      );
      await tester.pump();
      expect(find.textContaining('opacity'), findsOneWidget);
      expect(find.byKey(const Key('motion-in-handle')), findsNothing);
      expect(
        tester
            .widget<IconButton>(find.byKey(const Key('motion-undo')))
            .onPressed,
        isNull,
      );
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'independent inspector summarizes speed, mask and scoped layers honestly',
    (tester) async {
      final ramp = SpeedRampCurve.preset(
        SpeedRampPreset.heroTime,
        sourceDuration: 2,
        reverse: true,
        preservePitch: true,
      );
      final masks = MaskStack([
        MaskStackEntry(ShapeMask(id: 'm', shape: MaskShape.star)),
      ]);
      await tester.pumpWidget(
        harness(
          MotionFxInspectorPanel(
            speedRamp: ramp,
            masks: masks,
            playhead: 1,
            layers: [
              AdjustmentLayerClip(
                id: 'grade',
                start: 0,
                end: 2,
                trackIndex: 2,
                effects: [AdjustmentEffect(id: 'color')],
                masks: masks,
              ),
            ],
          ),
        ),
      );
      expect(find.textContaining('倒放'), findsOneWidget);
      expect(find.textContaining('需音频处理后端'), findsOneWidget);
      expect(find.textContaining('star'), findsOneWidget);
      expect(find.textContaining('grade: color'), findsOneWidget);
      expect(find.textContaining('待蒙版采样'), findsOneWidget);
      expect(find.textContaining('未执行实时光流'), findsOneWidget);
      expect(find.textContaining('尚未连接实时 GPU'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
