import 'dart:io';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_sdk/studio_sdk.dart';
import 'package:test/test.dart';

/// Design: in-flight live preview must refuse when the project changes mid-flight
/// (PREVIEW_PROJECT_CHANGED / PREVIEW_SUPERSEDED). liveAtStart must be captured
/// before the first await — capturing after admit lets an edit during admit
/// make liveAtStart==current and silently return a frame from the pre-edit
/// sampled document.
String? _mediaLibrary() {
  final env = Platform.environment['STUDIO_MEDIA_LIBRARY'];
  if (env != null && env.isNotEmpty && File(env).existsSync()) return env;
  const rebuilt =
      '/workspace/studio-preview-export-consistency-v6-code/native/studio_media/build/libstudio_media.so';
  if (File(rebuilt).existsSync()) return rebuilt;
  return null;
}

String? _testVideo() {
  final env = Platform.environment['STUDIO_TEST_VIDEO'];
  if (env != null && env.isNotEmpty && File(env).existsSync()) return env;
  const fixture =
      '/workspace/studio-preview-export-consistency-v6-code/artifacts/local-video/input.mp4';
  if (File(fixture).existsSync()) return fixture;
  return null;
}

void main() {
  final lib = _mediaLibrary();
  final input = _testVideo();

  test(
    'previewTimelineAt started before live edit refuses after edit (deterministic)',
    () async {
      if (lib == null || input == null) {
        fail('STUDIO_MEDIA_LIBRARY / STUDIO_TEST_VIDEO required');
      }
      final root = Directory.systemTemp.createTempSync('preview-live-refuse-');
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
        workspaceId: 'preview-live-refuse',
        mediaLibraryPath: lib,
        mediaRootPath: '${root.path}/media',
      );
      addTearDown(w.close);
      w.openDemo();
      await w.importVideo(
        LocalFileGrant.fromUserSelection(File(input)),
        expectedRevision: w.current.revision,
        acknowledgeVideoOnly: true,
      );
      final id = w.current.toJson()['sequences'][0]['tracks'][0]['items'][0]
          ['id'] as String;
      w.setClipOpacity(id, 0.5, expectedRevision: w.current.revision);
      // Warm path / cache so the in-flight call still suspends on admit await.
      await w.previewTimelineAt(Q.of(0));
      w.clearPreviewProxies();

      final hashBefore = w.current.hash;
      final inflight = w.previewTimelineAt(Q.of(1, 3));
      // Edit synchronously after starting the Future (before awaiting it).
      // Production must have captured liveAtStart before admit's await.
      w.setClipOpacity(id, 0.25, expectedRevision: w.current.revision);
      expect(w.current.hash, isNot(hashBefore));

      await expectLater(
        inflight,
        throwsA(
          isA<StudioException>().having(
            (e) => e.code,
            'code',
            anyOf('PREVIEW_PROJECT_CHANGED', 'PREVIEW_SUPERSEDED'),
          ),
        ),
      );
    },
  );
}
