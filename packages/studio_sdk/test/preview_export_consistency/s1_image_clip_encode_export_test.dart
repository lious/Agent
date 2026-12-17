import 'dart:convert';
import 'dart:io';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_media/studio_media.dart';
import 'package:studio_sdk/preview_cache.dart';
import 'package:studio_sdk/s1_native_cpu_frame_source.dart';
import 'package:test/test.dart';
import '../support/fake_program_yuv420.dart';

/// Task 7 S1: image Asset clips export through encodeS1 (preview source +
/// letterbox), not only graph admission. Does not claim product consistency.
String? _mediaLibrary() {
  final env = Platform.environment['STUDIO_MEDIA_LIBRARY'];
  if (env != null && env.isNotEmpty && File(env).existsSync()) return env;
  const rebuilt =
      '/workspace/studio-preview-export-consistency-v6-code/native/studio_media/build/libstudio_media.so';
  if (File(rebuilt).existsSync()) return rebuilt;
  return null;
}

ProjectDocument imageAssetTimeline({required String assetName}) {
  final document =
      jsonDecode(File('fixtures/project/local-video.json').readAsStringSync())
          as Map<String, dynamic>;
  document['assets'][0]['kind'] = 'image';
  document['assets'][0]['streams'] = [];
  document['assets'][0]['name'] = assetName;
  document['sequences'][0]['tracks'][0]['items'][0]['source']['streamId'] =
      null;
  // Shorten to 3 frames @ 30fps for a fast encode.
  document['sequences'][0]['duration'] = {'n': '1', 'd': 10};
  document['sequences'][0]['tracks'][0]['items'][0]['timelineRange']
      ['duration'] = {'n': '1', 'd': 10};
  document['sequences'][0]['tracks'][0]['items'][0]['sourceRange']
      ['duration'] = {'n': '1', 'd': 10};
  return ProjectDocument.fromJson(document);
}

void main() {
  test(
    'encodeS1ProgramFrameSequence exports an image Asset clip via still '
    'preview + canvas letterbox (one encode)',
    () async {
      final lib = _mediaLibrary();
      if (lib == null) {
        fail('rebuilt libstudio_media.so not found; set STUDIO_MEDIA_LIBRARY');
      }
      final root = Directory.systemTemp.createTempSync('s1-image-encode-');
      addTearDown(() {
        try {
          root.deleteSync(recursive: true);
        } catch (_) {}
      });
      final png = File('${root.path}/still.png');
      final gen = await Process.run('ffmpeg', [
        '-v',
        'error',
        '-f',
        'lavfi',
        '-i',
        'color=c=white:s=64x64:d=1',
        '-frames:v',
        '1',
        '-y',
        png.path,
      ]);
      expect(gen.exitCode, 0, reason: gen.stderr.toString());

      final doc = imageAssetTimeline(assetName: 'still.png');
      final media = NativeMedia.open(
        lib,
        Namespace('studio', 'local', 's1-image-encode'),
      );
      addTearDown(media.close);

      final source = S1NativeCpuFrameSource(
        liveDocument: () => doc,
        previewDocumentAt: (d, t) async {
          final raw = await media.previewAsync(png, t);
          return SourcePreviewFrame(raw);
        },
      );
      final out = File('${root.path}/image.mp4');
      final canvasW = doc.toJson()['sequences'][0]['canvas']['width'] as int;
      final canvasH = doc.toJson()['sequences'][0]['canvas']['height'] as int;
      final compositor = S1ProgramCompositor(
        canvasWidth: canvasW,
        canvasHeight: canvasH,
        nativeFrameSource: source.call,
      rgbaToYuv420: fakeProgramRgbaToYuv420,
      yuv420ToDisplayRgba: fakeProgramYuv420ToDisplay,
    );
      final result = await encodeS1ProgramFrameSequence(
        compositor: compositor,
        snapshot: NormalizedTimelineSnapshot(
          mediaVersionsByClipId: const {'clip': '1'},
          captionEntries: const [],
          captionFonts: const [],
          clipGainsByClipId: const {},
          includeEmbeddedAudioInProgramAudio: false,
          fixedProjectJson: doc.toJson(),
        ),
        frameCount: 3,
        outputPath: out.path,
        fpsNum: 30,
        fpsDen: 1,
      );
      expect(out.existsSync(), isTrue);
      expect(result['frameCount'], 3);
      final probe = await Process.run('ffprobe', [
        '-v',
        'error',
        '-select_streams',
        'v:0',
        '-show_entries',
        'stream=width,height',
        '-of',
        'json',
        out.path,
      ]);
      expect(probe.exitCode, 0, reason: '${probe.stderr}');
      final info = jsonDecode(probe.stdout as String) as Map<String, dynamic>;
      final stream = (info['streams'] as List).first as Map<String, dynamic>;
      expect(stream['width'], canvasW);
      expect(stream['height'], canvasH);
    },
  );
}
