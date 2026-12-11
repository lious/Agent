import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:studio_document/program_compositor_contract.dart';
import 'package:studio_document/program_frame_pixels.dart';
import 'package:studio_document/s1_program_compositor.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_interchange/studio_interchange.dart';
import '../support/fake_program_yuv420.dart';

final class _CountingTrimConcatExecutor implements RenderJobExecutor {
  int executeCount = 0;

  @override
  String get capabilityNote => 'test local encode ok';

  @override
  bool get supportsLocalEncode => true;

  @override
  Future<RenderExecutionResult> execute(RenderExecutionRequest request) async {
    executeCount++;
    throw StateError(
      'non-audio-only without bound S1 compositor must not call trim/concat',
    );
  }

  @override
  Future<void> cancel(String jobId) async {}
}

void main() {
  test(
    'unbound compositor h264 job fails honestly; does not call fallback or cache',
    () async {
      final root = Directory.systemTemp.createTempSync('unbound-h264-');
      addTearDown(() {
        try {
          root.deleteSync(recursive: true);
        } catch (_) {}
      });

      final session = DesktopWorkbenchSession();
      addTearDown(session.dispose);
      final executor = _CountingTrimConcatExecutor();
      session.professional.renderOutputDirectory = root.path;
      session.professional.renderExecutor = executor;
      expect(session.professional.programCompositor, isNull);

      // Bound media so the old trim/concat fallback would have had inputs.
      session.selectAll();
      session.deleteSelected();
      session.insertClip(
        label: 'clip',
        assetId: 'asset-1',
        trackId: 'V1',
        durationUs: 100000,
      );
      final decoy = File('${root.path}/decoy.mp4');
      decoy.writeAsBytesSync([1, 2, 3, 4]);

      session.professional.renderPayloadExists = (path) async {
        final file = File(path);
        return await file.exists() && await file.length() > 0;
      };

      final id = session.professional.enqueue(ExportPreset.h264);
      final started = session.professional.queue.job(id)!;
      expect(started.preset.isAudioOnly, isFalse);

      // Stale SmartRenderCache hit from ffmpeg fallback — must not complete.
      final stale = File('${root.path}/stale-ffmpeg.mp4');
      stale.writeAsBytesSync([9, 9, 9, 9]);
      final fingerprint =
          started.pinnedParameters['fingerprint'] ??
          session.professional.fingerprintFor(started.preset);
      session.professional.cache.put(
        fingerprint: fingerprint,
        range: session.professional.renderRange,
        payloadRef: stale.path,
      );

      await session.professional.runQueuedJob(id);

      expect(executor.executeCount, 0, reason: 'must not call trim/concat');
      expect(session.professional.jobResults[id], isNull);
      final job = session.professional.queue.job(id);
      expect(job?.status, RenderJobStatus.failed);
      expect(
        job?.errorMessage,
        anyOf(
          contains('native'),
          contains('合成器'),
          contains('节目帧'),
          contains('CPU'),
        ),
      );
      expect(job?.errorMessage, isNot(contains('SmartRenderCache')));
    },
  );

  test(
    'compositor without nativeFrameSource h264 fails; does not call fallback',
    () async {
      final root = Directory.systemTemp.createTempSync('null-native-h264-');
      addTearDown(() {
        try {
          root.deleteSync(recursive: true);
        } catch (_) {}
      });

      final session = DesktopWorkbenchSession();
      addTearDown(session.dispose);
      final executor = _CountingTrimConcatExecutor();
      session.professional.renderOutputDirectory = root.path;
      session.professional.renderExecutor = executor;
      session.professional.programCompositor = S1ProgramCompositor(
        canvasWidth: 16,
        canvasHeight: 8,
        nativeFrameSource: null,
      rgbaToYuv420: fakeProgramRgbaToYuv420,
      yuv420ToDisplayRgba: fakeProgramYuv420ToDisplay,
    );

      session.selectAll();
      session.deleteSelected();
      session.insertClip(
        label: 'clip',
        assetId: 'asset-1',
        trackId: 'V1',
        durationUs: 100000,
      );

      final id = session.professional.enqueue(ExportPreset.h264);
      await session.professional.runQueuedJob(id);

      expect(executor.executeCount, 0);
      expect(session.professional.jobResults[id], isNull);
      final job = session.professional.queue.job(id);
      expect(job?.status, RenderJobStatus.failed);
      expect(
        job?.errorMessage,
        anyOf(
          contains('native'),
          contains('合成器'),
          contains('节目帧'),
          contains('CPU'),
        ),
      );
    },
  );

  test('bound compositor h264 still exports via S1 OfflineRenderOutlet', () async {
    final root = Directory.systemTemp.createTempSync('bound-s1-h264-');
    addTearDown(() {
      try {
        root.deleteSync(recursive: true);
      } catch (_) {}
    });

    final session = DesktopWorkbenchSession();
    addTearDown(session.dispose);
    final executor = _CountingTrimConcatExecutor();
    session.professional.renderOutputDirectory = root.path;
    session.professional.renderExecutor = executor;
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
          rgba[o] = 40;
          rgba[o + 1] = 180;
          rgba[o + 2] = 40;
          rgba[o + 3] = 255;
        }
        return ProgramFramePixels(
          frame: ProgramFrame(
            deliveryFrameIndex: input.deliveryFrameIndex,
            effectEvaluationId: 'bound-${input.deliveryFrameIndex}',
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

    expect(executor.executeCount, 0);
    expect(composeCount, greaterThan(0));
    final result = session.professional.jobResults[id];
    expect(result, isNotNull, reason: session.editMessage);
    expect(result!.encoderNote, contains('OfflineRenderOutlet'));
    expect(File(result.outputPath).existsSync(), isTrue);
  });
}
