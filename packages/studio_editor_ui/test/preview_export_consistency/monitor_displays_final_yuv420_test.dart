import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/program_compositor_contract.dart';
import 'package:studio_document/program_frame_pixels.dart';
import 'package:studio_document/s1_program_compositor.dart';
import 'package:studio_editor_ui/program_compositor_monitor.dart';
import 'package:studio_editor_ui/workbench_session.dart';

/// Task 2 (revised): monitor displays final YUV420 via native preview_pixels
/// (max_long_edge=0). No new Dart display convert; no 128 shrink.
const _w = 64;
const _h = 36;

ProgramYuv420Pixels _toYuv(ProgramFramePixels rgba) {
  final w = rgba.width;
  final h = rgba.height;
  if ((w & 1) != 0 || (h & 1) != 0) {
    throw const StudioException('PROGRAM_FRAME_ODD_DIMENSION');
  }
  return ProgramYuv420Pixels(
    frame: rgba.frame,
    width: w,
    height: h,
    y: Uint8List(w * h)..fillRange(0, w * h, 16),
    u: Uint8List((w ~/ 2) * (h ~/ 2))..fillRange(0, (w ~/ 2) * (h ~/ 2), 128),
    v: Uint8List((w ~/ 2) * (h ~/ 2))..fillRange(0, (w ~/ 2) * (h ~/ 2), 128),
  );
}

void main() {
  testWidgets(
    'monitor display comes from final YUV420 via display convert maxLongEdge=0',
    (tester) async {
      tester.view.physicalSize = const Size(800, 600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      var displayCalls = 0;
      var seenMaxLongEdge = -1;
      final rgba = ProgramFramePixels(
        frame: const ProgramFrame(
          deliveryFrameIndex: 0,
          effectEvaluationId: 'monitor-yuv420-src',
        ),
        width: _w,
        height: _h,
        rgba: Uint8List(_w * _h * 4)..fillRange(0, _w * _h * 4, 40),
      );
      final compositor = S1ProgramCompositor(
        canvasWidth: _w,
        canvasHeight: _h,
        nativeFrameSource: (_) => rgba,
        rgbaToYuv420: _toYuv,
        yuv420ToDisplayRgba: (yuv, {int maxLongEdge = 0}) {
          displayCalls += 1;
          seenMaxLongEdge = maxLongEdge;
          // Distinctive display buffer (channel 200) so we know convert ran.
          final out = Uint8List(yuv.width * yuv.height * 4);
          for (var i = 0; i < out.length; i += 4) {
            out[i] = 200;
            out[i + 1] = 10;
            out[i + 2] = 10;
            out[i + 3] = 255;
          }
          return ProgramFramePixels(
            frame: yuv.frame,
            width: yuv.width,
            height: yuv.height,
            rgba: out,
          );
        },
      );
      final session = DesktopWorkbenchSession();
      addTearDown(session.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ProgramCompositorMonitor(
              session: session,
              compositor: compositor,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final state = tester.state<ProgramCompositorMonitorState>(
        find.byType(ProgramCompositorMonitor),
      );
      final display = state.debugLastDisplayPixels;
      expect(display, isNotNull);
      expect(displayCalls, greaterThanOrEqualTo(1));
      expect(seenMaxLongEdge, 0, reason: 'must call preview_pixels with max_long_edge=0');
      expect(display!.width, _w);
      expect(display.height, _h);
      expect(display.rgba[0], 200, reason: 'display must be post-YUV convert output');
      expect(display.frame.effectEvaluationId, 'monitor-yuv420-src');
    },
  );

  testWidgets(
    'monitor refuses honestly when YUV420 display convert is missing',
    (tester) async {
      tester.view.physicalSize = const Size(800, 600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final rgba = ProgramFramePixels(
        frame: const ProgramFrame(
          deliveryFrameIndex: 0,
          effectEvaluationId: 'no-display-convert',
        ),
        width: _w,
        height: _h,
        rgba: Uint8List(_w * _h * 4),
      );
      final compositor = S1ProgramCompositor(
        canvasWidth: _w,
        canvasHeight: _h,
        nativeFrameSource: (_) => rgba,
        rgbaToYuv420: _toYuv,
        // yuv420ToDisplayRgba intentionally null
      );
      final session = DesktopWorkbenchSession();
      addTearDown(session.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ProgramCompositorMonitor(
              session: session,
              compositor: compositor,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final state = tester.state<ProgramCompositorMonitorState>(
        find.byType(ProgramCompositorMonitor),
      );
      expect(state.debugLastDisplayPixels, isNull);
      final status = find.byKey(const Key('program-compositor-status'));
      expect(status, findsOneWidget);
      final text = tester.widget<Text>(status).data ?? '';
      expect(
        text.contains('S1_PROGRAM_YUV420_CONVERSION_UNAVAILABLE') ||
            text.contains('YUV420'),
        isTrue,
        reason: 'honest refuse when display convert missing',
      );
    },
  );
}
