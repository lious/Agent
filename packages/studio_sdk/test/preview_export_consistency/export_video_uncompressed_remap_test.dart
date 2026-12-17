import 'dart:convert';
import 'dart:io';

import 'package:studio_interchange/studio_interchange.dart';
import 'package:studio_sdk/studio_sdk.dart';
import 'package:test/test.dart';

/// exportVideo size/fps remap must map uncompressed program frames before the
/// first encode when the timeline is S1-simple and video-only — not remux an
/// already-encoded canvas/sequence MP4 (design 3.10 / OfflineRenderOutlet).
void main() {
  final lib = Platform.environment['STUDIO_MEDIA_LIBRARY'];
  final skip = lib == null || lib.isEmpty || !File(lib).existsSync();

  Future<StudioWorkspace> openWorkspace(Directory root) async {
    final w = StudioWorkspace.open(
      profile: AppProfile(
        appId: 'studio',
        region: 'local',
        features: {'project.metadata', 'media.local'},
      ),
      databasePath: '${root.path}/db',
      tenantId: 'local',
      workspaceId: 'export-uncompressed-remap',
      mediaLibraryPath: lib,
      mediaRootPath: '${root.path}/media',
    );
    w.openDemo();
    final clip = File('${root.path}/clip.mp4');
    final gen = await Process.run('ffmpeg', [
      '-v',
      'error',
      '-y',
      '-f',
      'lavfi',
      '-i',
      'color=c=white:s=320x180:r=30:d=1',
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
      '-an',
      clip.path,
    ]);
    expect(gen.exitCode, 0, reason: '${gen.stderr}');
    await w.importVideo(
      LocalFileGrant.fromUserSelection(clip),
      expectedRevision: w.current.revision,
      acknowledgeVideoOnly: true,
    );
    return w;
  }

  test(
    'exportVideo size remap reports no video re-encode after compose',
    () async {
      final root = Directory.systemTemp.createTempSync('export-unc-remap-');
      final w = await openWorkspace(root);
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
              'S1-simple video-only remap must encode once from uncompressed '
              'program frames, not remux an already-encoded MP4',
        );
        expect(result['postComposeRemap'], isTrue);
        expect(out.existsSync(), isTrue);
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
        expect(stream['width'], 160);
        expect(stream['height'], 90);
      } finally {
        await w.closeAsync();
        root.deleteSync(recursive: true);
      }
    },
    skip: skip ? 'STUDIO_MEDIA_LIBRARY missing' : false,
  );

  test(
    'exportVideo fps remap reports no video re-encode after compose',
    () async {
      final root = Directory.systemTemp.createTempSync('export-unc-fps-');
      final w = await openWorkspace(root);
      try {
        final out = File('${root.path}/out24.mp4');
        final result = await w.exportVideo(
          out,
          outputSelection: ExportOutputSelection(
            frameRate: ExportFrameRateOption.fps24,
          ),
        );
        expect(result['videoReencodedAfterCompose'], isFalse);
        expect(result['postComposeRemap'], isTrue);
        final probe = await Process.run('ffprobe', [
          '-v',
          'error',
          '-select_streams',
          'v:0',
          '-show_entries',
          'stream=r_frame_rate',
          '-of',
          'json',
          out.path,
        ]);
        expect(probe.exitCode, 0, reason: '${probe.stderr}');
        final info = jsonDecode(probe.stdout as String) as Map<String, dynamic>;
        final stream = (info['streams'] as List).first as Map<String, dynamic>;
        expect(stream['r_frame_rate'], anyOf('24/1', '24'));
      } finally {
        await w.closeAsync();
        root.deleteSync(recursive: true);
      }
    },
    skip: skip ? 'STUDIO_MEDIA_LIBRARY missing' : false,
  );
}
