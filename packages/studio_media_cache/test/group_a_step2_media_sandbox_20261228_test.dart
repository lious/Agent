import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:studio_media_cache/studio_media_cache.dart';
import 'package:studio_media_cache/studio_media_cache_io.dart';
import 'package:test/test.dart';

MediaBinEntry _makeEntry({
  required String id,
  required String uri,
  required String sourceHash,
}) {
  return MediaBinEntry(
    name: 'clip.mp4',
    type: MediaBinType.video,
    source: MediaCacheSource(
      assetId: id,
      sourceHash: sourceHash,
      uri: uri,
      durationUs: 2000000,
    ),
  );
}

void main() {
  group('Group A Step 2 (T13/T14): ProjectSandboxMediaStore copy verification', () {
    late Directory temp;
    late Directory projectRoot;
    late Directory externalDir;

    setUp(() async {
      temp = await Directory.systemTemp.createTemp('step2_media_sandbox_');
      projectRoot = await Directory('${temp.path}/project').create();
      externalDir = await Directory('${temp.path}/external').create();
    });

    tearDown(() async {
      if (await temp.exists()) {
        await temp.delete(recursive: true);
      }
    });

    test('copies external media with matching SHA-256 and reuses verified target', () async {
      final bytes = utf8.encode('real-video-bytes-1234567890');
      final hash = sha256.convert(bytes).toString();
      final src = File('${externalDir.path}/sample.mp4')..writeAsBytesSync(bytes);
      final sandbox = ProjectSandboxMediaStore(projectRoot: projectRoot.path);

      final imported = await sandbox.importMediaEntry(
        _makeEntry(id: 'm1', uri: src.path, sourceHash: hash),
      );
      expect(imported.source.uri, '${projectRoot.path}/originals/$hash.mp4');
      expect(File(imported.source.uri).readAsBytesSync(), bytes);

      final importedAgain = await sandbox.importMediaEntry(
        _makeEntry(id: 'm1', uri: src.path, sourceHash: hash),
      );
      expect(importedAgain.source.uri, imported.source.uri);
    });

    test('fails and cleans staging when source content does not match registered SHA-256', () async {
      final src = File('${externalDir.path}/tampered.mp4')
        ..writeAsBytesSync(utf8.encode('tampered-bytes'));
      final wrongHash = sha256.convert(utf8.encode('expected-bytes')).toString();
      final sandbox = ProjectSandboxMediaStore(projectRoot: projectRoot.path);

      await expectLater(
        () => sandbox.importMediaEntry(
          _makeEntry(id: 'm1', uri: src.path, sourceHash: wrongHash),
        ),
        throwsA(
          isA<MediaCacheException>().having(
            (e) => e.toString(),
            'toString',
            contains('MEDIA_HASH_MISMATCH'),
          ),
        ),
      );
      final origDir = Directory('${projectRoot.path}/originals');
      if (origDir.existsSync()) {
        expect(origDir.listSync(), isEmpty);
      }
    });

    test('refuses same-length different-content existing target without overwriting it', () async {
      final srcBytes = utf8.encode('AAAA1111BBBB2222');
      final badTargetBytes = utf8.encode('ZZZZ9999YYYY8888');
      expect(srcBytes.length, badTargetBytes.length);

      final hash = sha256.convert(srcBytes).toString();
      final src = File('${externalDir.path}/good.mp4')..writeAsBytesSync(srcBytes);
      final target = File('${projectRoot.path}/originals/$hash.mp4');
      await target.parent.create(recursive: true);
      await target.writeAsBytes(badTargetBytes);

      final sandbox = ProjectSandboxMediaStore(projectRoot: projectRoot.path);
      await expectLater(
        () => sandbox.importMediaEntry(
          _makeEntry(id: 'm1', uri: src.path, sourceHash: hash),
        ),
        throwsA(
          isA<MediaCacheException>().having(
            (e) => e.toString(),
            'toString',
            contains('MEDIA_TARGET_HASH_MISMATCH'),
          ),
        ),
      );
      expect(target.readAsBytesSync(), badTargetBytes);
    });

    test('refuses symlink escaping projectRoot', () async {
      final escapeDir = await Directory('${temp.path}/escape').create();
      await Link('${projectRoot.path}/originals').create(escapeDir.path);
      final srcBytes = utf8.encode('hello-symlink-test');
      final hash = sha256.convert(srcBytes).toString();
      final src = File('${externalDir.path}/sym.mp4')..writeAsBytesSync(srcBytes);

      final sandbox = ProjectSandboxMediaStore(projectRoot: projectRoot.path);
      await expectLater(
        () => sandbox.importMediaEntry(
          _makeEntry(id: 'm1', uri: src.path, sourceHash: hash),
        ),
        throwsA(
          isA<MediaCacheException>().having(
            (e) => e.toString(),
            'toString',
            contains('MEDIA_SYMLINK_ESCAPE'),
          ),
        ),
      );
      expect(escapeDir.listSync(), isEmpty);
    });

    test('cancellation aborts copy and cleans staging file', () async {
      final srcBytes = List<int>.filled(256 * 1024, 42);
      final hash = sha256.convert(srcBytes).toString();
      final src = File('${externalDir.path}/cancel.mp4')..writeAsBytesSync(srcBytes);

      final sandbox = ProjectSandboxMediaStore(projectRoot: projectRoot.path);
      await expectLater(
        () => sandbox.importMediaEntry(
          _makeEntry(id: 'm1', uri: src.path, sourceHash: hash),
          isCancelled: () => true,
        ),
        throwsA(
          isA<MediaCacheException>().having(
            (e) => e.toString(),
            'toString',
            contains('MEDIA_IMPORT_CANCELLED'),
          ),
        ),
      );
      final origDir = Directory('${projectRoot.path}/originals');
      if (origDir.existsSync()) {
        expect(origDir.listSync(), isEmpty);
      }
    });
  });
}
