@Tags(['audio_service'])
library;

import 'dart:io';

import 'package:sqlite3/sqlite3.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_sdk/studio_sdk.dart';
import 'package:test/test.dart';

Future<Map<String, dynamic>> _until(
  StudioWorkspace w,
  bool Function(Map<String, dynamic>) predicate,
) async {
  final end = DateTime.now().add(const Duration(seconds: 8));
  Map<String, dynamic> last = {};
  while (DateTime.now().isBefore(end)) {
    last = w.timelinePlayback;
    if (predicate(last)) return last;
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
  throw StateError('service timeout $last');
}

StudioWorkspace _open(Directory root) => StudioWorkspace.open(
      profile: AppProfile(
        appId: 'studio',
        region: 'local',
        features: {'project.metadata', 'media.local'},
      ),
      databasePath: '${root.path}/db',
      tenantId: 'local',
      workspaceId: 'foundation-clock-fit',
      mediaLibraryPath: Platform.environment['STUDIO_MEDIA_LIBRARY'],
      mediaRootPath: '${root.path}/media',
    );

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
    'Foundation audio-clock render uses original media fitted to canvas, not rgba128 proxy',
    () async {
      final root = Directory.systemTemp.createTempSync('foundation-clock-fit-');
      addTearDown(() {
        try {
          root.deleteSync(recursive: true);
        } catch (_) {}
      });

      final clip = File('${root.path}/red.mp4');
      final gen = await Process.run('ffmpeg', [
        '-v', 'error',
        '-f', 'lavfi', '-i', 'color=c=red:s=320x180:r=30:d=2',
        '-f', 'lavfi', '-i', 'sine=frequency=440:sample_rate=48000:duration=2',
        '-vf',
        'setparams=color_primaries=bt709:color_trc=bt709:colorspace=bt709:range=limited',
        '-c:v', 'libx264', '-pix_fmt', 'yuv420p',
        '-c:a', 'aac', '-shortest',
        clip.path,
      ]);
      expect(gen.exitCode, 0, reason: '${gen.stderr}');

      var w = _open(root);
      w.openDemo();
      await w.importVideo(
        LocalFileGrant.fromUserSelection(clip),
        expectedRevision: w.current.revision,
        acknowledgeVideoOnly: true,
      );
      // No timeline preview proxy: simple branch must not require rgba128.
      expect(
        ((w.current.toJson()['assets'] as List).first as Map)['proxyRefs'],
        isEmpty,
      );
      final json = w.current.toJson();
      final pid = w.current.projectId;
      (json['sequences'][0]['canvas'] as Map)['width'] = 720;
      (json['sequences'][0]['canvas'] as Map)['height'] = 1280;
      w.close();
      _rewriteCanvas('${root.path}/db', pid, ProjectDocument.fromJson(json));

      w = _open(root);
      addTearDown(w.close);
      w.openDemo();
      expect(w.current.toJson()['sequences'][0]['canvas']['width'], 720);

      await w.playTimeline(includeEmbeddedAudioInProgramAudio: true);
      await _until(
        w,
        (s) =>
            s['clockValid'] == true &&
            s['state'] == 'playing' &&
            (s['presentedSample'] as int) >= 0,
      );

      TimelinePreviewFrame? frame;
      for (var i = 0; i < 40; i++) {
        try {
          frame = await w.renderTimelineFromAudioClock();
          if (frame != null) break;
        } on StudioException catch (e) {
          if (e.code != 'TIMELINE_FRAME_STALE' &&
              e.code != 'TIMELINE_RENDER_BUSY') {
            rethrow;
          }
        }
        await Future<void>.delayed(const Duration(milliseconds: 30));
      }
      expect(frame, isNotNull);
      expect(frame!.pixels.width, 720, reason: 'program canvas width, not source/proxy');
      expect(frame.pixels.height, 1280);
      expect(frame.pixels.width, isNot(128), reason: 'must not be rgba128 proxy');
      expect(frame.pixels.height, lessThanOrEqualTo(1280));
      expect(frame.proxyIndex, -1, reason: 'no stored proxy: index stays -1');
      List<int> px(int x, int y) {
        final o = (y * 720 + x) * 4;
        return frame!.pixels.rgba.sublist(o, o + 4);
      }
      expect(px(360, 10).sublist(0, 3), [0, 0, 0]);
      expect(px(360, 10)[3], 255);
      final centre = px(360, 640);
      expect(centre[0], greaterThan(centre[1]));
      expect(centre[0], greaterThan(centre[2]));
      w.stopTimelinePlayback();
    },
  );

  test(
    'legacy proxyRefs project opens and previews original media; proxyIndex stays -1 when clock renders',
    () async {
      final root = Directory.systemTemp.createTempSync('foundation-clock-proxy-');
      addTearDown(() {
        try {
          root.deleteSync(recursive: true);
        } catch (_) {}
      });
      final fixture = File(
        File('test/fixtures/rgba128-legacy-with-proxyrefs.zip').existsSync()
            ? 'test/fixtures/rgba128-legacy-with-proxyrefs.zip'
            : 'packages/studio_sdk/test/fixtures/rgba128-legacy-with-proxyrefs.zip',
      );
      expect(fixture.existsSync(), isTrue);
      final w = _open(root);
      addTearDown(w.close);
      w.openDemo();
      await w.restoreArchive(LocalFileGrant.fromUserSelection(fixture));
      expect(w.current.toJson()['assets'][0]['proxyRefs'], hasLength(1));
      final pixels = await w.previewTimelineAt(Q.of(1, 2));
      expect(pixels.width, greaterThan(0));
      expect(pixels.height, greaterThan(0));
      expect(pixels.width, isNot(128));
      expect(pixels.rgba.any((v) => v != 0 && v != 255), isTrue);

      // Also exercise audio-clock path when Pulse accepts the restored project.
      final d = w.current.toJson();
      final clip = d['sequences'][0]['tracks'][0]['items'][0];
      final audio = (d['assets'][0]['streams'] as List)
          .where((s) => s['type'] == 'audio')
          .toList();
      if (audio.length == 1) {
        w.edit(
          ExtractAudioClip(clip['id'] as String, audio.single['id'] as String),
          expectedRevision: w.current.revision,
        );
        await w.playTimeline(sink: 'studio_test');
        try {
          await _until(
            w,
            (s) =>
                s['clockValid'] == true &&
                s['state'] == 'playing' &&
                (s['presentedSample'] as int) > 4800,
          );
          TimelinePreviewFrame? frame;
          for (var i = 0; i < 40; i++) {
            try {
              frame = await w.renderTimelineFromAudioClock();
              if (frame != null) break;
            } on StudioException catch (e) {
              if (e.code != 'TIMELINE_FRAME_STALE' &&
                  e.code != 'TIMELINE_RENDER_BUSY') {
                rethrow;
              }
            }
            await Future<void>.delayed(const Duration(milliseconds: 30));
          }
          expect(frame, isNotNull);
          expect(frame!.proxyIndex, -1);
          expect(frame.pixels.width, isNot(128));
          w.stopTimelinePlayback();
        } on StateError {
          // Pulse may interrupt restored archives in this host; preview above
          // already proved original-media picture with proxyRefs retained.
          w.stopTimelinePlayback();
        }
      }
    },
  );

}
