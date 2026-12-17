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

/// Task 7: with a native frame source, product enqueue/run encodes compositor
/// program frames (OfflineRenderOutlet composePixels), not trim/concat.
void main() {
  test('runQueuedJob with native source encodes OfflineRenderOutlet program frames',
      () async {
    final root = Directory.systemTemp.createTempSync('s1-export-ui-');
    addTearDown(() {
      try {
        root.deleteSync(recursive: true);
      } catch (_) {}
    });

    final session = DesktopWorkbenchSession();
    addTearDown(session.dispose);
    session.professional.renderOutputDirectory = root.path;
    session.professional.renderExecutor = _LocalEncodeOk();
    session.insertClip(
      label: 'stub',
      assetId: 'asset-1',
      trackId: 'V1',
      durationUs: 100000, // ~3 frames at 30fps
    );

    var composeCount = 0;
    session.professional.programCompositor = S1ProgramCompositor(
      canvasWidth: 16,
      canvasHeight: 8,
      nativeFrameSource: (input) {
        composeCount += 1;
        final rgba = Uint8List(16 * 8 * 4);
        for (var i = 0; i < 16 * 8; i++) {
          final o = i * 4;
          rgba[o] = 180;
          rgba[o + 1] = 40;
          rgba[o + 2] = 40;
          rgba[o + 3] = 255;
        }
        return ProgramFramePixels(
          frame: ProgramFrame(
            deliveryFrameIndex: input.deliveryFrameIndex,
            effectEvaluationId: 'ui-native-${input.deliveryFrameIndex}',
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
    expect(
      session.professional.programCompositorExportNote,
      contains('OfflineRenderOutlet'),
    );

    await session.professional.runQueuedJob(id);

    expect(composeCount, greaterThan(0));
    expect(
      session.professional.programCompositorExportNote,
      contains('已经 OfflineRenderOutlet 编码合成器节目帧序列'),
    );
    final result = session.professional.jobResults[id];
    expect(result, isNotNull);
    expect(result!.encoderNote, contains('OfflineRenderOutlet'));
    expect(File(result.outputPath).existsSync(), isTrue);
  });
}
