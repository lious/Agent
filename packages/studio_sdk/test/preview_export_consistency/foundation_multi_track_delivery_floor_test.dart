@Tags(['audio_service'])
library;

import 'dart:io';
import 'dart:typed_data';

import 'package:sqlite3/sqlite3.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_sdk/s1_native_cpu_frame_source.dart';
import 'package:studio_sdk/studio_sdk.dart';
import 'package:test/test.dart';
import 'package:uuid/uuid.dart';
import '../support/fake_program_yuv420.dart';

String? _mediaLibrary() {
  final env = Platform.environment['STUDIO_MEDIA_LIBRARY'];
  if (env != null && env.isNotEmpty && File(env).existsSync()) return env;
  const fallback =
      '/workspace/studio-preview-export-consistency-v6-code/native/studio_media/build/libstudio_media.so';
  if (File(fallback).existsSync()) return fallback;
  return null;
}

/// 30 fps, 128×72: frames N=0,1 red; N≥2 blue. Content changes across the
/// frame-1 / frame-2 boundary so floor vs tiesToEven is visible.
Future<File> _redThenBlue(Directory root) async {
  final clip = File('${root.path}/red-blue.mp4');
  final gen = await Process.run('ffmpeg', [
    '-v', 'error',
    '-f', 'lavfi',
    '-i', 'color=c=black:s=128x72:r=30:d=1',
    '-vf',
    "geq=r='if(lt(N\\,2)\\,255\\,0)':g=0:b='if(gte(N\\,2)\\,255\\,0)',"
        'setparams=color_primaries=bt709:color_trc=bt709:colorspace=bt709:range=limited',
    '-c:v', 'libx264', '-pix_fmt', 'yuv420p',
    '-color_primaries', 'bt709', '-color_trc', 'bt709',
    '-colorspace', 'bt709', '-color_range', 'tv',
    '-an', clip.path,
  ]);
  expect(gen.exitCode, 0, reason: '${gen.stderr}');
  return clip;
}

Map<String, dynamic> _twoVideoTracks(Map<String, dynamic> json) {
  final d = Map<String, dynamic>.from(json);
  final seq = Map<String, dynamic>.from((d['sequences'] as List).first as Map);
  final tracks = (seq['tracks'] as List)
      .map((t) => Map<String, dynamic>.from(t as Map))
      .toList();
  final videoIdx = tracks.indexWhere((t) => t['kind'] == 'video');
  expect(videoIdx, greaterThanOrEqualTo(0));
  final video = Map<String, dynamic>.from(tracks[videoIdx]);
  final items = (video['items'] as List)
      .map((i) => Map<String, dynamic>.from(i as Map))
      .toList();
  expect(items.length, greaterThanOrEqualTo(2));
  final lower = Map<String, dynamic>.from(video);
  final upper = Map<String, dynamic>.from(video);
  final upperId = const Uuid().v7();
  final lowerItem = Map<String, dynamic>.from(items[0]);
  final upperItem = Map<String, dynamic>.from(items[1]);
  for (final item in [lowerItem, upperItem]) {
    final tr = Map<String, dynamic>.from(item['timelineRange'] as Map);
    tr['start'] = {'n': '0', 'd': 1};
    item['timelineRange'] = tr;
    final sr = Map<String, dynamic>.from(item['sourceRange'] as Map);
    sr['start'] = {'n': '0', 'd': 1};
    item['sourceRange'] = sr;
  }
  lowerItem['trackId'] = lower['id'];
  upperItem['trackId'] = upperId;
  lower['items'] = [lowerItem];
  lower['order'] = 0;
  upper['id'] = upperId;
  upper['name'] = 'Video 2';
  upper['order'] = 1;
  upper['items'] = [upperItem];
  seq['duration'] = Map<String, dynamic>.from(
    lowerItem['timelineRange']['duration'] as Map,
  );
  tracks[videoIdx] = lower;
  tracks.insert(videoIdx + 1, upper);
  seq['tracks'] = tracks;
  d['sequences'] = [seq];
  return d;
}

void _rewriteProject(String dbPath, String projectId, ProjectDocument doc) {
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

bool _isRedDominant(List<int> rgba, int offset) =>
    rgba[offset] > 150 && rgba[offset + 2] < 80;

bool _isBlueDominant(List<int> rgba, int offset) =>
    rgba[offset + 2] > 150 && rgba[offset] < 80;

void main() {
  final lib = _mediaLibrary();

  test(
    'Foundation multi-track preview at mid-frame uses floor delivery index (design 3.5)',
    () async {
      if (lib == null) fail('native libstudio_media.so required');
      final root =
          Directory.systemTemp.createTempSync('foundation-multi-floor-');
      addTearDown(() {
        try {
          root.deleteSync(recursive: true);
        } catch (_) {}
      });

      final clip = await _redThenBlue(root);
      // Two imports of the same changing clip → two tracks after split.
      var w = StudioWorkspace.open(
        profile: AppProfile(
          appId: 'studio',
          region: 'local',
          features: {'project.metadata', 'media.local'},
        ),
        databasePath: '${root.path}/db',
        tenantId: 'local',
        workspaceId: 'foundation-multi-floor',
        mediaLibraryPath: lib,
        mediaRootPath: '${root.path}/media',
      );
      w.openDemo();
      await w.importVideo(
        LocalFileGrant.fromUserSelection(clip),
        expectedRevision: w.current.revision,
        acknowledgeVideoOnly: true,
      );
      await w.importVideo(
        LocalFileGrant.fromUserSelection(clip),
        expectedRevision: w.current.revision,
        acknowledgeVideoOnly: true,
      );

      final twoTrackDoc = ProjectDocument.fromJson(
        _twoVideoTracks(w.current.toJson()),
      );
      final pid = w.current.projectId;
      w.close();
      _rewriteProject('${root.path}/db', pid, twoTrackDoc);

      w = StudioWorkspace.open(
        profile: AppProfile(
          appId: 'studio',
          region: 'local',
          features: {'project.metadata', 'media.local'},
        ),
        databasePath: '${root.path}/db',
        tenantId: 'local',
        workspaceId: 'foundation-multi-floor',
        mediaLibraryPath: lib,
        mediaRootPath: '${root.path}/media',
      );
      addTearDown(w.close);
      w.openDemo();

      final seq = w.current.toJson()['sequences'][0] as Map;
      final fps = FrameRate(seq['frameRate']['n'], seq['frameRate']['d']);
      expect(fps.n, 30);
      expect(fps.d, 1);

      // Midpoint of delivery frame 1 interval [1/30, 2/30): 1.5/30 = 1/20.
      final midFrame1 = Q.of(1, 20);
      final floorIdx = fps.frameIndex(midFrame1, Rounding.floor).toInt();
      final tiesIdx = fps.frameIndex(midFrame1, Rounding.tiesToEven).toInt();
      expect(floorIdx, 1, reason: 'design 3.5: floor stays on frame 1');
      expect(tiesIdx, 2, reason: 'tiesToEven would advance to frame 2');

      final foundation = await w.previewTimelineAt(midFrame1);
      expect(foundation.width, 128);
      expect(foundation.height, 72);

      final source = S1NativeCpuFrameSource(
        liveDocument: () => w.current,
        previewDocumentAt: w.previewTimelineDocumentAt,
      );
      final compositor = S1ProgramCompositor(
        canvasWidth: 128,
        canvasHeight: 72,
        nativeFrameSource: source,
      rgbaToYuv420: fakeProgramRgbaToYuv420,
      yuv420ToDisplayRgba: fakeProgramYuv420ToDisplay,
    );
      Future<ProgramFramePixels> at(int idx) => compositor.composePixels(
            ProgramCompositorInput(
              snapshot: NormalizedTimelineSnapshot(
                mediaVersionsByClipId: const {},
                captionEntries: const [],
                captionFonts: const [],
                clipGainsByClipId: const {},
                includeEmbeddedAudioInProgramAudio: false,
                fixedProjectJson:
                    Map<String, dynamic>.from(w.current.toJson()),
              ),
              deliveryFrameIndex: idx,
              limiterChoice: const ProgramLimiterChoice(enabled: false),
            ),
          );

      final s1Floor = await at(floorIdx);
      final s1Next = await at(tiesIdx);
      final mid = (64) * 4 + (36) * 128 * 4;
      expect(
        _isRedDominant(s1Floor.rgba, mid),
        isTrue,
        reason: 'floor frame 1 must still be red (N<2)',
      );
      expect(
        _isBlueDominant(s1Next.rgba, mid),
        isTrue,
        reason: 'tiesToEven frame 2 must be blue (N≥2)',
      );
      expect(
        Uint8List.fromList(foundation.rgba).sublist(mid, mid + 3),
        equals(s1Floor.rgba.sublist(mid, mid + 3)),
        reason:
            'playhead in second half of frame 1 must show floor delivery frame, '
            'not tiesToEven next frame',
      );
      expect(
        Uint8List.fromList(foundation.rgba).sublist(mid, mid + 3),
        isNot(equals(s1Next.rgba.sublist(mid, mid + 3))),
        reason: 'must not match the next delivery frame when content differs',
      );
    },
  );
}
