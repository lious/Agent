import 'dart:convert';
import 'dart:io';

import 'package:studio_document/studio_document.dart';
import 'package:studio_interchange/studio_interchange.dart';
import 'package:studio_sdk/studio_sdk.dart';
import 'package:test/test.dart';

/// Task 8 S2: timeline-bound colorBasic (调色) must ride the same encodeS1
/// program-frame path as opacity/dissolve — not a second remux encode.
void main() {
  final lib = Platform.environment['STUDIO_MEDIA_LIBRARY'];
  final skip = lib == null || lib.isEmpty || !File(lib).existsSync();

  test(
    'exportVideo colorBasic size remap reports no video re-encode after compose',
    () async {
      final root = Directory.systemTemp.createTempSync('export-color-remap-');
      final w = StudioWorkspace.open(
        profile: AppProfile(
          appId: 'studio',
          region: 'local',
          features: {'project.metadata', 'media.local'},
        ),
        databasePath: '${root.path}/db',
        tenantId: 'local',
        workspaceId: 'export-color-remap',
        mediaLibraryPath: lib,
        mediaRootPath: '${root.path}/media',
      );
      try {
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
        final id =
            w.current.toJson()['sequences'][0]['tracks'][0]['items'][0]['id']
                as String;
        w.setClipColorBasic(
          id,
          {
            ...identityColorBasic,
            'exposureStops': 0.5,
            'contrast': 1.1,
            'saturation': 0.8,
          },
          expectedRevision: w.current.revision,
        );
        expect(
          (w.current.toJson()['effects'] as List).any(
            (e) => e['type'] == 'colorBasic',
          ),
          isTrue,
        );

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
              'colorBasic + size remap must encode once from uncompressed '
              'program frames (S2), not remux MP4',
        );
        expect(result['postComposeRemap'], isTrue);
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
}
