import 'dart:io';

import 'package:sqlite3/sqlite3.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_sdk/studio_sdk.dart';
import 'package:test/test.dart';

String? _lib() {
  final env = Platform.environment['STUDIO_MEDIA_LIBRARY'];
  if (env != null && env.isNotEmpty && File(env).existsSync()) return env;
  const fallback =
      '/workspace/studio-preview-export-consistency-v6-code/native/studio_media/build/libstudio_media.so';
  return File(fallback).existsSync() ? fallback : null;
}

void _rewriteCanvas(String dbPath, String projectId, ProjectDocument doc) {
  final db = sqlite3.open(dbPath);
  try {
    db.execute('PRAGMA foreign_keys=OFF');
    db.execute(
      'INSERT OR IGNORE INTO snapshots(ns,hash,json) SELECT ns, ?, ? FROM project_heads WHERE project_id=?',
      [doc.hash, doc.canonicalJson, projectId],
    );
    db.execute(
      'UPDATE project_heads SET snapshot_hash=? WHERE project_id=?',
      [doc.hash, projectId],
    );
  } finally {
    db.dispose();
  }
}

void main() {
  test(
    'exportVideo gate: encodeS1 always on (source≠canvas included)',
    () {
      final src = File('packages/studio_sdk/lib/studio_sdk.dart').readAsStringSync();
      expect(src.contains('const exportUsesNativeRender = false;'), isTrue);
      expect(src.contains('const simpleS1UncompressedEncode = true;'), isTrue);
    },
  );

  test(
    'source≠canvas single-track captureFrames (no remap) from encodeS1 fitted program canvas',
    () async {
      final lib = _lib();
      if (lib == null) fail('native libstudio_media.so required');
      final root =
          Directory.systemTemp.createTempSync('cap-src-canvas-mismatch-');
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
        '-c:v', 'libx264', '-pix_fmt', 'yuv420p', '-an',
        clip.path,
      ]);
      expect(gen.exitCode, 0, reason: '${gen.stderr}');

      var w = StudioWorkspace.open(
        profile: AppProfile(
          appId: 'studio',
          region: 'local',
          features: {'project.metadata', 'media.local'},
        ),
        databasePath: '${root.path}/db',
        tenantId: 'local',
        workspaceId: 'cap-src-mismatch',
        mediaLibraryPath: lib,
        mediaRootPath: '${root.path}/media',
      );
      w.openDemo();
      await w.importVideo(
        LocalFileGrant.fromUserSelection(clip),
        expectedRevision: w.current.revision,
        acknowledgeVideoOnly: true,
      );
      final json = w.current.toJson();
      final pid = w.current.projectId;
      (json['sequences'][0]['canvas'] as Map)['width'] = 720;
      (json['sequences'][0]['canvas'] as Map)['height'] = 1280;
      w.close();
      _rewriteCanvas('${root.path}/db', pid, ProjectDocument.fromJson(json));

      w = StudioWorkspace.open(
        profile: AppProfile(
          appId: 'studio',
          region: 'local',
          features: {'project.metadata', 'media.local'},
        ),
        databasePath: '${root.path}/db',
        tenantId: 'local',
        workspaceId: 'cap-src-mismatch',
        mediaLibraryPath: lib,
        mediaRootPath: '${root.path}/media',
      );
      addTearDown(w.close);
      w.openDemo();
      expect(w.current.toJson()['sequences'][0]['canvas']['width'], 720);

      final out = File('${root.path}/fitted-capture.mp4');
      Object? error;
      Map<String, dynamic>? result;
      try {
        result = await w.exportVideo(out, captureFrames: const [0]);
      } catch (e) {
        error = e;
      }
      expect(
        error,
        isNull,
        reason:
            'source≠canvas + non-empty captureFrames must encodeS1, not refuse. '
            'got: $error',
      );
      expect(result, isNotNull);
      final captures = result!['preEncoderSamples'] as List?;
      expect(captures, isNotNull);
      expect(captures, isNotEmpty);
      final cap0 = captures!.first as Map;
      expect(cap0['stage'], 'program-yuv420-before-first-encode');
      expect(cap0['width'], 720);
      expect(cap0['height'], 1280);
      // Final program frame is YUV420; red center → elevated V, moderate Y.
      final y = List<int>.from(cap0['y'] as List);
      final v = List<int>.from(cap0['v'] as List);
      final cxY = 360 + 640 * 720;
      final cxV = 180 + 320 * 360;
      expect(y[cxY], greaterThan(40), reason: 'center Y for red should not be black');
      expect(v[cxV], greaterThan(140), reason: 'center V for red should be high');
    },
  );
}
