import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/program_compositor_contract.dart';
import 'package:studio_document/program_frame_pixels.dart';
import 'package:studio_document/s1_program_compositor.dart';
import 'package:studio_document/studio_document.dart' as doc;
import 'package:studio_editor_ui/professional_nle_adapter.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_interchange/studio_interchange.dart';
import '../support/fake_program_yuv420.dart';

final class _LocalEncodeOk implements RenderJobExecutor {
  @override
  String get capabilityNote => 'test local encode ok';

  @override
  bool get supportsLocalEncode => true;

  @override
  Future<RenderExecutionResult> execute(RenderExecutionRequest request) async {
    throw StateError('S1 path must not fall through to trim/concat executor');
  }

  @override
  Future<void> cancel(String jobId) async {}
}

void main() {
  test(
    'S1 export frameCount follows NLE sequence duration, not 10s session pad',
    () async {
      final root = Directory.systemTemp.createTempSync('s1-fc-');
      addTearDown(() {
        try {
          root.deleteSync(recursive: true);
        } catch (_) {}
      });

      final session = DesktopWorkbenchSession();
      addTearDown(session.dispose);
      session.professional.renderOutputDirectory = root.path;
      session.professional.renderExecutor = _LocalEncodeOk();
      session.professional.sequenceFrameRate = FrameRate.fps30;

      // Drop demo clips so NLE sequence duration is only the short insert.
      session.selectAll();
      session.deleteSelected();

      // Short clip: 3 frames at 30fps = 100000 us. Session timelineDurationUs
      // pads to ≥10s, which would request ~301 delivery frames.
      session.insertClip(
        label: 'short',
        assetId: 'asset-1',
        trackId: 'V1',
        durationUs: 100000,
      );
      expect(session.timelineDurationUs, greaterThanOrEqualTo(10 * 1000000));

      final nle = session.professional.nleDocument;
      final seq = nle.toJson()['sequences'][0] as Map;
      final dur = doc.Q.fromJson(
        Map<String, dynamic>.from(seq['duration'] as Map),
      );
      final fps = doc.FrameRate(30, 1);
      final sequenceFrames =
          fps.frameIndex(dur, doc.Rounding.tiesToEven).toInt();
      expect(sequenceFrames, 3);

      final paddedFrameUs = (1000000 * 1) ~/ 30;
      final paddedCount =
          (session.timelineDurationUs + paddedFrameUs - 1) ~/ paddedFrameUs;
      expect(paddedCount, greaterThan(sequenceFrames));

      var maxIndexSeen = -1;
      session.professional.programCompositor = S1ProgramCompositor(
        canvasWidth: 16,
        canvasHeight: 8,
        nativeFrameSource: (input) {
          maxIndexSeen = input.deliveryFrameIndex > maxIndexSeen
              ? input.deliveryFrameIndex
              : maxIndexSeen;
          if (input.deliveryFrameIndex < 0 ||
              input.deliveryFrameIndex >= sequenceFrames) {
            throw const StudioException('S1_DELIVERY_FRAME_OUT_OF_RANGE');
          }
          final rgba = Uint8List(16 * 8 * 4);
          for (var i = 3; i < rgba.length; i += 4) {
            rgba[i] = 255;
          }
          return ProgramFramePixels(
            frame: ProgramFrame(
              deliveryFrameIndex: input.deliveryFrameIndex,
              effectEvaluationId: 'fc-${input.deliveryFrameIndex}',
            ),
            width: 16,
            height: 8,
            rgba: rgba,
          );
        },
      rgbaToYuv420: fakeProgramRgbaToYuv420,
      yuv420ToDisplayRgba: fakeProgramYuv420ToDisplay,
    );

      final id = session.professional.enqueue(ExportPreset.h264);
      await session.professional.runQueuedJob(id);
      final result = session.professional.jobResults[id];
      expect(
        result,
        isNotNull,
        reason:
            'export must not fail S1_DELIVERY_FRAME_OUT_OF_RANGE from 10s pad. '
            'note=${session.professional.programCompositorExportNote} '
            'msg=${session.editMessage}',
      );
      expect(maxIndexSeen, sequenceFrames - 1);
      expect(maxIndexSeen, lessThan(paddedCount - 1));
    },
  );
}
