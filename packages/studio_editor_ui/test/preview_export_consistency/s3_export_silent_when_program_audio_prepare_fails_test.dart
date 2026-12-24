import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/program_compositor_contract.dart';
import 'package:studio_document/program_frame_pixels.dart';
import 'package:studio_document/product_shell_program_audio.dart';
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

final class _ThrowingPrepareEvaluator
    implements ProductShellProgramAudioEvaluator {
  _ThrowingPrepareEvaluator(this.code);

  final String code;
  int prepareCount = 0;
  int playCount = 0;

  @override
  bool get pulsePlaybackAvailable => true;

  @override
  Future<ProductShellProgramAudioEvaluation> prepareProgramAudio({
    required Map<String, dynamic> projectDocument,
    required bool includeEmbeddedAudioInProgramAudio,
    required ProgramLimiterChoice limiterChoice,
    required String directory,
  }) async {
    prepareCount++;
    throw StudioException(code);
  }

  @override
  void playProgramAudio({
    required ProductShellProgramAudioEvaluation evaluation,
    String? sink,
    int startSample = 0,
  }) {
    playCount++;
  }

  @override
  void seekProgramAudio({required int sample}) {}

  @override
  void pauseProgramAudio() {}

  @override
  void stopProgramAudio() {}

  @override
  PlaybackAudioStatus readStatus() => PlaybackAudioStatus.unavailable;
}

Future<String> _runS1Export({
  required DesktopWorkbenchSession session,
  required ProductShellProgramAudioEvaluator evaluator,
  required Directory root,
}) async {
  session.professional.renderOutputDirectory = root.path;
  session.professional.renderExecutor = _LocalEncodeOk();
  session.professional.programAudioEvaluator = evaluator;
  session.professional.programAudioScratchDirectory = root.path;
  session.insertClip(
    label: 'stub',
    assetId: 'asset-1',
    trackId: 'V1',
    durationUs: 100000,
  );
  session.professional.programCompositor = S1ProgramCompositor(
    canvasWidth: 16,
    canvasHeight: 8,
    nativeFrameSource: (input) {
      final rgba = Uint8List(16 * 8 * 4);
      for (var i = 0; i < 16 * 8; i++) {
        final o = i * 4;
        rgba[o] = 10;
        rgba[o + 1] = 20;
        rgba[o + 2] = 30;
        rgba[o + 3] = 255;
      }
      return ProgramFramePixels(
        frame: ProgramFrame(
          deliveryFrameIndex: input.deliveryFrameIndex,
          effectEvaluationId: 'silent-${input.deliveryFrameIndex}',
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
  return id;
}

void main() {
  test(
    'S1 export stays -an and still encodes when prepare throws PERSISTENT_AUDIO_REQUIRED',
    () async {
      final root = Directory.systemTemp.createTempSync('s1-silent-persist-');
      addTearDown(() {
        try {
          root.deleteSync(recursive: true);
        } catch (_) {}
      });
      final session = DesktopWorkbenchSession();
      addTearDown(session.dispose);
      final fake = _ThrowingPrepareEvaluator('PERSISTENT_AUDIO_REQUIRED');

      final id = await _runS1Export(
        session: session,
        evaluator: fake,
        root: root,
      );

      expect(fake.prepareCount, greaterThan(0));
      expect(fake.playCount, 0);
      final result = session.professional.jobResults[id];
      expect(result, isNotNull, reason: 'video export must complete silently');
      expect(File(result!.outputPath).existsSync(), isTrue);
      expect(
        session.professional.programCompositorExportNote,
        contains('已经 OfflineRenderOutlet 编码合成器节目帧序列'),
      );
      expect(
        session.professional.lastProgramAudioEvaluation,
        isNull,
        reason: 'no export-only sound when prepare has no contributions',
      );
    },
  );

  test(
    'S1 export stays -an and still encodes when prepare throws MEDIA_BYTES_UNAVAILABLE',
    () async {
      final root = Directory.systemTemp.createTempSync('s1-silent-media-');
      addTearDown(() {
        try {
          root.deleteSync(recursive: true);
        } catch (_) {}
      });
      final session = DesktopWorkbenchSession();
      addTearDown(session.dispose);
      final fake = _ThrowingPrepareEvaluator('MEDIA_BYTES_UNAVAILABLE');

      final id = await _runS1Export(
        session: session,
        evaluator: fake,
        root: root,
      );

      expect(fake.prepareCount, greaterThan(0));
      final result = session.professional.jobResults[id];
      expect(result, isNotNull);
      expect(File(result!.outputPath).existsSync(), isTrue);
      expect(
        session.professional.lastProgramAudioEvaluation,
        isNull,
        reason: 'honest gap: no export-only sound when media bytes missing',
      );
    },
  );
}
