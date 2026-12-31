// Group A #1 (Undo/Redo): inspector slider drag undo-merge tests T1-T6.
// dart:io is only used by this VM test to read the product source for redlines.
import 'dart:io';

import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_editor_ui/studio_workbench_shell.dart';
import 'package:studio_editor_ui/workbench_motion_language.dart';
import 'package:studio_editor_ui/workbench_editing_bay_theme.dart';

Future<void> pumpShell(
  WidgetTester tester,
  StudioWorkbenchController controller, {
  double width = 1440,
}) async {
  tester.view.physicalSize = Size(width, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: StudioWorkbenchShell(
          controller: controller,
          widthOverride: width,
        ),
      ),
    ),
  );
  await tester.pump();
}

Future<void> unmount(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
}

Finder sliderFinder(String key) =>
    find.descendant(of: find.byKey(Key(key)), matching: find.byType(Slider));

Slider sliderOf(WidgetTester tester, String key) =>
    tester.widget<Slider>(sliderFinder(key));

Future<void> openAudioTab(WidgetTester tester) async {
  await tester.ensureVisible(
    find.byKey(const Key('workbench-inspector-tab-audio')),
  );
  await tester.pump();
  await tester.tap(find.byKey(const Key('workbench-inspector-tab-audio')));
  await tester.pump();
}

Future<void> focusSlider(WidgetTester tester, String key) async {
  final slider = sliderOf(tester, key);
  if (slider.focusNode != null) {
    slider.focusNode!.requestFocus();
  } else {
    Focus.of(tester.element(sliderFinder(key))).requestFocus();
  }
  await tester.pump();
}

Future<void> pressKey(
  WidgetTester tester,
  LogicalKeyboardKey key, {
  bool shift = false,
}) async {
  if (shift) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
  await tester.sendKeyDownEvent(key);
  await tester.sendKeyUpEvent(key);
  if (shift) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
  await tester.pump();
}

/// Asserts the slider exposes the drag lifecycle callbacks, then invokes them.
void changeStart(WidgetTester tester, String key, double value) {
  final callback = sliderOf(tester, key).onChangeStart;
  expect(callback, isNotNull, reason: '$key exposes onChangeStart');
  callback!(value);
}

void changeEnd(WidgetTester tester, String key, double value) {
  final callback = sliderOf(tester, key).onChangeEnd;
  expect(callback, isNotNull, reason: '$key exposes onChangeEnd');
  callback!(value);
}

/// Creates one undoable edit and undoes it so a redo record exists.
void seedRedo(StudioWorkbenchController controller) {
  controller.setTransform(scale: 150);
  controller.undo();
}

class _Param {
  const _Param(
    this.key,
    this.label,
    this.dragLabel,
    this.values,
    this.read, {
    this.audio = false,
  });
  final String key;
  final String label;
  final String dragLabel;
  final List<double> values;
  final double Function(WorkbenchTransform t) read;
  final bool audio;
}

final params = <_Param>[
  _Param('workbench-param-scale', 'Scale', '调整缩放', [
    110,
    120,
    130,
  ], (t) => t.scale),
  _Param('workbench-param-rotation', 'Rotation', '调整旋转', [
    10,
    20,
    30,
  ], (t) => t.rotation),
  _Param('workbench-param-position-x', 'Position X', '调整水平位置', [
    10,
    20,
    30,
  ], (t) => t.positionX),
  _Param('workbench-param-position-y', 'Position Y', '调整垂直位置', [
    10,
    20,
    30,
  ], (t) => t.positionY),
  _Param('workbench-param-opacity', 'Opacity', '调整不透明度', [
    90,
    80,
    70,
  ], (t) => t.opacity),
  _Param(
    'workbench-param-gain',
    'Clip gain',
    '调整片段增益',
    [-3, -6, -9],
    (t) => t.gainDb,
    audio: true,
  ),
];

void main() {
  group('T1 one drag is one undo entry', () {
    for (final p in params) {
      testWidgets('T1 ${p.label} drag merges into one undo entry', (
        tester,
      ) async {
        final controller = StudioWorkbenchController();
        addTearDown(controller.dispose);
        await pumpShell(tester, controller);
        if (p.audio) await openAudioTab(tester);
        final initial = p.read(controller.transform);
        final before = controller.undoDepth;
        final redoBefore = controller.redoDepth;

        changeStart(tester, p.key, initial);
        await tester.pump();
        for (final value in p.values) {
          sliderOf(tester, p.key).onChanged!(value);
          await tester.pump();
          expect(
            p.read(controller.transform),
            value,
            reason: 'live preview keeps updating while dragging',
          );
          expect(controller.undoDepth, before);
          expect(controller.redoDepth, redoBefore);
          expect(controller.activePanelSessionLabel, p.dragLabel);
        }
        changeEnd(tester, p.key, p.values.last);
        await tester.pump();
        expect(controller.hasActivePanelSession, isFalse);
        expect(controller.undoDepth, before + 1);

        controller.undo();
        await tester.pump();
        expect(p.read(controller.transform), initial);
        controller.redo();
        await tester.pump();
        expect(p.read(controller.transform), p.values.last);

        // A second drag is a second record.
        if (p.audio && controller.inspectorTab != WorkbenchInspectorTab.audio) {
          await openAudioTab(tester);
        }
        final secondStart = p.read(controller.transform);
        final depth = controller.undoDepth;
        changeStart(tester, p.key, secondStart);
        sliderOf(tester, p.key).onChanged!(p.values.first);
        changeEnd(tester, p.key, p.values.first);
        await tester.pump();
        expect(controller.undoDepth, depth + 1);
        await unmount(tester);
      });
    }

    testWidgets('T1 real pointer drag on Scale merges into one undo entry', (
      tester,
    ) async {
      final controller = StudioWorkbenchController();
      addTearDown(controller.dispose);
      await pumpShell(tester, controller);
      final before = controller.undoDepth;
      final gesture = await tester.startGesture(
        tester.getCenter(sliderFinder('workbench-param-scale')),
      );
      await tester.pump();
      for (final dx in <double>[20, 20, 20]) {
        await gesture.moveBy(Offset(dx, 0));
        await tester.pump();
        expect(controller.undoDepth, before);
      }
      final dragged = controller.transform.scale;
      expect(dragged, greaterThan(100));
      await gesture.up();
      await tester.pump();
      expect(controller.hasActivePanelSession, isFalse);
      expect(controller.undoDepth, before + 1);
      controller.undo();
      expect(controller.transform.scale, 100);
      controller.redo();
      expect(controller.transform.scale, dragged);
      await unmount(tester);
    });
  });

  group('T2 net-zero and boundaries keep the redo stack', () {
    testWidgets('T2 net-zero interactions add no record and keep redo', (
      tester,
    ) async {
      final controller = StudioWorkbenchController();
      addTearDown(controller.dispose);
      await pumpShell(tester, controller);
      seedRedo(controller);
      await tester.pump();
      expect(controller.redoDepth, 1);
      expect(controller.transform.scale, 100);
      final before = controller.undoDepth;
      const key = 'workbench-param-scale';

      // Only start/end.
      changeStart(tester, key, 100);
      changeEnd(tester, key, 100);
      await tester.pump();
      expect(controller.hasActivePanelSession, isFalse);
      expect(controller.undoDepth, before);
      expect(controller.redoDepth, 1);

      // Writing the same value.
      changeStart(tester, key, 100);
      sliderOf(tester, key).onChanged!(100);
      changeEnd(tester, key, 100);
      await tester.pump();
      expect(controller.hasActivePanelSession, isFalse);
      expect(controller.undoDepth, before);
      expect(controller.redoDepth, 1);

      // Move away and back to the initial value.
      changeStart(tester, key, 100);
      sliderOf(tester, key).onChanged!(140);
      await tester.pump();
      expect(controller.transform.scale, 140);
      sliderOf(tester, key).onChanged!(100);
      changeEnd(tester, key, 100);
      await tester.pump();
      expect(controller.hasActivePanelSession, isFalse);
      expect(controller.transform.scale, 100);
      expect(controller.undoDepth, before);
      expect(controller.redoDepth, 1);

      // Non-finite values are ignored.
      changeStart(tester, key, 100);
      sliderOf(tester, key).onChanged!(double.nan);
      sliderOf(tester, key).onChanged!(double.infinity);
      sliderOf(tester, key).onChanged!(double.negativeInfinity);
      changeEnd(tester, key, 100);
      await tester.pump();
      expect(controller.hasActivePanelSession, isFalse);
      expect(controller.transform.scale, 100);
      expect(controller.undoDepth, before);
      expect(controller.redoDepth, 1);

      expect(controller.canRedo, isTrue);
      controller.redo();
      expect(controller.transform.scale, 150);
      await unmount(tester);
    });

    testWidgets('T2 boundary step buttons do not write or clear redo', (
      tester,
    ) async {
      final controller = StudioWorkbenchController();
      addTearDown(controller.dispose);
      await pumpShell(tester, controller);
      seedRedo(controller);
      controller.setTransform(scale: 400);
      await tester.pump();
      final before = controller.undoDepth;
      final redoBefore = controller.redoDepth;
      await tester.tap(find.byTooltip('Increase Scale'));
      await tester.pump();
      expect(controller.transform.scale, 400);
      expect(controller.undoDepth, before);
      expect(controller.redoDepth, redoBefore);

      controller.setTransform(scale: 10);
      await tester.pump();
      final before2 = controller.undoDepth;
      final redoBefore2 = controller.redoDepth;
      await tester.tap(find.byTooltip('Decrease Scale'));
      await tester.pump();
      expect(controller.transform.scale, 10);
      expect(controller.undoDepth, before2);
      expect(controller.redoDepth, redoBefore2);

      // A non-boundary step is exactly one record.
      await tester.tap(find.byTooltip('Increase Scale'));
      await tester.pump();
      expect(controller.transform.scale, 11);
      expect(controller.undoDepth, before2 + 1);
      expect(controller.hasActivePanelSession, isFalse);
      controller.undo();
      expect(controller.transform.scale, 10);
      await unmount(tester);
    });
  });

  group('T3 cancel paths', () {
    testWidgets('T3 Esc during drag rolls back and keeps redo', (tester) async {
      final controller = StudioWorkbenchController();
      addTearDown(controller.dispose);
      await pumpShell(tester, controller);
      seedRedo(controller);
      await tester.pump();
      final before = controller.undoDepth;
      const key = 'workbench-param-scale';
      changeStart(tester, key, 100);
      await tester.pump();
      sliderOf(tester, key).onChanged!(130);
      await tester.pump();
      expect(controller.transform.scale, 130);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(controller.transform.scale, 100);
      expect(controller.hasActivePanelSession, isFalse);
      expect(controller.undoDepth, before);
      expect(controller.redoDepth, 1);

      // Later callbacks of the same gesture are ignored.
      sliderOf(tester, key).onChanged!(160);
      await tester.pump();
      expect(controller.transform.scale, 100);
      changeEnd(tester, key, 160);
      await tester.pump();
      expect(controller.transform.scale, 100);
      expect(controller.hasActivePanelSession, isFalse);
      expect(controller.undoDepth, before);
      expect(controller.redoDepth, 1);
      expect(find.textContaining('已取消调整缩放'), findsOneWidget);
      await unmount(tester);
    });

    testWidgets('T3 pointer cancel closes the session with at most one entry', (
      tester,
    ) async {
      final controller = StudioWorkbenchController();
      addTearDown(controller.dispose);
      await pumpShell(tester, controller);
      final before = controller.undoDepth;
      final gesture = await tester.startGesture(
        tester.getCenter(sliderFinder('workbench-param-scale')),
      );
      await tester.pump();
      await gesture.moveBy(const Offset(30, 0));
      await tester.pump();
      await gesture.moveBy(const Offset(30, 0));
      await tester.pump();
      final dragged = controller.transform.scale;
      expect(dragged, greaterThan(100));
      await gesture.cancel();
      await tester.pump();
      expect(controller.hasActivePanelSession, isFalse);
      expect(controller.undoDepth, lessThanOrEqualTo(before + 1));
      expect(controller.undoDepth, before + 1);
      controller.undo();
      expect(controller.transform.scale, 100);
      expect(controller.canUndo, isFalse);
      controller.redo();
      expect(controller.transform.scale, dragged);
      await unmount(tester);
    });

    testWidgets('T3 Esc without interaction changes nothing', (tester) async {
      final controller = StudioWorkbenchController();
      addTearDown(controller.dispose);
      await pumpShell(tester, controller);
      final before = controller.undoDepth;
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(controller.transform.scale, 100);
      expect(controller.undoDepth, before);
      expect(controller.hasActivePanelSession, isFalse);
      // Slider callbacks without a start still behave as one discrete step.
      sliderOf(tester, 'workbench-param-scale').onChanged!(120);
      await tester.pump();
      expect(controller.transform.scale, 120);
      expect(controller.undoDepth, before + 1);
      expect(controller.hasActivePanelSession, isFalse);
      await unmount(tester);
    });
  });

  group('T4 lifecycle and concurrency', () {
    testWidgets('T4 switching inspector tab closes the drag as one entry', (
      tester,
    ) async {
      final controller = StudioWorkbenchController();
      addTearDown(controller.dispose);
      await pumpShell(tester, controller);
      final before = controller.undoDepth;
      changeStart(tester, 'workbench-param-scale', 100);
      sliderOf(tester, 'workbench-param-scale').onChanged!(125);
      await tester.pump();
      await openAudioTab(tester);
      expect(controller.hasActivePanelSession, isFalse);
      expect(controller.undoDepth, before + 1);
      expect(controller.transform.scale, 125);
      expect(tester.takeException(), isNull);
      controller.undo();
      expect(controller.transform.scale, 100);
      await unmount(tester);
    });

    testWidgets(
      'T4 unmounting the shell closes the drag on a live controller',
      (tester) async {
        final controller = StudioWorkbenchController();
        addTearDown(controller.dispose);
        await pumpShell(tester, controller);
        final before = controller.undoDepth;
        changeStart(tester, 'workbench-param-scale', 100);
        sliderOf(tester, 'workbench-param-scale').onChanged!(125);
        sliderOf(tester, 'workbench-param-scale').onChanged!(135);
        await tester.pump();
        await unmount(tester);
        await tester.pump();
        expect(tester.takeException(), isNull);
        expect(controller.hasActivePanelSession, isFalse);
        expect(controller.undoDepth, before + 1);
        controller.undo();
        expect(controller.transform.scale, 100);
      },
    );

    testWidgets('T4 replacing the controller closes only the old transaction', (
      tester,
    ) async {
      final oldController = StudioWorkbenchController();
      final newController = StudioWorkbenchController();
      addTearDown(() async {
        await unmount(tester);
        oldController.dispose();
        newController.dispose();
      });
      // StudioWorkbenchShell keeps its initial controller, so swap the
      // controller on WorkbenchInspector directly to exercise didUpdateWidget.
      Future<void> pumpInspector(StudioWorkbenchController c) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: ListenableBuilder(
                listenable: c,
                builder: (context, _) => WorkbenchInspector(controller: c),
              ),
            ),
          ),
        );
        await tester.pump();
      }

      await pumpInspector(oldController);
      final state = tester.state(
        find.byKey(const Key('workbench-param-scale')),
      );
      final before = oldController.undoDepth;
      changeStart(tester, 'workbench-param-scale', 100);
      sliderOf(tester, 'workbench-param-scale').onChanged!(125);
      await tester.pump();
      await pumpInspector(newController);
      expect(
        tester.state(find.byKey(const Key('workbench-param-scale'))),
        same(state),
      );
      expect(tester.takeException(), isNull);
      expect(oldController.hasActivePanelSession, isFalse);
      expect(oldController.undoDepth, before + 1);
      expect(oldController.transform.scale, 125);
      expect(newController.hasActivePanelSession, isFalse);
      expect(newController.transform.scale, 100);
      expect(newController.undoDepth, 0);

      // The same gesture must not write into the new controller.
      sliderOf(tester, 'workbench-param-scale').onChanged!(140);
      changeEnd(tester, 'workbench-param-scale', 140);
      await tester.pump();
      expect(newController.transform.scale, 100);
      expect(newController.undoDepth, 0);

      oldController.undo();
      expect(oldController.transform.scale, 100);

      // A net-zero drag on the new controller is cancelled when it is swapped.
      changeStart(tester, 'workbench-param-scale', 100);
      sliderOf(tester, 'workbench-param-scale').onChanged!(150);
      sliderOf(tester, 'workbench-param-scale').onChanged!(100);
      await tester.pump();
      await pumpInspector(oldController);
      expect(newController.hasActivePanelSession, isFalse);
      expect(newController.undoDepth, 0);
      expect(tester.takeException(), isNull);
      await unmount(tester);
    });

    testWidgets('T4 an outer panel session is borrowed, never closed', (
      tester,
    ) async {
      final controller = StudioWorkbenchController();
      addTearDown(controller.dispose);
      await pumpShell(tester, controller);
      controller.beginPanelSession(label: '外层面板');
      await tester.pump();
      final before = controller.undoDepth;
      const key = 'workbench-param-scale';
      changeStart(tester, key, 100);
      sliderOf(tester, key).onChanged!(120);
      sliderOf(tester, key).onChanged!(130);
      changeEnd(tester, key, 130);
      await tester.pump();
      expect(controller.hasActivePanelSession, isTrue);
      expect(controller.activePanelSessionLabel, '外层面板');
      expect(controller.undoDepth, before);
      expect(controller.transform.scale, 130);
      expect(controller.applyPanelSession(), isTrue);
      expect(controller.undoDepth, before + 1);
      controller.undo();
      expect(controller.transform.scale, 100);
      await unmount(tester);
    });

    testWidgets('T4 a second interleaved slider does not write', (
      tester,
    ) async {
      final controller = StudioWorkbenchController();
      addTearDown(controller.dispose);
      await pumpShell(tester, controller);
      final before = controller.undoDepth;
      changeStart(tester, 'workbench-param-scale', 100);
      sliderOf(tester, 'workbench-param-scale').onChanged!(120);
      await tester.pump();
      changeStart(tester, 'workbench-param-rotation', 0);
      sliderOf(tester, 'workbench-param-rotation').onChanged!(45);
      changeEnd(tester, 'workbench-param-rotation', 45);
      await tester.pump();
      expect(controller.transform.rotation, 0);
      sliderOf(tester, 'workbench-param-scale').onChanged!(130);
      changeEnd(tester, 'workbench-param-scale', 130);
      await tester.pump();
      expect(controller.hasActivePanelSession, isFalse);
      expect(controller.undoDepth, before + 1);
      expect(controller.transform.scale, 130);
      controller.undo();
      expect(controller.transform.scale, 100);
      expect(controller.transform.rotation, 0);
      await unmount(tester);
    });

    testWidgets('T4 external selectClip during drag is not rolled back', (
      tester,
    ) async {
      final controller = StudioWorkbenchController();
      addTearDown(controller.dispose);
      await pumpShell(tester, controller);
      expect(controller.selectedClipId, 'clip-v1-a');
      changeStart(tester, 'workbench-param-scale', 100);
      sliderOf(tester, 'workbench-param-scale').onChanged!(120);
      await tester.pump();
      controller.selectClip('clip-v1-b');
      await tester.pump();
      expect(controller.selectedClipId, 'clip-v1-b');
      sliderOf(tester, 'workbench-param-scale').onChanged!(140);
      changeEnd(tester, 'workbench-param-scale', 140);
      await tester.pump();
      expect(controller.hasActivePanelSession, isFalse);
      expect(controller.selectedClipId, 'clip-v1-b');
      expect(controller.transform.scale, 120);
      await unmount(tester);
    });
  });

  group('T5 keyboard, buttons and semantics', () {
    testWidgets('T5 arrow keys step by step and Shift steps by 10', (
      tester,
    ) async {
      final controller = StudioWorkbenchController();
      addTearDown(controller.dispose);
      await pumpShell(tester, controller);
      final frame = controller.playheadFrame;
      final before = controller.undoDepth;
      await focusSlider(tester, 'workbench-param-scale');
      await pressKey(tester, LogicalKeyboardKey.arrowRight);
      expect(controller.transform.scale, 101);
      expect(controller.undoDepth, before + 1);
      expect(controller.playheadFrame, frame);
      expect(controller.hasActivePanelSession, isFalse);
      await pressKey(tester, LogicalKeyboardKey.arrowRight, shift: true);
      expect(controller.transform.scale, 111);
      expect(controller.undoDepth, before + 2);
      expect(controller.playheadFrame, frame);
      await pressKey(tester, LogicalKeyboardKey.arrowLeft);
      expect(controller.transform.scale, 110);
      expect(controller.playheadFrame, frame);
      controller.undo();
      expect(controller.transform.scale, 111);
      await unmount(tester);
    });

    testWidgets('T5 key repeat merges into one undo entry', (tester) async {
      final controller = StudioWorkbenchController();
      addTearDown(controller.dispose);
      await pumpShell(tester, controller);
      final before = controller.undoDepth;
      await focusSlider(tester, 'workbench-param-scale');
      await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowUp);
      await tester.pump();
      expect(controller.transform.scale, 101);
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.arrowUp);
      await tester.pump();
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.arrowUp);
      await tester.pump();
      expect(controller.transform.scale, 103);
      expect(controller.undoDepth, before);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowUp);
      await tester.pump();
      expect(controller.undoDepth, before + 1);
      expect(controller.hasActivePanelSession, isFalse);
      controller.undo();
      expect(controller.transform.scale, 100);
      await unmount(tester);
    });

    testWidgets('T5 arrows outside the slider keep stepping frames', (
      tester,
    ) async {
      final controller = StudioWorkbenchController();
      addTearDown(controller.dispose);
      await pumpShell(tester, controller);
      final frame = controller.playheadFrame;
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(controller.playheadFrame, frame + 1);
      expect(controller.transform.scale, 100);
      await unmount(tester);
    });

    testWidgets('T5 clip gain steps by 0.5 dB and exposes Chinese semantics', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final controller = StudioWorkbenchController();
      addTearDown(controller.dispose);
      await pumpShell(tester, controller);
      await openAudioTab(tester);
      final before = controller.undoDepth;
      await focusSlider(tester, 'workbench-param-gain');
      await pressKey(tester, LogicalKeyboardKey.arrowRight);
      expect(controller.transform.gainDb, 0.5);
      expect(controller.undoDepth, before + 1);

      final semanticFinder = find.descendant(
        of: find.byKey(const Key('workbench-param-gain')),
        matching: find.bySemanticsLabel('片段增益'),
      );
      expect(semanticFinder, findsOneWidget);
      final node = tester.getSemantics(semanticFinder);
      final data = node.getSemanticsData();
      expect(data.label, contains('片段增益'));
      expect(data.value, contains('0.5'));
      expect(data.flagsCollection.isSlider, isTrue);
      expect(data.hasAction(SemanticsAction.increase), isTrue);
      expect(data.hasAction(SemanticsAction.decrease), isTrue);

      node.owner!.performAction(node.id, SemanticsAction.increase);
      await tester.pump();
      expect(controller.transform.gainDb, 1.0);
      expect(controller.undoDepth, before + 2);
      node.owner!.performAction(node.id, SemanticsAction.decrease);
      await tester.pump();
      expect(controller.transform.gainDb, 0.5);
      expect(controller.undoDepth, before + 3);
      expect(controller.hasActivePanelSession, isFalse);
      semantics.dispose();
      await unmount(tester);
    });
  });

  group('T6 layout, compatibility and redlines', () {
    for (final width in <double>[320, 1440]) {
      testWidgets(
        'T6 ${width.toInt()}dp layout keeps 48dp targets and tokens',
        (tester) async {
          final controller = StudioWorkbenchController();
          addTearDown(controller.dispose);
          await pumpShell(tester, controller, width: width);
          expect(tester.takeException(), isNull);
          if (width < 1440) {
            controller.setNarrowZone(WorkbenchShellZone.inspector);
            await tester.pump();
            expect(tester.takeException(), isNull);
          }
          final scale = find.byKey(const Key('workbench-param-scale'));
          expect(scale, findsOneWidget);
          final slider = sliderOf(tester, 'workbench-param-scale');
          expect(slider.activeColor, const Color(EditingBayTokens.accent));
          expect(slider.inactiveColor, const Color(EditingBayTokens.hairline));
          final sliderSize = tester.getSize(
            sliderFinder('workbench-param-scale'),
          );
          expect(sliderSize.height, greaterThanOrEqualTo(48));
          for (final tooltip in <String>['Increase Scale', 'Decrease Scale']) {
            final button = find.ancestor(
              of: find.byTooltip(tooltip),
              matching: find.byType(ConstrainedBox),
            );
            final size = tester.getSize(button.first);
            expect(size.width, greaterThanOrEqualTo(48));
            expect(size.height, greaterThanOrEqualTo(48));
          }
          final keyframe = find.byKey(
            const Key('workbench-keyframe-transform2d'),
          );
          expect(keyframe, findsWidgets);
          final kfSize = tester.getSize(keyframe.first);
          expect(kfSize.width, greaterThanOrEqualTo(48));
          expect(kfSize.height, greaterThanOrEqualTo(48));
          expect(find.text('拖动或使用方向键调整缩放'), findsOneWidget);
          expect(find.byType(AlertDialog), findsNothing);
          expect(find.byType(Dialog), findsNothing);
          await unmount(tester);
        },
      );
    }

    testWidgets('T6 standalone slider without controller forwards directly', (
      tester,
    ) async {
      final values = <double>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: WorkbenchSteppedSlider(
              key: const Key('standalone'),
              label: 'Scale',
              value: 100,
              min: 10,
              max: 400,
              step: 1,
              suffix: '%',
              onChanged: values.add,
            ),
          ),
        ),
      );
      final slider = tester.widget<Slider>(
        find.descendant(
          of: find.byKey(const Key('standalone')),
          matching: find.byType(Slider),
        ),
      );
      expect(slider.onChangeStart, isNull);
      expect(slider.onChangeEnd, isNull);
      slider.onChanged!(123);
      await tester.tap(find.byTooltip('Increase Scale'));
      await tester.pump();
      expect(values, <double>[123, 101]);
      expect(find.textContaining('拖动或使用方向键'), findsNothing);
      await unmount(tester);
    });

    testWidgets('T6 keyframe toggle and color preview stay unchanged', (
      tester,
    ) async {
      final controller = StudioWorkbenchController();
      addTearDown(controller.dispose);
      await pumpShell(tester, controller);
      final had = controller.clipHasChannel(
        AdmittedKeyframeChannel.transform2d,
      );
      await tester.tap(
        find.descendant(
          of: find.byKey(const Key('workbench-param-scale')),
          matching: find.byKey(const Key('workbench-keyframe-transform2d')),
        ),
      );
      await tester.pump();
      expect(
        controller.clipHasChannel(AdmittedKeyframeChannel.transform2d),
        !had,
      );

      await tester.ensureVisible(
        find.byKey(const Key('workbench-inspector-tab-color')),
      );
      await tester.pump();
      await tester.tap(find.byKey(const Key('workbench-inspector-tab-color')));
      await tester.pump();
      final before = controller.undoDepth;
      final filter = tester.widget<Slider>(
        find.byKey(const Key('live-filter-strength')),
      );
      expect(filter.onChangeStart, isNull);
      filter.onChanged!(0.4);
      filter.onChanged!(0.6);
      await tester.pump();
      expect(controller.filterStrength, 0.6);
      expect(controller.undoDepth, before);
      expect(controller.hasActivePanelSession, isFalse);
      await unmount(tester);
    });

    test('T6 product source respects UI redlines', () {
      final source = File('lib/studio_workbench_inspector.dart')
          .readAsStringSync();
      for (final library in <String>[
        'dart:io',
        'dart:html',
        'dart:ffi',
        'dart:isolate',
        'package:flutter/material.dart',
      ]) {
        final directive = RegExp(
          r"""(?:import|export)\s+['"]""" +
              RegExp.escape(library) +
              r"""['"]""",
        );
        expect(directive.hasMatch(source), isFalse, reason: library);
      }
      for (final banned in <String>[
        'showDialog',
        'AlertDialog',
        'SimpleDialog',
        'showModalBottomSheet',
        'DateTime.now',
        'Timer(',
        'Color(0x',
      ]) {
        expect(source.contains(banned), isFalse, reason: banned);
      }
      expect(
        RegExp(r"""import\s+['"]package:material_ui/material_ui\.dart['"]""")
            .hasMatch(source),
        isTrue,
      );
      expect(source.contains('transactionController'), isTrue);
      expect('transactionController: controller'.allMatches(source).length, 6);
    });
  });
}
