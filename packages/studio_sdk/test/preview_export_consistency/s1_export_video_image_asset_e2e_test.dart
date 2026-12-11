import 'dart:io';

import 'package:sqlite3/sqlite3.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_sdk/studio_sdk.dart';
import 'package:test/test.dart';

/// Task 7 S1: full [StudioWorkspace.exportVideo] for image Asset clips.
/// Complements encodeS1 helper tests — those do not prove the exportVideo gate.
/// Does not claim product preview=export consistency.
String? _mediaLibrary() {
  final env = Platform.environment['STUDIO_MEDIA_LIBRARY'];
  if (env != null && env.isNotEmpty && File(env).existsSync()) return env;
  const rebuilt =
      '/workspace/studio-preview-export-consistency-v6-code/native/studio_media/build/libstudio_media.so';
  if (File(rebuilt).existsSync()) return rebuilt;
  return null;
}

void _rewriteStoredSnapshot(String dbPath, ProjectDocument doc) {
  final db = sqlite3.open(dbPath);
  try {
    db.execute('PRAGMA foreign_keys=OFF');
    db.execute(
      'INSERT OR IGNORE INTO snapshots(ns,hash,json) SELECT ns, ?, ? FROM project_heads',
      [doc.hash, doc.canonicalJson],
    );
    db.execute('UPDATE project_heads SET snapshot_hash=?', [doc.hash]);
  } finally {
    db.dispose();
  }
}

void main() {
  final lib = _mediaLibrary();

  test(
    'exportVideo exports a single-track image Asset via encodeS1 (one encode)',
    () async {
      if (lib == null) {
        fail('rebuilt libstudio_media.so not found; set STUDIO_MEDIA_LIBRARY');
      }
      final root = Directory.systemTemp.createTempSync('s1-export-image-e2e-');
      addTearDown(() {
        try {
          root.deleteSync(recursive: true);
        } catch (_) {}
      });

      // Seed a short video so import creates a ready Asset + clip on a video track.
      final mp4 = File('${root.path}/seed.mp4');
      final seed = await Process.run('ffmpeg', [
        '-v',
        'error',
        '-f',
        'lavfi',
        '-i',
        'color=c=red:s=64x64:r=30:d=1',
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
        '-y',
        mp4.path,
      ]);
      expect(seed.exitCode, 0, reason: seed.stderr.toString());

      final png = File('${root.path}/still.png');
      final gen = await Process.run('ffmpeg', [
        '-v',
        'error',
        '-f',
        'lavfi',
        '-i',
        'color=c=white:s=64x64:d=1',
        '-frames:v',
        '1',
        '-y',
        png.path,
      ]);
      expect(gen.exitCode, 0, reason: gen.stderr.toString());
      final pngBytes = png.readAsBytesSync();
      final pngHash = rawBytesHash(pngBytes);

      var w = StudioWorkspace.open(
        profile: AppProfile(
          appId: 'studio',
          region: 'local',
          features: {'project.metadata', 'media.local'},
        ),
        databasePath: '${root.path}/db',
        tenantId: 'local',
        workspaceId: 's1-export-image-e2e',
        mediaLibraryPath: lib,
        mediaRootPath: '${root.path}/media',
      );
      w.openDemo();
      await w.importVideo(
        LocalFileGrant.fromUserSelection(mp4),
        expectedRevision: w.current.revision,
        acknowledgeVideoOnly: true,
      );
      // CAS holds the still; importVideo(PNG) is not the product image-import
      // path (probe timestamps). Put bytes then rewrite Asset to kind=image.
      await w.putVerifiedBlob(pngHash, pngBytes);

      final raw = w.current.toJson();
      final assets = (raw['assets'] as List).cast<Map>();
      final imageAsset = assets.last;
      final assetId = imageAsset['id'] as String;
      imageAsset['kind'] = 'image';
      imageAsset['streams'] = <dynamic>[];
      imageAsset['name'] = 'still.png';
      imageAsset['originalBlobHash'] = pngHash;
      imageAsset['contentFingerprint'] = pngHash;
      final blobs = List<dynamic>.from(raw['blobs'] as List? ?? const []);
      blobs.add({
        'bytes': '${pngBytes.length}',
        'hash': pngHash,
        'mime': 'image/png',
        'packagePath': 'originals/${pngHash.substring(7)}',
        'role': 'original',
      });
      raw['blobs'] = blobs;
      final seq = (raw['sequences'] as List).first as Map;
      seq['duration'] = {'n': '1', 'd': 10};
      for (final track in seq['tracks'] as List) {
        if (track is! Map || track['kind'] != 'video') continue;
        for (final item in (track['items'] as List)) {
          if (item is! Map) continue;
          final source = item['source'];
          if (source is! Map || source['id'] != assetId) continue;
          source['streamId'] = null;
          item['timelineRange'] = {
            'start': {'n': '0', 'd': 1},
            'duration': {'n': '1', 'd': 10},
          };
          item['sourceRange'] = {
            'start': {'n': '0', 'd': 1},
            'duration': {'n': '1', 'd': 10},
          };
          item['timeMap'] = {
            'kind': 'linear',
            'rate': {'n': '1', 'd': 1},
          };
        }
      }
      final mutated = ProjectDocument.fromJson(raw);
      w.close();
      _rewriteStoredSnapshot('${root.path}/db', mutated);

      w = StudioWorkspace.open(
        profile: AppProfile(
          appId: 'studio',
          region: 'local',
          features: {'project.metadata', 'media.local'},
        ),
        databasePath: '${root.path}/db',
        tenantId: 'local',
        workspaceId: 's1-export-image-e2e',
        mediaLibraryPath: lib,
        mediaRootPath: '${root.path}/media',
      );
      addTearDown(w.close);
      w.openDemo();
      expect(
        (w.current.toJson()['assets'] as List).cast<Map>().last['kind'],
        'image',
      );

      final out = File('${root.path}/image-export.mp4');
      final receipt = await w.exportVideo(out);
      expect(out.existsSync(), isTrue, reason: 'exportVideo must write mp4');
      expect(
        receipt['videoReencodedAfterCompose'],
        isFalse,
        reason: 'image Asset exportVideo must encode once via encodeS1',
      );
      final probe = await w.media!.probeAsync(out);
      final v =
          (probe['streams'] as List).singleWhere((s) => s['type'] == 'video');
      expect(v['width'], greaterThan(0));
      expect(v['height'], greaterThan(0));
    },
  );
}
