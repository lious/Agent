@Tags(['audio_service'])
library;

import 'dart:io';

import 'package:sqlite3/sqlite3.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_sdk/studio_sdk.dart';
import 'package:test/test.dart';

void _rewrite(String dbPath, ProjectDocument doc) {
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
  test(
    'playTimeline accepts workbench placeholder audio stream ids on a sampling copy',
    () async {
      final root = Directory.systemTemp.createTempSync('play-audio-stream-id-');
      addTearDown(() => root.deleteSync(recursive: true));
      final clip = File('${root.path}/av.mp4');
      final gen = await Process.run('ffmpeg', [
        '-v', 'error',
        '-f', 'lavfi', '-i', 'color=c=blue:s=128x72:r=30:d=1',
        '-f', 'lavfi', '-i', 'sine=frequency=440:sample_rate=48000:duration=1',
        '-vf',
        'setparams=color_primaries=bt709:color_trc=bt709:colorspace=bt709:range=limited',
        '-c:v', 'libx264', '-pix_fmt', 'yuv420p',
        '-c:a', 'aac', '-shortest',
        clip.path,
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
            workspaceId: 'play-audio-stream-id',
            mediaLibraryPath: Platform.environment['STUDIO_MEDIA_LIBRARY'],
            mediaRootPath: '${root.path}/media',
          );

      var w = open();
      w.openDemo();
      await w.importVideo(
        LocalFileGrant.fromUserSelection(clip),
        expectedRevision: w.current.revision,
        acknowledgeVideoOnly: true,
      );
      final d0 = w.current.toJson();
      final videoClipId =
          d0['sequences'][0]['tracks'][0]['items'][0]['id'] as String;
      final audioStreamId = (d0['assets'][0]['streams'] as List)
          .cast<Map>()
          .singleWhere((s) => s['type'] == 'audio')['id'] as String;
      w.edit(
        ExtractAudioClip(videoClipId, audioStreamId),
        expectedRevision: w.current.revision,
      );

      final json = w.current.toJson();
      final asset = (json['assets'] as List).first as Map<String, dynamic>;
      final assetId = asset['id'] as String;
      final placeholderAudioId = '$assetId-audio';
      final audioStream = (asset['streams'] as List)
          .cast<Map>()
          .singleWhere((s) => s['type'] == 'audio');
      final oldAudioId = audioStream['id'] as String;
      audioStream['id'] = placeholderAudioId;
      audioStream['codec'] = 'unknown';
      audioStream['channelLayout'] = 'unknown';
      for (final t in (json['sequences'][0]['tracks'] as List).cast<Map>()) {
        for (final c in (t['items'] as List).cast<Map>()) {
          final src = c['source'];
          if (src is Map && src['streamId'] == oldAudioId) {
            src['streamId'] = placeholderAudioId;
          }
        }
      }
      asset['status'] = 'missing';
      asset['originalBlobHash'] = null;
      (json['blobs'] as List).clear();
      w.close();
      _rewrite('${root.path}/db', ProjectDocument.fromJson(json));

      w = open();
      addTearDown(w.close);
      w.openDemo();
      w.previewAssetUriResolver = (id) => id == assetId ? clip.path : null;

      final play = await w.playTimeline();
      expect(play['snapshotHash'], w.current.hash);
      w.stopTimelinePlayback();
      final stored = (w.current.toJson()['assets'] as List).first as Map;
      expect(stored['status'], 'missing');
      expect(
        (stored['streams'] as List).cast<Map>().any(
              (s) => s['id'] == placeholderAudioId && s['codec'] == 'unknown',
            ),
        isTrue,
      );
    },
  );
}
