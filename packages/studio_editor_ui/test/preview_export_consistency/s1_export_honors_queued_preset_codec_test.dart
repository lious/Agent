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

Future<Map<String, String>> _probeCodecAndFormat(String path) async {
  final probe = await Process.run('ffprobe', [
    '-v',
    'error',
    '-select_streams',
    'v:0',
    '-show_entries',
    'stream=codec_name:format=format_name',
    '-of',
    'default=nw=1',
    path,
  ]);
  expect(probe.exitCode, 0, reason: '${probe.stderr}');
  final text = probe.stdout as String;
  final codec = RegExp(r'codec_name=(.+)').firstMatch(text)?.group(1)?.trim();
  final format =
      RegExp(r'format_name=(.+)').firstMatch(text)?.group(1)?.trim();
  expect(codec, isNotNull, reason: text);
  expect(format, isNotNull, reason: text);
  return {'codec_name': codec!, 'format_name': format!};
}

void main() {
  test(
    'product S1 export honors queued ExportPreset codec and container '
    '(prores→mov, webm→vp9, h264→mp4)',
    () async {
      final root = Directory.systemTemp.createTempSync('s1-preset-codec-');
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
              effectEvaluationId: 'preset-${input.deliveryFrameIndex}',
            ),
            width: 16,
            height: 8,
            rgba: rgba,
          );
        },
      rgbaToYuv420: fakeProgramRgbaToYuv420,
      yuv420ToDisplayRgba: fakeProgramYuv420ToDisplay,
    );

      Future<String> runPreset(ExportPreset preset) async {
        final id = session.professional.enqueue(preset);
        final job = session.professional.queue.job(id)!;
        expect(job.outputName, 'export-${preset.id.name}.${preset.container}');
        await session.professional.runQueuedJob(id);
        final result = session.professional.jobResults[id];
        expect(
          result,
          isNotNull,
          reason:
              'S1 export must succeed for ${preset.id.name}. '
              'note=${session.professional.programCompositorExportNote} '
              'msg=${session.editMessage} '
              'err=${session.professional.queue.job(id)?.errorMessage}',
        );
        expect(result!.outputPath, endsWith('.${preset.container}'));
        return result.outputPath;
      }

      final proresPath = await runPreset(ExportPreset.prores);
      final proresProbe = await _probeCodecAndFormat(proresPath);
      expect(proresProbe['codec_name'], 'prores');
      expect(proresProbe['format_name'], contains('mov'));

      final webmPath = await runPreset(ExportPreset.webm);
      final webmProbe = await _probeCodecAndFormat(webmPath);
      expect(
        webmProbe['codec_name'] == 'vp9' || webmProbe['codec_name'] == 'vp8',
        isTrue,
        reason: 'webm video codec was ${webmProbe['codec_name']}',
      );
      expect(webmProbe['format_name'], contains('webm'));

      final h264Path = await runPreset(ExportPreset.h264);
      final h264Probe = await _probeCodecAndFormat(h264Path);
      expect(h264Probe['codec_name'], 'h264');
      expect(h264Probe['format_name'], contains('mp4'));
    },
  );
}
