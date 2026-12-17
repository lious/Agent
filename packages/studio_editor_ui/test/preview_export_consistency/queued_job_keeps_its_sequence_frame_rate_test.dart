import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:studio_document/program_compositor_contract.dart';
import 'package:studio_document/program_frame_pixels.dart';
import 'package:studio_document/s1_program_compositor.dart';
import 'package:studio_editor_ui/professional_workbench_controller.dart';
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

Map<String, dynamic> _pinnedTimeline(RenderJob job) {
  final raw = job.pinnedParameters[exportCloneTaskFixedTimelinePinKey];
  expect(raw, isNotNull);
  return Map<String, dynamic>.from(jsonDecode(raw!) as Map);
}

void main() {
  test(
    'a queued S1 export keeps the sequence frame rate fixed at enqueue',
    () async {
      final root = Directory.systemTemp.createTempSync('s1-job-fps-');
      addTearDown(() {
        try {
          root.deleteSync(recursive: true);
        } catch (_) {}
      });

      final session = DesktopWorkbenchSession();
      addTearDown(session.dispose);
      session.professional.renderOutputDirectory = root.path;
      session.professional.renderExecutor = _LocalEncodeOk();
      session.professional.sequenceFrameRate = FrameRate.film24;
      session.insertClip(
        label: 'stub',
        assetId: 'asset-1',
        trackId: 'V1',
        durationUs: 125000,
      );
      session.professional.programCompositor = S1ProgramCompositor(
        canvasWidth: 16,
        canvasHeight: 8,
        nativeFrameSource: (input) {
          final rgba = Uint8List(16 * 8 * 4);
          for (var i = 0; i < 16 * 8; i++) {
            final o = i * 4;
            rgba[o] = 10;
            rgba[o + 1] = 200;
            rgba[o + 2] = 10;
            rgba[o + 3] = 255;
          }
          return ProgramFramePixels(
            frame: ProgramFrame(
              deliveryFrameIndex: input.deliveryFrameIndex,
              effectEvaluationId: 'fps-${input.deliveryFrameIndex}',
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
      final job = session.professional.queue.job(id)!;
      final pinned = _pinnedTimeline(job);
      expect(pinned['sequenceFrameRate'], {'n': 24, 'd': 1});

      // Later live edit changes the controller frame rate before this job runs.
      session.professional.sequenceFrameRate = FrameRate.fps30;

      await session.professional.runQueuedJob(id);
      final result = session.professional.jobResults[id];
      expect(result, isNotNull, reason: session.professional.programCompositorExportNote);
      expect(File(result!.outputPath).existsSync(), isTrue);

      final probe = await Process.run('ffprobe', [
        '-v',
        'error',
        '-select_streams',
        'v:0',
        '-show_entries',
        'stream=r_frame_rate',
        '-of',
        'csv=p=0',
        result.outputPath,
      ]);
      expect(probe.exitCode, 0, reason: '${probe.stderr}');
      final rate = (probe.stdout as String).trim();
      expect(
        rate,
        anyOf('24/1', '24'),
        reason: 'queued job must keep enqueue sequence fps 24, got $rate',
      );
    },
  );
}
