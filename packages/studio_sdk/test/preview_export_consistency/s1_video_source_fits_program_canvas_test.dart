import 'dart:convert';
import 'dart:io';

import 'package:sqlite3/sqlite3.dart';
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

/// Repo-root relative fixture; also works when run from packages/studio_sdk.
String _fixturePath(String relative) {
  for (final prefix in ['', '../../']) {
    final f = File('$prefix$relative');
    if (f.existsSync()) return f.path;
  }
  return relative;
}

void main() {
  final lib = _mediaLibrary();

  test(
    'S1 compositor fits a video source smaller than the sequence canvas onto the program canvas',
    () async {
      if (lib == null) {
        fail('STUDIO_MEDIA_LIBRARY missing');
      }
      final root = Directory.systemTemp.createTempSync('s1-video-canvas-fit-');
      addTearDown(() {
        try {
          root.deleteSync(recursive: true);
        } catch (_) {}
      });

      final clip = File('${root.path}/red.mp4');
      final gen = await Process.run('ffmpeg', [
        '-v', 'error',
        '-f', 'lavfi', '-i', 'color=c=red:s=320x180:r=30:d=1',
        '-vf',
        'setparams=color_primaries=bt709:color_trc=bt709:colorspace=bt709:range=limited',
        '-c:v', 'libx264', '-pix_fmt', 'yuv420p',
        '-color_primaries', 'bt709', '-color_trc', 'bt709',
        '-colorspace', 'bt709', '-color_range', 'tv',
        '-an', clip.path,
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
        workspaceId: 's1-video-canvas-fit',
        mediaLibraryPath: lib,
        mediaRootPath: '${root.path}/media',
      );
      addTearDown(w.close);
      w.openDemo();

      final json = jsonDecode(
        File(_fixturePath('fixtures/project/local-video.json')).readAsStringSync(),
      ) as Map<String, dynamic>;
      final asset = (json['assets'] as List).first as Map<String, dynamic>;
      final assetId = asset['id'] as String;
      asset['originalBlobHash'] = null;
      asset['externalLocator'] = null;
      asset['status'] = 'missing';
      // Workbench empty project canvas (ProjectDocument.empty): 720x1280.
      final canvas = (json['sequences'][0] as Map)['canvas'] as Map;
      canvas['width'] = 720;
      canvas['height'] = 1280;
      final doc = ProjectDocument.fromJson(json);
      w.previewAssetUriResolver = (id) => id == assetId ? clip.path : null;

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
      expect(pixels.width, 720);
      expect(pixels.height, 1280);
      List<int> px(int x, int y) {
        final o = (y * 720 + x) * 4;
        return pixels.rgba.sublist(o, o + 4);
      }
      // Top pad is opaque black; centre is the red source.
      expect(px(360, 10).sublist(0, 3), [0, 0, 0]);
      expect(px(360, 10)[3], 255);
      final centre = px(360, 640);
      expect(centre[0], greaterThan(centre[1]));
      expect(centre[0], greaterThan(centre[2]));
    },
  );

  test('SDK exportVideo encodes the fitted program canvas for a smaller video source',
      () async {
    if (lib == null) fail('STUDIO_MEDIA_LIBRARY missing');
    final root = Directory.systemTemp.createTempSync('s1-video-canvas-export-');
    addTearDown(() => root.deleteSync(recursive: true));
    final clip = File('${root.path}/red.mp4');
    final gen = await Process.run('ffmpeg', [
      '-v', 'error',
      '-f', 'lavfi', '-i', 'color=c=red:s=320x180:r=30:d=1',
      '-vf',
      'setparams=color_primaries=bt709:color_trc=bt709:colorspace=bt709:range=limited',
      '-c:v', 'libx264', '-pix_fmt', 'yuv420p', '-an', clip.path,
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
      workspaceId: 's1-video-canvas-export',
      mediaLibraryPath: lib,
      mediaRootPath: '${root.path}/media',
    );
    addTearDown(w.close);
    w.openDemo();
    await w.importVideo(
      LocalFileGrant.fromUserSelection(clip),
      expectedRevision: w.current.revision,
    );
    // Import matched the empty canvas to the source; make the canvas the
    // workbench empty-project portrait canvas 720x1280 by direct store write
    // (test-only; no canvas edit operation exists).
    final json = w.current.toJson();
    final pid = w.current.projectId;
    (json['sequences'][0]['canvas'] as Map)['width'] = 720;
    (json['sequences'][0]['canvas'] as Map)['height'] = 1280;
    w.close();
    final doc = ProjectDocument.fromJson(json);
    final db = sqlite3.open('${root.path}/db');
    db.execute('PRAGMA foreign_keys=OFF');
    db.execute(
      'INSERT OR IGNORE INTO snapshots(ns,hash,json) SELECT ns, ?, ? FROM project_heads WHERE project_id=?',
      [doc.hash, doc.canonicalJson, pid],
    );
    db.execute('UPDATE project_heads SET snapshot_hash=? WHERE project_id=?', [doc.hash, pid]);
    db.dispose();
    final w2 = StudioWorkspace.open(
      profile: AppProfile(
        appId: 'studio',
        region: 'local',
        features: {'project.metadata', 'media.local'},
      ),
      databasePath: '${root.path}/db',
      tenantId: 'local',
      workspaceId: 's1-video-canvas-export',
      mediaLibraryPath: lib,
      mediaRootPath: '${root.path}/media',
    );
    addTearDown(w2.close);
    w2.openDemo();
    expect(w2.current.toJson()['sequences'][0]['canvas']['width'], 720);
    final out = File('${root.path}/out.mp4');
    await w2.exportVideo(out);
    final probe = await Process.run('ffprobe', [
      '-v', 'error', '-select_streams', 'v:0',
      '-show_entries', 'stream=width,height', '-of', 'csv=p=0', out.path,
    ]);
    expect('${probe.stdout}'.trim(), '720,1280');
  });

  test('Foundation still preview previewTimelineAt fits a smaller video source onto the canvas',
      () async {
    if (lib == null) fail('STUDIO_MEDIA_LIBRARY missing');
    final root = Directory.systemTemp.createTempSync('foundation-still-fit-');
    addTearDown(() => root.deleteSync(recursive: true));
    final clip = File('${root.path}/red.mp4');
    final gen = await Process.run('ffmpeg', [
      '-v', 'error',
      '-f', 'lavfi', '-i', 'color=c=red:s=320x180:r=30:d=1',
      '-vf',
      'setparams=color_primaries=bt709:color_trc=bt709:colorspace=bt709:range=limited',
      '-c:v', 'libx264', '-pix_fmt', 'yuv420p', '-an', clip.path,
    ]);
    expect(gen.exitCode, 0, reason: '${gen.stderr}');
    StudioWorkspace open() => StudioWorkspace.open(
          profile: AppProfile(
            appId: 'studio',
            region: 'local',
            features: {'project.metadata', 'media.local'},
          ),
          databasePath: '${root.path}/db',
          tenantId: 'local',
          workspaceId: 'foundation-still-fit',
          mediaLibraryPath: lib,
          mediaRootPath: '${root.path}/media',
        );
    var w = open();
    w.openDemo();
    await w.importVideo(
      LocalFileGrant.fromUserSelection(clip),
      expectedRevision: w.current.revision,
    );
    final json = w.current.toJson();
    final pid = w.current.projectId;
    (json['sequences'][0]['canvas'] as Map)['width'] = 720;
    (json['sequences'][0]['canvas'] as Map)['height'] = 1280;
    w.close();
    final doc = ProjectDocument.fromJson(json);
    final db = sqlite3.open('${root.path}/db');
    db.execute('PRAGMA foreign_keys=OFF');
    db.execute(
      'INSERT OR IGNORE INTO snapshots(ns,hash,json) SELECT ns, ?, ? FROM project_heads WHERE project_id=?',
      [doc.hash, doc.canonicalJson, pid],
    );
    db.execute('UPDATE project_heads SET snapshot_hash=? WHERE project_id=?', [doc.hash, pid]);
    db.dispose();
    w = open();
    w.openDemo();
    final frame = await w.previewTimelineAt(Q.of(0));
    expect(frame.width, 720);
    expect(frame.height, 1280);
    List<int> px(int x, int y) {
      final o = (y * 720 + x) * 4;
      return frame.rgba.sublist(o, o + 4);
    }
    expect(px(360, 10).sublist(0, 3), [0, 0, 0]);
    expect(px(360, 10)[3], 255);
    final centre = px(360, 640);
    expect(centre[0], greaterThan(centre[1]));
    expect(centre[0], greaterThan(centre[2]));
  });

  test(
    'S1 compositor fits a video source larger than the sequence canvas onto the program canvas',
    () async {
      if (lib == null) {
        fail('STUDIO_MEDIA_LIBRARY missing');
      }
      final root = Directory.systemTemp.createTempSync('s1-video-canvas-downscale-');
      addTearDown(() {
        try {
          root.deleteSync(recursive: true);
        } catch (_) {}
      });

      final clip = File('${root.path}/big-red.mp4');
      final gen = await Process.run('ffmpeg', [
        '-v', 'error',
        '-f', 'lavfi', '-i', 'color=c=red:s=1920x1080:r=30:d=1',
        '-vf',
        'setparams=color_primaries=bt709:color_trc=bt709:colorspace=bt709:range=limited',
        '-c:v', 'libx264', '-pix_fmt', 'yuv420p',
        '-color_primaries', 'bt709', '-color_trc', 'bt709',
        '-colorspace', 'bt709', '-color_range', 'tv',
        '-an', clip.path,
      ]);
      expect(gen.exitCode, 0, reason: '${gen.stderr}');

      StudioWorkspace open() => StudioWorkspace.open(
            profile: AppProfile(
              appId: 'studio',
              region: 'local',
              features: {'project.metadata', 'media.local'},
            ),
            databasePath: '${root.path}/db',
            tenantId: 'local',
            workspaceId: 's1-video-canvas-downscale',
            mediaLibraryPath: lib,
            mediaRootPath: '${root.path}/media',
          );

      var w = open();
      w.openDemo();
      await w.importVideo(
        LocalFileGrant.fromUserSelection(clip),
        expectedRevision: w.current.revision,
      );
      final json = w.current.toJson();
      final pid = w.current.projectId;
      (json['sequences'][0]['canvas'] as Map)['width'] = 720;
      (json['sequences'][0]['canvas'] as Map)['height'] = 1280;
      w.close();
      final doc = ProjectDocument.fromJson(json);
      final db = sqlite3.open('${root.path}/db');
      db.execute('PRAGMA foreign_keys=OFF');
      db.execute(
        'INSERT OR IGNORE INTO snapshots(ns,hash,json) SELECT ns, ?, ? FROM project_heads WHERE project_id=?',
        [doc.hash, doc.canonicalJson, pid],
      );
      db.execute(
        'UPDATE project_heads SET snapshot_hash=? WHERE project_id=?',
        [doc.hash, pid],
      );
      db.dispose();

      w = open();
      addTearDown(w.close);
      w.openDemo();

      final source = S1NativeCpuFrameSource(
        liveDocument: () => w.current,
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
      expect(pixels.width, 720);
      expect(pixels.height, 1280);
      List<int> px(int x, int y) {
        final o = (y * 720 + x) * 4;
        return pixels.rgba.sublist(o, o + 4);
      }
      // Landscape into portrait: top/bottom pads, full width.
      expect(px(360, 10).sublist(0, 3), [0, 0, 0]);
      expect(px(360, 10)[3], 255);
      final centre = px(360, 640);
      expect(centre[0], greaterThan(centre[1]));
      expect(centre[0], greaterThan(centre[2]));
    },
  );

}
