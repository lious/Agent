import 'dart:convert';
import 'dart:io';

import 'package:studio_interchange/studio_interchange.dart';
import 'package:studio_sdk/studio_sdk.dart';
import 'package:test/test.dart';

import '../dissolve_fixture.dart';

/// Dissolve (transition) + size remap must prefer uncompressed program frames
/// via encodeS1 (same preview/native compose source) before the first encode —
/// not remux an already-encoded canvas MP4 (second video encode).
void main() {
  final lib = Platform.environment['STUDIO_MEDIA_LIBRARY'];
  final skip = lib == null || lib.isEmpty || !File(lib).existsSync();

  test(
    'exportVideo dissolve size remap reports no video re-encode after compose',
    () async {
      final root = Directory.systemTemp.createTempSync('export-dissolve-remap-');
      final w = StudioWorkspace.open(
        profile: AppProfile(
          appId: 'studio',
          region: 'local',
          features: {'project.metadata', 'media.local'},
        ),
        databasePath: '${root.path}/db',
        tenantId: 'local',
        workspaceId: 'export-dissolve-remap',
        mediaLibraryPath: lib,
        mediaRootPath: '${root.path}/media',
      );
      try {
        await installDissolveFixture(w, root);
        final clips =
            w.current.toJson()['sequences'][0]['tracks'][0]['items'] as List;
        final left = clips[0]['id'] as String;
        final right = clips[1]['id'] as String;
        w.setDissolve(
          left,
          right,
          Q.of(1, 5),
          Q.of(1, 5),
          expectedRevision: w.current.revision,
        );
        expect(w.current.toJson()['transitions'], isNotEmpty);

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
              'dissolve + size remap must encode once from uncompressed '
              'program frames (preview/native compose), not remux MP4',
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
