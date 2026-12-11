import 'dart:convert';
import 'dart:io';

import 'package:studio_interchange/studio_interchange.dart';
import 'package:studio_sdk/studio_sdk.dart';
import 'package:test/test.dart';

/// Knife: captureFrames non-empty + needsRemap must take requested frames from
/// encodeS1 uncompressed program frames (no second video encode). Native
/// captureFrames ≤ 4 cannot hand a full uncompressed sequence — encodeS1 can.
void main() {
  final lib = Platform.environment['STUDIO_MEDIA_LIBRARY'];
  final skip = lib == null || lib.isEmpty || !File(lib).existsSync();

  test(
    'exportVideo captureFrames + size remap encodes once and returns captures',
    () async {
      final root = Directory.systemTemp.createTempSync('capture-remap-s1-');
      addTearDown(() {
        try {
          root.deleteSync(recursive: true);
        } catch (_) {}
      });
      final w = StudioWorkspace.open(
        profile: AppProfile(
          appId: 'studio',
          region: 'local',
          features: {'project.metadata', 'media.local'},
        ),
        databasePath: '${root.path}/db',
        tenantId: 'local',
        workspaceId: 'capture-remap-s1',
        mediaLibraryPath: lib,
        mediaRootPath: '${root.path}/media',
      );
      addTearDown(w.close);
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

      final out = File('${root.path}/160x90.mp4');
      final result = await w.exportVideo(
        out,
        captureFrames: const [0, 15],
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
            'captureFrames + needsRemap must encode once from encodeS1 '
            'uncompressed frames, not remux',
      );
      expect(result['postComposeRemap'], isTrue);
      final captures = result['preEncoderSamples'] as List;
      expect(captures.length, 2);
      expect(captures[0]['frame'], 0);
      expect(captures[1]['frame'], 15);
      // Canvas-sized program frames (before size remap), not 160×90.
      expect(captures[0]['width'], 320);
      expect(captures[0]['height'], 180);
      final rgbaCaps = result['preEncoderRgbaDiagnostic'] as List? ?? captures;
      expect((rgbaCaps[0]['rgba'] as List).length, 320 * 180 * 4);
      expect(captures[0]['stage'], 'program-yuv420-before-first-encode');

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
    },
    skip: skip ? 'STUDIO_MEDIA_LIBRARY missing' : false,
  );
}
