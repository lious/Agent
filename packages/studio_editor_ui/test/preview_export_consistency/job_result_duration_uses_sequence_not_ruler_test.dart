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

final class _SilentProgramAudioForDuration
    implements doc.ProductShellProgramAudioEvaluator {
  @override
  bool get pulsePlaybackAvailable => true;

  @override
  Future<doc.ProductShellProgramAudioEvaluation> prepareProgramAudio({
    required Map<String, dynamic> projectDocument,
    required bool includeEmbeddedAudioInProgramAudio,
    required doc.ProgramLimiterChoice limiterChoice,
    required String directory,
  }) async {
    final samples = 4800;
    final path = '$directory/mix.f32';
    File(path).writeAsBytesSync(Uint8List(samples * 8));
    return doc.ProductShellProgramAudioEvaluation(
      path: path,
      sampleCount: samples,
      appliedLimiter: limiterChoice.enabled,
      peak: 0,
    );
  }

  @override
  void playProgramAudio({
    required doc.ProductShellProgramAudioEvaluation evaluation,
    String? sink,
    int startSample = 0,
  }) {}

  @override
  void seekProgramAudio({required int sample}) {}

  @override
  void pauseProgramAudio() {}

  @override
  void stopProgramAudio() {}

  @override
  doc.PlaybackAudioStatus readStatus() => doc.PlaybackAudioStatus.unavailable;
}

void main() {
  test(
    'S1 job result durationUs is pinned sequence duration, not 10s ruler pad',
    () async {
      final root = Directory.systemTemp.createTempSync('job-dur-');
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
      expect(session.timelineDurationUs, greaterThanOrEqualTo(10 * 1000000));

      final nle = session.professional.nleDocument;
      final seq = nle.toJson()['sequences'][0] as Map;
      final dur = doc.Q.fromJson(
        Map<String, dynamic>.from(seq['duration'] as Map),
      );
      final sequenceDurationUs =
          doc.sampleIndex(dur, 1000000, doc.Rounding.tiesToEven).toInt();
      expect(sequenceDurationUs, 100000);
      expect(sequenceDurationUs, lessThan(session.timelineDurationUs));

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
              effectEvaluationId: 'dur-${input.deliveryFrameIndex}',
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
      expect(result, isNotNull, reason: session.editMessage);
      expect(
        result!.durationUs,
        sequenceDurationUs,
        reason:
            'job result must record pinned sequence program duration, '
            'not session.timelineDurationUs ruler pad '
            '(${session.timelineDurationUs})',
      );
    },
  );

  test(
    'audio-only job result durationUs is pinned sequence duration, not 10s ruler pad',
    () async {
      final root = Directory.systemTemp.createTempSync('job-dur-audio-');
      addTearDown(() {
        try {
          root.deleteSync(recursive: true);
        } catch (_) {}
      });

      final session = DesktopWorkbenchSession();
      addTearDown(session.dispose);
      session.professional.renderOutputDirectory = root.path;
      session.professional.programAudioScratchDirectory = '${root.path}/pcm';
      Directory(session.professional.programAudioScratchDirectory!).createSync();
      session.professional.renderExecutor = _LocalEncodeOk();
      session.professional.sequenceFrameRate = FrameRate.fps30;

      session.selectAll();
      session.deleteSelected();
      session.insertClip(
        label: 'short-a',
        assetId: 'asset-a',
        trackId: 'A1',
        durationUs: 200000,
      );
      expect(session.timelineDurationUs, greaterThanOrEqualTo(10 * 1000000));

      final nle = session.professional.nleDocument;
      final seq = nle.toJson()['sequences'][0] as Map;
      final dur = doc.Q.fromJson(
        Map<String, dynamic>.from(seq['duration'] as Map),
      );
      final sequenceDurationUs =
          doc.sampleIndex(dur, 1000000, doc.Rounding.tiesToEven).toInt();
      expect(sequenceDurationUs, 200000);
      expect(sequenceDurationUs, lessThan(session.timelineDurationUs));

      session.professional.programAudioEvaluator =
          _SilentProgramAudioForDuration();
      session.professional.workbenchProgramDocument =
          () => session.professional.nleDocument;

      final id = session.professional.enqueue(ExportPreset.audioOnly);
      await session.professional.runQueuedJob(id);
      final result = session.professional.jobResults[id];
      expect(result, isNotNull, reason: session.editMessage);
      expect(
        result!.durationUs,
        sequenceDurationUs,
        reason:
            'audio-only job result must record pinned sequence program duration, '
            'not session.timelineDurationUs ruler pad '
            '(${session.timelineDurationUs})',
      );
    },
  );
}
