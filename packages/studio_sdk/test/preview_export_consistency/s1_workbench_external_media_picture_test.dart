import 'dart:convert';
import 'dart:io';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_document/program_compositor_contract.dart';
import 'package:studio_sdk/s1_native_cpu_frame_source.dart';
import 'package:studio_sdk/studio_sdk.dart';
import 'package:test/test.dart';

String? _mediaLibrary() {
  final env = Platform.environment['STUDIO_MEDIA_LIBRARY'];
  if (env != null && env.isNotEmpty && File(env).existsSync()) return env;
  const fallback =
      '/workspace/studio-preview-export-consistency-v6-code/native/studio_media/build/libstudio_media.so';
  if (File(fallback).existsSync()) return fallback;
  return null;
}

void main() {
  final lib = _mediaLibrary();

  test(
    'timeline picture preview reads workbench media file when asset blob is null',
    () async {
      if (lib == null) {
        fail('STUDIO_MEDIA_LIBRARY missing');
      }
      final root = Directory.systemTemp.createTempSync('s1-workbench-media-');
      addTearDown(() {
        try {
          root.deleteSync(recursive: true);
        } catch (_) {}
      });

      final clip = File('${root.path}/red.mp4');
      final gen = await Process.run('ffmpeg', [
        '-v',
        'error',
        '-f',
        'lavfi',
        '-i',
        'color=c=red:s=128x72:r=30:d=1',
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

      final w = StudioWorkspace.open(
        profile: AppProfile(
          appId: 'studio',
          region: 'local',
          features: {'project.metadata', 'media.local'},
        ),
        databasePath: '${root.path}/db',
        tenantId: 'local',
        workspaceId: 's1-workbench-media',
        mediaLibraryPath: lib,
        mediaRootPath: '${root.path}/media',
      );
      addTearDown(w.close);
      w.openDemo();

      final json = jsonDecode(
        File('fixtures/project/local-video.json').readAsStringSync(),
      ) as Map<String, dynamic>;
      final asset = (json['assets'] as List).first as Map<String, dynamic>;
      final assetId = asset['id'] as String;
      // Workbench NLE adapter stores imported media without a CAS blob.
      asset['originalBlobHash'] = null;
      asset['externalLocator'] = null;
      asset['status'] = 'missing';
      final doc = ProjectDocument.fromJson(json);
      w.previewAssetUriResolver = (id) => id == assetId ? clip.path : null;

      final frame = await w.previewTimelineDocumentAt(doc, Q.of(0));
      expect(frame.width, greaterThan(0));
      expect(frame.height, greaterThan(0));
      expect(frame.rgba.length, frame.width * frame.height * 4);
      expect(frame.rgba[0], greaterThan(frame.rgba[1]));
      expect(frame.rgba[0], greaterThan(frame.rgba[2]));
      expect((doc.toJson()['assets'] as List).first['status'], 'missing');
      expect((doc.toJson()['assets'] as List).first['originalBlobHash'], isNull);

      final source = S1NativeCpuFrameSource(
        liveDocument: () => doc,
        previewDocumentAt: w.previewTimelineDocumentAt,
        admitPictureSamplingDocument: w.admitWorkbenchMediaForPictureSampling,
      );
      final pixels = await source(
        ProgramCompositorInput(
          snapshot: NormalizedTimelineSnapshot(
            mediaVersionsByClipId: const {},
            captionEntries: const [],
            captionFonts: const [],
            clipGainsByClipId: const {},
            includeEmbeddedAudioInProgramAudio: false,
          ),
          deliveryFrameIndex: 0,
          limiterChoice: const ProgramLimiterChoice(enabled: false),
        ),
      );
      expect(pixels.rgba[0], greaterThan(pixels.rgba[1]));
      expect(pixels.rgba[0], greaterThan(pixels.rgba[2]));
    },
  );

  test(
    'export picture sampling uses enqueue-time media-bin URI, not a later live resolver',
    () async {
      if (lib == null) {
        fail('STUDIO_MEDIA_LIBRARY missing');
      }
      final root = Directory.systemTemp.createTempSync('s1-pinned-picture-uri-');
      addTearDown(() {
        try {
          root.deleteSync(recursive: true);
        } catch (_) {}
      });

      Future<void> colorClip(String path, String color) async {
        final gen = await Process.run('ffmpeg', [
          '-v',
          'error',
          '-f',
          'lavfi',
          '-i',
          'color=c=$color:s=128x72:r=30:d=1',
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
          path,
        ]);
        expect(gen.exitCode, 0, reason: '${gen.stderr}');
      }

      final pinned = '${root.path}/red.mp4';
      final later = '${root.path}/blue.mp4';
      await colorClip(pinned, 'red');
      await colorClip(later, 'blue');

      final w = StudioWorkspace.open(
        profile: AppProfile(
          appId: 'studio',
          region: 'local',
          features: {'project.metadata', 'media.local'},
        ),
        databasePath: '${root.path}/db',
        tenantId: 'local',
        workspaceId: 's1-pinned-picture-uri',
        mediaLibraryPath: lib,
        mediaRootPath: '${root.path}/media',
      );
      addTearDown(w.close);
      w.openDemo();

      final json = jsonDecode(
        File('fixtures/project/local-video.json').readAsStringSync(),
      ) as Map<String, dynamic>;
      final asset = (json['assets'] as List).first as Map<String, dynamic>;
      final assetId = asset['id'] as String;
      asset['originalBlobHash'] = null;
      asset['externalLocator'] = null;
      asset['status'] = 'missing';
      final fixed = Map<String, dynamic>.from(
        jsonDecode(jsonEncode(json)) as Map,
      );
      w.previewAssetUriResolver = (id) => id == assetId ? later : null;

      final source = S1NativeCpuFrameSource(
        liveDocument: () => ProjectDocument.fromJson(json),
        previewDocumentAt: w.previewTimelineDocumentAt,
        admitPictureSamplingDocument: w.admitWorkbenchMediaForPictureSampling,
      );
      final pixels = await source(
        ProgramCompositorInput(
          snapshot: NormalizedTimelineSnapshot(
            mediaVersionsByClipId: const {},
            captionEntries: const [],
            captionFonts: const [],
            clipGainsByClipId: const {},
            includeEmbeddedAudioInProgramAudio: false,
            fixedProjectJson: fixed,
            mediaBinUriByAssetId: {assetId: pinned},
          ),
          deliveryFrameIndex: 0,
          limiterChoice: const ProgramLimiterChoice(enabled: false),
        ),
      );
      expect(
        pixels.rgba[0],
        greaterThan(pixels.rgba[2]),
        reason: 'pinned export media is red; later live resolver is blue',
      );
    },
  );
}
