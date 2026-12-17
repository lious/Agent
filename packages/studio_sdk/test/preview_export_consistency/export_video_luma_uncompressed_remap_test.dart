import 'dart:convert';
import 'dart:io';

import 'package:studio_interchange/studio_interchange.dart';
import 'package:studio_sdk/studio_sdk.dart';
import 'package:test/test.dart';

import '../dissolve_fixture.dart';

/// Luma wipe + size remap must prefer uncompressed program frames via
/// encodeS1 (sm_preview already composites luma) — not remux MP4.
void main() {
  final lib = Platform.environment['STUDIO_MEDIA_LIBRARY'];
  final skip = lib == null || lib.isEmpty || !File(lib).existsSync();

  test(
    'exportVideo luma wipe size remap reports no video re-encode after compose',
    () async {
      final root = Directory.systemTemp.createTempSync('export-luma-remap-');
      final w = StudioWorkspace.open(
        profile: AppProfile(
          appId: 'studio',
          region: 'local',
          features: {'project.metadata', 'media.local'},
        ),
        databasePath: '${root.path}/db',
        tenantId: 'local',
        workspaceId: 'export-luma-remap',
        mediaLibraryPath: lib,
        mediaRootPath: '${root.path}/media',
      );
      try {
        await installDissolveFixture(w, root);
        expect(w.media!.capabilities['lumaWipeCpuV1'], isTrue);
        final clips =
            w.current.toJson()['sequences'][0]['tracks'][0]['items'] as List;
        final left = clips[0]['id'] as String;
        final right = clips[1]['id'] as String;
        w.setLumaWipe(
          left,
          right,
          Q.of(1, 5),
          Q.of(1, 5),
          softness: 0.1,
          expectedRevision: w.current.revision,
        );
        expect(lumaWipeEffects(w.current.toJson()), hasLength(1));

        final out = File('${root.path}/64x36.mp4');
        final result = await w.exportVideo(
          out,
          outputSelection: ExportOutputSelection(
            resolution: ExportResolutionOption.custom,
            customWidth: 64,
            customHeight: 36,
          ),
        );
        expect(
          result['videoReencodedAfterCompose'],
          isFalse,
          reason:
              'luma wipe + size remap must encode once from uncompressed '
              'program frames, not remux MP4',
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
        expect(stream['width'], 64);
        expect(stream['height'], 36);
      } finally {
        await w.closeAsync();
        root.deleteSync(recursive: true);
      }
    },
    skip: skip ? 'STUDIO_MEDIA_LIBRARY missing' : false,
  );
}
