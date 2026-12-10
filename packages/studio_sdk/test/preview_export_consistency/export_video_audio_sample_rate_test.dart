import 'dart:convert';
import 'dart:io';

import 'package:studio_interchange/studio_interchange.dart';
import 'package:studio_sdk/studio_sdk.dart';
import 'package:test/test.dart';

void main() {
  final lib = Platform.environment['STUDIO_MEDIA_LIBRARY'];
  final skip = lib == null || lib.isEmpty || !File(lib).existsSync();

  test(
    'exportVideo 44.1 kHz remuxes file audio after 48 kHz program sound',
    () async {
      final root = Directory.systemTemp.createTempSync('export-441-');
      final w = StudioWorkspace.open(
        profile: AppProfile(
          appId: 'studio',
          region: 'local',
          features: {'project.metadata', 'media.local'},
        ),
        databasePath: '${root.path}/db',
        tenantId: 'local',
        workspaceId: 'export-441',
        mediaLibraryPath: lib,
        mediaRootPath: '${root.path}/media',
      );
      try {
        w.openDemo();
        final clip = File('${root.path}/av.mp4');
        final gen = await Process.run('ffmpeg', [
          '-v',
          'error',
          '-y',
          '-f',
          'lavfi',
          '-i',
          'color=c=white:s=320x180:r=30:d=1',
          '-f',
          'lavfi',
          '-i',
          'sine=f=440:sample_rate=48000:d=1',
          '-vf',
          'setparams=color_primaries=bt709:color_trc=bt709:colorspace=bt709:range=limited',
          '-c:v',
          'libx264',
          '-pix_fmt',
          'yuv420p',
          '-color_primaries',
          'bt709',
          '-color_trc',
          'bt709',
          '-colorspace',
          'bt709',
          '-color_range',
          'tv',
          '-c:a',
          'aac',
          '-ar',
          '48000',
          '-ac',
          '2',
          '-shortest',
          clip.path,
        ]);
        expect(gen.exitCode, 0, reason: '${gen.stderr}');
        await w.importVideo(
          LocalFileGrant.fromUserSelection(clip),
          expectedRevision: w.current.revision,
          acknowledgeVideoOnly: true,
        );
        // Extract so program audio has a persistent contribution without
        // relying only on the embedded-video export checkbox.
        final stream =
            (w.current.toJson()['assets'][0]['streams'] as List).singleWhere(
                  (s) => s['type'] == 'audio',
                )['id']
                as String;
        final videoId =
            (w.current.toJson()['sequences'][0]['tracks'][0]['items'] as List)
                    .firstWhere((c) => c['source'] != null)['id']
                as String;
        w.edit(
          ExtractAudioClip(videoId, stream),
          expectedRevision: w.current.revision,
        );

        final out = File('${root.path}/out441.mp4');
        final receipt = await w.exportVideo(
          out,
          outputSelection: ExportOutputSelection(
            audioSampleRate: ExportAudioSampleRate.hz44100,
          ),
        );
        expect(
          receipt['audioSampleRateAppliedInEncodeS1'],
          isTrue,
          reason:
              'encodeS1 should apply 44.1 kHz before its first AAC encode; '
              'a later remux would encode AAC twice',
        );
        final probe = await Process.run('ffprobe', [
          '-v',
          'error',
          '-show_entries',
          'stream=codec_type,sample_rate,width,height,r_frame_rate',
          '-show_entries',
          'format=duration',
          '-of',
          'json',
          out.path,
        ]);
        expect(probe.exitCode, 0, reason: probe.stderr.toString());
        final info = jsonDecode(probe.stdout as String) as Map<String, dynamic>;
        final audio = (info['streams'] as List)
            .cast<Map<String, dynamic>>()
            .singleWhere((s) => s['codec_type'] == 'audio');
        expect(audio['sample_rate'], '44100');
        final dur = double.parse(info['format']['duration'] as String);
        expect(dur, closeTo(1.0, 0.2));
      } finally {
        await w.closeAsync();
        root.deleteSync(recursive: true);
      }
    },
    skip: skip ? 'STUDIO_MEDIA_LIBRARY missing' : false,
  );
}
