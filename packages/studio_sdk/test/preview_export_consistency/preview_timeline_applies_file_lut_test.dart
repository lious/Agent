import 'dart:io';
import 'dart:typed_data';

import 'package:sqlite3/sqlite3.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_sdk/studio_sdk.dart';
import 'package:test/test.dart';
import 'package:uuid/uuid.dart';

/// Non-idempotent: out = 1 - in per channel. Double apply restores source.
const _invertCube = '''
TITLE "invert-rgb"
LUT_3D_SIZE 2
1.0 1.0 1.0
0.0 1.0 1.0
1.0 0.0 1.0
0.0 0.0 1.0
1.0 1.0 0.0
0.0 1.0 0.0
1.0 0.0 0.0
0.0 0.0 0.0
''';

void _rewriteStoredSnapshot(String dbPath, ProjectDocument doc) {
  final db = sqlite3.open(dbPath);
  try {
    db.execute('PRAGMA foreign_keys=OFF');
    final heads = db.select('SELECT project_id, ns FROM project_heads LIMIT 1');
    final projectId = heads.first['project_id'] as String;
    final ns = heads.first['ns'] as String;
    db.execute(
      'INSERT OR IGNORE INTO snapshots(ns,hash,json) VALUES(?,?,?)',
      [ns, doc.hash, doc.canonicalJson],
    );
    db.execute(
      'UPDATE project_heads SET snapshot_hash=? WHERE project_id=?',
      [doc.hash, projectId],
    );
  } finally {
    db.dispose();
  }
}

Map<String, dynamic> _withSequenceFileLut(
  Map<String, dynamic> json,
  String cubeText,
) {
  final out = Map<String, dynamic>.from(json);
  final seqId = out['sequences'][0]['id'] as String;
  final effects = List<dynamic>.from(out['effects'] as List? ?? const []);
  effects.removeWhere(
    (e) => e is Map && isS2FileLutEffectType('${e['type']}'),
  );
  effects.add({
    'id': '01999999-9999-7999-8999-999999999901',
    'version': '1',
    'owner': {'kind': 'sequence', 'id': seqId},
    'pluginVersion': '1.0.0',
    'enabled': true,
    'keyframes': <dynamic>[],
    'extensions': <String, dynamic>{},
    'type': 'fileLut',
    'parameters': {'cubeText': cubeText},
  });
  out['effects'] = effects;
  return out;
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

Future<File> _colorClip(Directory root, String name, String color) async {
  final clip = File('${root.path}/$name.mp4');
  final gen = await Process.run('ffmpeg', [
    '-v', 'error',
    '-f', 'lavfi',
    '-i', 'color=c=$color:s=128x72:r=30:d=1',
    '-vf',
    'setparams=color_primaries=bt709:color_trc=bt709:colorspace=bt709:range=limited',
    '-c:v', 'libx264', '-pix_fmt', 'yuv420p', '-an',
    clip.path,
  ]);
  expect(gen.exitCode, 0, reason: '${gen.stderr}');
  return clip;
}

ProgramFramePixels _asPixels(List rgba, int w, int h) => ProgramFramePixels(
      frame: const ProgramFrame(
        deliveryFrameIndex: 0,
        effectEvaluationId: 'test',
      ),
      width: w,
      height: h,
      rgba: Uint8List.fromList(List<int>.from(rgba)),
    );

void main() {
  final lib = Platform.environment['STUDIO_MEDIA_LIBRARY'];
  final input = Platform.environment['STUDIO_TEST_VIDEO'];

  test(
    'previewTimelineAt applies timeline file LUT once, same as export capture',
    () async {
      final root = Directory.systemTemp.createTempSync('preview-file-lut-');
      addTearDown(() {
        try {
          root.deleteSync(recursive: true);
        } catch (_) {}
      });

      var w = StudioWorkspace.open(
        profile: AppProfile(
          appId: 'studio',
          region: 'local',
          features: {'project.metadata', 'media.local'},
        ),
        databasePath: '${root.path}/db',
        tenantId: 'local',
        workspaceId: 'preview-file-lut',
        mediaLibraryPath: lib,
        mediaRootPath: '${root.path}/media',
      );
      w.openDemo();
      await w.importVideo(
        LocalFileGrant.fromUserSelection(File(input!)),
        expectedRevision: w.current.revision,
        acknowledgeVideoOnly: true,
      );
      final withLut = ProjectDocument.fromJson(
        _withSequenceFileLut(w.current.toJson(), _invertCube),
      );
      _rewriteStoredSnapshot('${root.path}/db', withLut);
      w.close();

      w = StudioWorkspace.open(
        profile: AppProfile(
          appId: 'studio',
          region: 'local',
          features: {'project.metadata', 'media.local'},
        ),
        databasePath: '${root.path}/db',
        tenantId: 'local',
        workspaceId: 'preview-file-lut',
        mediaLibraryPath: lib,
        mediaRootPath: '${root.path}/media',
      );
      addTearDown(w.close);
      w.openDemo();

      final preview = await w.previewTimelineAt(Q.of(0));
      final exported = await w.exportVideo(
        File('${root.path}/lut.mp4'),
        captureFrames: [0],
      );
      final yuvCap = (exported['preEncoderSamples'] as List).single as Map;
      expect(yuvCap['stage'], 'program-yuv420-before-first-encode');
      final cap = (exported['preEncoderRgbaDiagnostic'] as List).single as Map;
      expect(cap['stage'], 'program-rgba-before-first-encode');
      expect(
        preview.rgba,
        orderedEquals(cap['rgba'] as List),
        reason:
            'design 3.11#9: still preview and encodeS1 must share one LUT '
            'evaluation (invert cube is not idempotent)',
      );

      final bareJson = Map<String, dynamic>.from(w.current.toJson());
      (bareJson['effects'] as List).removeWhere(
        (e) => e is Map && isS2FileLutEffectType('${e['type']}'),
      );
      final bare = ProjectDocument.fromJson(bareJson);
      final undecorated = await w.previewTimelineDocumentAt(bare, Q.of(0));
      final once = applyFileLutsFromProjectJson(
        _asPixels(undecorated.rgba, undecorated.width, undecorated.height),
        project: w.current.toJson(),
      );
      expect(
        cap['rgba'],
        orderedEquals(once.rgba),
        reason: 'export capture must equal undecorated + one cube',
      );
      expect(
        preview.rgba,
        orderedEquals(once.rgba),
        reason: 'still preview must equal undecorated + one cube',
      );
    },
    skip: lib == null || input == null || !File(lib!).existsSync(),
    timeout: const Timeout(Duration(minutes: 3)),
  );

  test(
    'multi-track previewTimelineAt + file LUT matches export capture once',
    () async {
      if (lib == null || !File(lib).existsSync()) {
        fail('STUDIO_MEDIA_LIBRARY required');
      }
      final root = Directory.systemTemp.createTempSync('preview-file-lut-mt-');
      addTearDown(() {
        try {
          root.deleteSync(recursive: true);
        } catch (_) {}
      });

      final red = await _colorClip(root, 'red', 'red');
      final blue = await _colorClip(root, 'blue', 'blue');
      var w = StudioWorkspace.open(
        profile: AppProfile(
          appId: 'studio',
          region: 'local',
          features: {'project.metadata', 'media.local'},
        ),
        databasePath: '${root.path}/db',
        tenantId: 'local',
        workspaceId: 'preview-file-lut-mt',
        mediaLibraryPath: lib,
        mediaRootPath: '${root.path}/media',
      );
      w.openDemo();
      await w.importVideo(
        LocalFileGrant.fromUserSelection(red),
        expectedRevision: w.current.revision,
        acknowledgeVideoOnly: true,
      );
      await w.importVideo(
        LocalFileGrant.fromUserSelection(blue),
        expectedRevision: w.current.revision,
        acknowledgeVideoOnly: true,
      );
      final two = _twoVideoTracks(w.current.toJson());
      final withLut = ProjectDocument.fromJson(
        _withSequenceFileLut(two, _invertCube),
      );
      final pid = w.current.projectId;
      w.close();
      final db = sqlite3.open('${root.path}/db');
      try {
        db.execute('PRAGMA foreign_keys=OFF');
        db.execute(
          'INSERT OR IGNORE INTO snapshots(ns,hash,json) SELECT ns, ?, ? FROM project_heads WHERE project_id=?',
          [withLut.hash, withLut.canonicalJson, pid],
        );
        db.execute(
          'UPDATE project_heads SET snapshot_hash=? WHERE project_id=?',
          [withLut.hash, pid],
        );
      } finally {
        db.dispose();
      }

      w = StudioWorkspace.open(
        profile: AppProfile(
          appId: 'studio',
          region: 'local',
          features: {'project.metadata', 'media.local'},
        ),
        databasePath: '${root.path}/db',
        tenantId: 'local',
        workspaceId: 'preview-file-lut-mt',
        mediaLibraryPath: lib,
        mediaRootPath: '${root.path}/media',
      );
      addTearDown(w.close);
      w.openDemo();
      expect(
        ((w.current.toJson()['sequences'][0]['tracks'] as List)
                .where((t) => t is Map && t['kind'] == 'video'))
            .length,
        2,
      );

      final preview = await w.previewTimelineAt(Q.of(0));
      final exported = await w.exportVideo(
        File('${root.path}/mt-lut.mp4'),
        captureFrames: [0],
      );
      final yuvCap = (exported['preEncoderSamples'] as List).single as Map;
      expect(yuvCap['stage'], 'program-yuv420-before-first-encode');
      final cap = (exported['preEncoderRgbaDiagnostic'] as List).single as Map;
      expect(cap['stage'], 'program-rgba-before-first-encode');
      expect(
        preview.rgba,
        orderedEquals(cap['rgba'] as List),
        reason:
            'multi-track still preview and encodeS1 must share one program LUT',
      );

      // Undecorated multi-track stack (no fileLut), then one cube.
      final bareJson = Map<String, dynamic>.from(w.current.toJson());
      (bareJson['effects'] as List).removeWhere(
        (e) => e is Map && isS2FileLutEffectType('${e['type']}'),
      );
      final bare = ProjectDocument.fromJson(bareJson);
      final undecorated = await w.previewTimelineDocumentAt(bare, Q.of(0));
      final once = applyFileLutsFromProjectJson(
        _asPixels(undecorated.rgba, undecorated.width, undecorated.height),
        project: w.current.toJson(),
      );
      expect(
        cap['rgba'],
        orderedEquals(once.rgba),
        reason: 'multi-track export must equal stack + one cube',
      );
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );
}
