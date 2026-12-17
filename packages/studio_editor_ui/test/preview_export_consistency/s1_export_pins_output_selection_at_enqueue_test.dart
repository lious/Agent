import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:studio_document/program_compositor_contract.dart';
import 'package:studio_document/program_frame_pixels.dart';
import 'package:studio_document/s1_program_compositor.dart';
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
    'product queue enqueue pins non-raw outputSelection and S1 export receives it',
    () async {
      final root = Directory.systemTemp.createTempSync('s1-pin-sel-');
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

      session.selectAll();
      session.deleteSelected();
      session.insertClip(
        label: 'short',
        assetId: 'asset-1',
        trackId: 'V1',
        durationUs: 100000,
      );

      session.professional.programCompositor = S1ProgramCompositor(
        canvasWidth: 16,
        canvasHeight: 8,
        nativeFrameSource: (input) {
          final rgba = Uint8List(16 * 8 * 4);
          for (var i = 3; i < rgba.length; i += 4) {
            rgba[i] = 255;
          }
          return ProgramFramePixels(
            frame: ProgramFrame(
              deliveryFrameIndex: input.deliveryFrameIndex,
              effectEvaluationId: 'pin-${input.deliveryFrameIndex}',
            ),
            width: 16,
            height: 8,
            rgba: rgba,
          );
        },
      rgbaToYuv420: fakeProgramRgbaToYuv420,
      yuv420ToDisplayRgba: fakeProgramYuv420ToDisplay,
    );

      // Same option keys as foundation export panel / buildExportOutputSelectionFromUi.
      final pinned = buildExportOutputSelectionFromUi(
        resolutionKey: 'custom',
        customWidth: 8,
        customHeight: 4,
        frameRateKey: '24',
        audioSampleRateKey: '44100',
        videoBitrateTierKey: 'recommended',
      );
      expect(pinned.resolveOutputSize(), (8, 4));
      expect(pinned, isNot(const ExportOutputSelection.raw()));

      final id = session.professional.enqueue(
        ExportPreset.h264,
        outputSelection: pinned,
      );
      final job = session.professional.queue.job(id)!;
      expect(job.outputSelection, pinned);

      // Later "dialog" change for a new enqueue must not rewrite the pinned job.
      final later = buildExportOutputSelectionFromUi(
        resolutionKey: '720',
        frameRateKey: '30',
        audioSampleRateKey: '48000',
      );
      session.professional.enqueue(
        ExportPreset.h264,
        outputSelection: later,
      );
      expect(session.professional.queue.job(id)!.outputSelection, pinned);

      await session.professional.runQueuedJob(id);
      final result = session.professional.jobResults[id];
      expect(
        result,
        isNotNull,
        reason:
            'S1 export must succeed with pinned selection. '
            'note=${session.professional.programCompositorExportNote} '
            'msg=${session.editMessage} '
            'err=${session.professional.queue.job(id)?.errorMessage}',
      );
      expect(
        session.professional.programCompositorExportNote,
        contains('8x4'),
      );

      final probe = await Process.run('ffprobe', [
        '-v',
        'error',
        '-select_streams',
        'v:0',
        '-show_entries',
        'stream=width,height,r_frame_rate',
        '-of',
        'default=nw=1',
        result!.outputPath,
      ]);
      expect(probe.exitCode, 0, reason: '${probe.stderr}');
      final text = probe.stdout as String;
      expect(text, contains('width=8'));
      expect(text, contains('height=4'));
      expect(text, contains('r_frame_rate=24/1'));
    },
  );
}
