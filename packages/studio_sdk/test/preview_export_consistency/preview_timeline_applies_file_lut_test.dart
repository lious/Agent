import 'dart:io';

import 'package:sqlite3/sqlite3.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_document/studio_document.dart';
import 'package:studio_sdk/studio_sdk.dart';
import 'package:test/test.dart';

/// Design 3.11 item 9: timeline file LUT must hit the same compositor path for
/// Foundation still preview and encodeS1 export. previewTimelineAt must not
/// return undecorated source pixels while export applies the cube.
const _greenCube = '''
TITLE "all-green"
LUT_3D_SIZE 2
0.0 1.0 0.0
0.0 1.0 0.0
0.0 1.0 0.0
0.0 1.0 0.0
0.0 1.0 0.0
0.0 1.0 0.0
0.0 1.0 0.0
0.0 1.0 0.0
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

void main() {
  final lib = Platform.environment['STUDIO_MEDIA_LIBRARY'];
  final input = Platform.environment['STUDIO_TEST_VIDEO'];

  test(
    'previewTimelineAt applies timeline file LUT same as exportVideo capture',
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
      final seqId = w.current.toJson()['sequences'][0]['id'] as String;
      final json = Map<String, dynamic>.from(w.current.toJson());
      // Program-frame LUT (design 3.11#9): sequence-owned, not clip raster.
      final effects = List<dynamic>.from(json['effects'] as List? ?? const []);
      effects.add({
        'id': '01999999-9999-7999-8999-999999999901',
        'version': '1',
        'owner': {'kind': 'sequence', 'id': seqId},
        'pluginVersion': '1.0.0',
        'enabled': true,
        'keyframes': <dynamic>[],
        'extensions': <String, dynamic>{},
        'type': 'fileLut',
        'parameters': {'cubeText': _greenCube},
      });
      json['effects'] = effects;
      final mutated = ProjectDocument.fromJson(json);
      _rewriteStoredSnapshot('${root.path}/db', mutated);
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
      expect(
        (w.current.toJson()['effects'] as List).any(
          (e) => e['type'] == 'fileLut',
        ),
        isTrue,
      );

      final preview = await w.previewTimelineAt(Q.of(0));
      final exported = await w.exportVideo(
        File('${root.path}/lut.mp4'),
        captureFrames: [0],
      );
      final cap = (exported['preEncoderSamples'] as List).single as Map;
      expect(cap['stage'], 'program-rgba-before-first-encode');
      expect(
        preview.rgba,
        orderedEquals(cap['rgba'] as List),
        reason:
            'design 3.11#9: Foundation still preview must apply the same '
            'timeline file LUT as encodeS1 program frames',
      );
      // Green cube: channel G should dominate vs undecorated source.
      var sumG = 0, sumR = 0;
      for (var i = 0; i < preview.rgba.length; i += 4) {
        sumR += preview.rgba[i] as int;
        sumG += preview.rgba[i + 1] as int;
      }
      expect(sumG, greaterThan(sumR), reason: 'LUT must push toward green');
    },
    skip: lib == null || input == null || !File(lib!).existsSync(),
    timeout: const Timeout(Duration(minutes: 3)),
  );
}
