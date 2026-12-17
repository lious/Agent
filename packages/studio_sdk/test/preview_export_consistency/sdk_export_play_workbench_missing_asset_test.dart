import 'dart:io';

import 'package:sqlite3/sqlite3.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_sdk/studio_sdk.dart';
import 'package:test/test.dart';

/// Test-only: the public store APIs refuse a workbench-style missing asset
/// (requireLocalEditingWritable at create/commit), so the stored snapshot is
/// rewritten directly. No production bypass is added.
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

StudioWorkspace _open(Directory root) => StudioWorkspace.open(
      profile: AppProfile(
        appId: 'studio',
        region: 'local',
        features: {'project.metadata', 'media.local'},
      ),
      databasePath: '${root.path}/db',
      tenantId: 'local',
      workspaceId: 'sdk-missing',
      mediaLibraryPath: Platform.environment['STUDIO_MEDIA_LIBRARY'],
      mediaRootPath: '${root.path}/media',
    );

Future<File> _makeAv(Directory root) async {
  final clip = File('${root.path}/av.mp4');
  final gen = await Process.run('ffmpeg', [
    '-v', 'error',
    '-f', 'lavfi', '-i', 'color=c=red:s=128x72:r=30:d=1',
    '-f', 'lavfi', '-i', 'sine=frequency=440:sample_rate=48000:duration=1',
    '-vf',
    'setparams=color_primaries=bt709:color_trc=bt709:colorspace=bt709:range=limited',
    '-c:v', 'libx264', '-pix_fmt', 'yuv420p',
    '-c:a', 'aac', '-shortest',
    clip.path,
  ]);
  expect(gen.exitCode, 0, reason: '${gen.stderr}');
  return clip;
}

/// Import a real AV file, then store it the way the workbench NLE adapter
/// stores media-bin entries: status missing, originalBlobHash null, blobs [].
/// [workbenchStreamFacts] additionally rewrites stream ids / placeholder
/// stream facts like professional_nle_adapter.dart.
Future<({StudioWorkspace w, String assetId, File clip})> _missingWorkbenchAsset(
  Directory root, {
  bool workbenchStreamFacts = false,
}) async {
  final clip = await _makeAv(root);
  var w = _open(root);
  w.openDemo();
  await w.importVideo(
    LocalFileGrant.fromUserSelection(clip),
    expectedRevision: w.current.revision,
    acknowledgeVideoOnly: true,
  );
  final json = w.current.toJson();
  final asset = (json['assets'] as List).first as Map<String, dynamic>;
  final assetId = asset['id'] as String;
  asset['originalBlobHash'] = null;
  asset['status'] = 'missing';
  (json['blobs'] as List).clear();
  if (workbenchStreamFacts) {
    final rename = <String, String>{};
    for (final s in (asset['streams'] as List).cast<Map>()) {
      final old = s['id'] as String;
      final next = '$assetId-${s['type']}';
      rename[old] = next;
      s['id'] = next;
      s['codec'] = 'unknown';
      if (s['type'] == 'video') {
        s['width'] = null;
        s['height'] = null;
        s['pixelFormat'] = null;
        s['color'] = null;
      } else {
        s['channelLayout'] = 'unknown';
      }
    }
    for (final t in (json['sequences'][0]['tracks'] as List)) {
      for (final c in (t['items'] as List)) {
        final src = c['source'];
        if (src is Map && rename.containsKey(src['streamId'])) {
          src['streamId'] = rename[src['streamId']];
        }
      }
    }
  }
  w.close();
  _rewriteStoredSnapshot('${root.path}/db', ProjectDocument.fromJson(json));
  w = _open(root);
  w.openDemo();
  w.previewAssetUriResolver = (id) => id == assetId ? clip.path : null;
  return (w: w, assetId: assetId, clip: clip);
}

void _expectStoredStillMissing(StudioWorkspace w) {
  final asset = (w.current.toJson()['assets'] as List).first as Map;
  expect(asset['status'], 'missing');
  expect(asset['originalBlobHash'], isNull);
  expect(w.current.toJson()['blobs'], isEmpty);
}

void main() {
  test('SDK exportVideo and playTimeline admit a workbench-style missing asset via sampling copy',
      () async {
    final root = Directory.systemTemp.createTempSync('sdk-missing-export-');
    addTearDown(() => root.deleteSync(recursive: true));
    final setup = await _missingWorkbenchAsset(root);
    final w = setup.w;
    addTearDown(w.close);
    _expectStoredStillMissing(w);
    final identityHash = w.current.hash;

    final preview = await w.previewTimelineAt(Q.of(0));
    expect(preview.width, greaterThan(0));

    final receipt = await w.exportVideo(File('${root.path}/out.mp4'));
    expect(File('${root.path}/out.mp4').existsSync(), isTrue);
    expect(receipt['snapshotHash'], identityHash,
        reason: 'sampling copy must not change export revision identity');

    final play = await w.playTimeline(includeEmbeddedAudioInProgramAudio: true);
    expect(play['snapshotHash'], identityHash,
        reason: 'sampling copy must not change playback revision identity');
    w.stopTimelinePlayback();
    _expectStoredStillMissing(w);
  });

  test('SDK exportVideo admits workbench placeholder stream facts on the sampling copy only',
      () async {
    final root = Directory.systemTemp.createTempSync('sdk-missing-streams-');
    addTearDown(() => root.deleteSync(recursive: true));
    final setup = await _missingWorkbenchAsset(root, workbenchStreamFacts: true);
    final w = setup.w;
    addTearDown(w.close);
    final stored = (w.current.toJson()['assets'] as List).first as Map;
    final storedStreams = (stored['streams'] as List).cast<Map>();
    expect(storedStreams.any((s) => s['id'] == '${setup.assetId}-video'), isTrue);
    expect(storedStreams.every((s) => s['codec'] == 'unknown'), isTrue);

    final receipt = await w.exportVideo(File('${root.path}/out.mp4'));
    expect(File('${root.path}/out.mp4').existsSync(), isTrue);
    expect(receipt['snapshotHash'], w.current.hash);
    _expectStoredStillMissing(w);
    final after = ((w.current.toJson()['assets'] as List).first as Map)['streams'] as List;
    expect(after.cast<Map>().every((s) => s['codec'] == 'unknown'), isTrue,
        reason: 'stream facts refresh is sampling-only, never persisted');

    final play = await w.playTimeline(includeEmbeddedAudioInProgramAudio: true);
    expect(play['snapshotHash'], w.current.hash);
    w.stopTimelinePlayback();
    _expectStoredStillMissing(w);
  });
}
