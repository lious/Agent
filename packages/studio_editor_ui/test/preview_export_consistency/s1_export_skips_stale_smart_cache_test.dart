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
  test('compositor export does not reuse a stale non-compositor smart cache hit',
      () async {
    final root = Directory.systemTemp.createTempSync('s1-stale-cache-');
    addTearDown(() {
      try {
        root.deleteSync(recursive: true);
      } catch (_) {}
    });

    final stale = File('${root.path}/stale-ffmpeg.mp4');
    stale.writeAsBytesSync([1, 2, 3, 4]);

    final session = DesktopWorkbenchSession();
    addTearDown(session.dispose);
    session.professional.renderOutputDirectory = root.path;
    session.professional.renderExecutor = _LocalEncodeOk();
    session.professional.renderPayloadExists = (path) async {
      final file = File(path);
      return await file.exists() && await file.length() > 0;
    };
    session.insertClip(
      label: 'stub',
      assetId: 'asset-1',
      trackId: 'V1',
      durationUs: 100000,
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
    final started = session.professional.queue.job(id)!;
    final fingerprint =
        started.pinnedParameters['fingerprint'] ??
        session.professional.fingerprintFor(started.preset);
    session.professional.cache.put(
      fingerprint: fingerprint,
      range: session.professional.renderRange,
      payloadRef: stale.path,
    );

    await session.professional.runQueuedJob(id);

    expect(composeCount, greaterThan(0));
    final result = session.professional.jobResults[id];
    expect(result, isNotNull);
    expect(result!.cacheHit, isFalse);
    expect(result.outputPath, isNot(stale.path));
    expect(result.encoderNote, isNot(contains('SmartRenderCache hit')));
  });
}
