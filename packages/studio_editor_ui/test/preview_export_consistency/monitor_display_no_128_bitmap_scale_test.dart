import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_document/program_compositor_contract.dart';
import 'package:studio_document/program_frame_pixels.dart';
import 'package:studio_document/s1_program_compositor.dart';
import 'package:studio_editor_ui/program_compositor_monitor.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import '../support/fake_program_yuv420.dart';

/// User t536u: 「128太小了吧」. Design v6 §3.4 / §6.4 S1: preview display is a
/// post-compose proportional shrink, dropping the 128 product limit.
/// The product monitor must show the compositor's own program frame and let
/// layout fit it proportionally into the monitor panel.
const _frameW = 640;
const _frameH = 360;
const _panelW = 600.0;
const _panelH = 220.0;

Future<ProgramCompositorMonitorState> _pump(
  WidgetTester tester, {
  double panelWidth = _panelW,
}) async {
  tester.view.physicalSize = const Size(1600, 1100);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final full = ProgramFramePixels(
    frame: const ProgramFrame(
      deliveryFrameIndex: 0,
      effectEvaluationId: 'monitor-no-128-0',
    ),
    width: _frameW,
    height: _frameH,
    rgba: Uint8List.fromList(
      List<int>.generate(_frameW * _frameH * 4, (i) => i & 0xff),
    ),
  );
  final compositor = S1ProgramCompositor(
    canvasWidth: _frameW,
    canvasHeight: _frameH,
    nativeFrameSource: (_) => full,
      rgbaToYuv420: fakeProgramRgbaToYuv420,
      yuv420ToDisplayRgba: fakeProgramYuv420ToDisplay,
    );
  final session = DesktopWorkbenchSession();
  addTearDown(session.dispose);

  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: panelWidth,
            child: ProgramCompositorMonitor(
              session: session,
              compositor: compositor,
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  final state = tester.state<ProgramCompositorMonitorState>(
    find.byType(ProgramCompositorMonitor),
  );
  expect(state.debugLastDisplayPixels, isNotNull);
  return state;
}

/// Painted rect of [finder]'s box after ancestor transforms (FittedBox scale).
Rect _paintedRect(WidgetTester tester, Finder finder) {
  final box = tester.renderObject<RenderBox>(finder);
  final transform = box.getTransformTo(null);
  return MatrixUtils.transformRect(transform, Offset.zero & box.size);
}

void main() {
  testWidgets(
    'product monitor default keeps compositor program frame size (no 128 bitmap shrink)',
    (tester) async {
      final state = await _pump(tester);
      final display = state.debugLastDisplayPixels!;
      expect(display.frame.effectEvaluationId, 'monitor-no-128-0');
      expect(display.width, _frameW);
      expect(display.height, _frameH);
    },
  );

  testWidgets(
    'display widget fits composed frame proportionally into monitor panel',
    (tester) async {
      await _pump(tester);

      final panel = tester.getRect(
        find.byKey(const Key('program-compositor-frame')),
      );
      expect(panel.width, closeTo(_panelW, 0.01));
      expect(panel.height, closeTo(_panelH, 0.01));

      final fitted = find.byType(FittedBox);
      expect(
        find.descendant(
          of: find.byType(ProgramCompositorMonitor),
          matching: fitted,
        ),
        findsOneWidget,
      );
      final fittedBox = tester.widget<FittedBox>(fitted);
      expect(fittedBox.fit, BoxFit.contain);

      // The FittedBox child is laid out at the program frame's own pixel
      // size; layout (not a bitmap resample) does the fitting.
      final child = find.descendant(of: fitted, matching: find.byType(SizedBox));
      expect(child, findsOneWidget);
      expect(tester.getSize(child), const Size(_frameW * 1.0, _frameH * 1.0));

      final painted = _paintedRect(tester, child);
      // 600x220 panel, 16:9 frame: height-limited → 391.11 x 220.
      const expectedScale = _panelH / _frameH;
      expect(painted.width, closeTo(_frameW * expectedScale, 0.5));
      expect(painted.height, closeTo(_panelH, 0.5));
      expect(painted.width / painted.height, closeTo(_frameW / _frameH, 0.01));
      // Centered in the panel.
      expect(painted.center.dx, closeTo(panel.center.dx, 0.5));
      expect(painted.center.dy, closeTo(panel.center.dy, 0.5));
      // Larger than the old long-edge-128 display.
      expect(painted.width, greaterThan(128));
    },
  );

  testWidgets(
    'narrow panel: image is width-limited and keeps aspect ratio',
    (tester) async {
      await _pump(tester, panelWidth: 240);
      final panel = tester.getRect(
        find.byKey(const Key('program-compositor-frame')),
      );
      final painted = _paintedRect(tester, find.descendant(of: find.byType(FittedBox), matching: find.byType(SizedBox)));
      expect(painted.width, closeTo(240, 0.5));
      expect(painted.height, closeTo(240 * _frameH / _frameW, 0.5));
      expect(painted.center.dy, closeTo(panel.center.dy, 0.5));
      expect(tester.takeException(), isNull);
    },
  );
}
