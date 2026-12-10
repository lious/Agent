import 'dart:convert';
import 'dart:io';

import 'package:studio_interchange/studio_interchange.dart';
import 'package:studio_sdk/studio_sdk.dart';
import 'package:test/test.dart';

/// S1-simple + program audio + size/fps remap must encode once from
/// uncompressed program frames (encodeS1), mux the shared prepareAudio PCM,
/// and keep sequence duration — not remux an already-encoded MP4 and not
/// let ffmpeg `-shortest` truncate the program below sequence length.
void main() {
  final lib = Platform.environment['STUDIO_MEDIA_LIBRARY'];
  final skip = lib == null || lib.isEmpty || !File(lib).existsSync();

  Future<StudioWorkspace> openWithProgramAudio(Directory root) async {
    final w = StudioWorkspace.open(
      profile: AppProfile(
        appId: 'studio',
        region: 'local',
        features: {'project.metadata', 'media.local'},
      ),
      databasePath: '${root.path}/db',
      tenantId: 'local',
      workspaceId: 'export-audio-unc-remap',
      mediaLibraryPath: lib,
      mediaRootPath: '${root.path}/media',
    );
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
    // Persistent audio-track contribution (same prepareAudio path as play).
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
    return w;
  }

  Future<Map<String, dynamic>> probeAv(String path) async {
    final probe = await Process.run('ffprobe', [
      '-v',
      'error',
      '-show_entries',
      'stream=codec_type,width,height,r_frame_rate,duration,nb_frames,sample_rate',
      '-show_entries',
      'format=duration',
      '-of',
      'json',
      path,
    ]);
    expect(probe.exitCode, 0, reason: '${probe.stderr}');
    return jsonDecode(probe.stdout as String) as Map<String, dynamic>;
  }

  test(
    'exportVideo size remap with program audio encodes once and keeps duration',
    () async {
      final root = Directory.systemTemp.createTempSync('export-audio-size-');
      final w = await openWithProgramAudio(root);
      try {
        final out = File('${root.path}/160x90.mp4');
        final result = await w.exportVideo(
          out,
          outputSelection: ExportOutputSelection(
            resolution: ExportResolutionOption.custom,
            customWidth: 160,
            customHeight: 90,
          ),
        );
        expect(
          result['videoReencodedAfterCompose'],
          isFalse,
          reason:
              'S1-simple + program audio size remap must encode once from '
              'uncompressed frames, not remux an already-encoded MP4',
        );
        expect(result['postComposeRemap'], isTrue);
        expect(result['audio'], 'aac');
        expect(out.existsSync(), isTrue);

        final info = await probeAv(out.path);
        final streams = (info['streams'] as List).cast<Map<String, dynamic>>();
        final video = streams.singleWhere((s) => s['codec_type'] == 'video');
        final audio = streams.singleWhere((s) => s['codec_type'] == 'audio');
        expect(video['width'], 160);
        expect(video['height'], 90);
        expect(audio['sample_rate'], anyOf('48000', 48000));

        final formatDur = double.parse(info['format']['duration'] as String);
        // Sequence is ~1s from the fixture; -shortest must not cut well below.
        expect(
          formatDur,
          closeTo(1.0, 0.15),
          reason:
              'mux with -shortest must not truncate program below sequence '
              'duration (got $formatDur)',
        );
        final audioDur = audio['duration'] == null
            ? formatDur
            : double.parse(audio['duration'] as String);
        expect(
          audioDur,
          closeTo(1.0, 0.15),
          reason: 'audio stream duration truncated by -shortest: $audioDur',
        );
      } finally {
        await w.closeAsync();
        root.deleteSync(recursive: true);
      }
    },
    skip: skip ? 'STUDIO_MEDIA_LIBRARY missing' : false,
  );

  test(
    'exportVideo fps remap with program audio encodes once and keeps duration',
    () async {
      final root = Directory.systemTemp.createTempSync('export-audio-fps-');
      final w = await openWithProgramAudio(root);
      try {
        final out = File('${root.path}/out24.mp4');
        final result = await w.exportVideo(
          out,
          outputSelection: ExportOutputSelection(
            frameRate: ExportFrameRateOption.fps24,
          ),
        );
        expect(
          result['videoReencodedAfterCompose'],
          isFalse,
          reason:
              'S1-simple + program audio fps remap must encode once from '
              'uncompressed frames',
        );
        expect(result['postComposeRemap'], isTrue);
        expect(result['audio'], 'aac');

        final info = await probeAv(out.path);
        final streams = (info['streams'] as List).cast<Map<String, dynamic>>();
        final video = streams.singleWhere((s) => s['codec_type'] == 'video');
        final audio = streams.singleWhere((s) => s['codec_type'] == 'audio');
        expect(video['r_frame_rate'], anyOf('24/1', '24'));
        expect(audio['sample_rate'], anyOf('48000', 48000));

        final formatDur = double.parse(info['format']['duration'] as String);
        expect(
          formatDur,
          closeTo(1.0, 0.15),
          reason:
              'fps remap + -shortest must keep sequence duration (got $formatDur)',
        );
      } finally {
        await w.closeAsync();
        root.deleteSync(recursive: true);
      }
    },
    skip: skip ? 'STUDIO_MEDIA_LIBRARY missing' : false,
  );
}
