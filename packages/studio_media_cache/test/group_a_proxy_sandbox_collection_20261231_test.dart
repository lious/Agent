import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:studio_media_cache/studio_media_cache.dart';
import 'package:studio_media_cache/studio_media_cache_io.dart';
import 'package:test/test.dart';

String _sha(List<int> bytes) => sha256.convert(bytes).toString();

MediaBinEntry _entry({
  required String id,
  required String uri,
  required String sourceHash,
  bool offline = false,
  List<ProxyArtifact> proxies = const [],
}) =>
    MediaBinEntry(
      name: '$id.mp4',
      type: MediaBinType.video,
      offline: offline,
      proxies: proxies,
      source: MediaCacheSource(
        assetId: id,
        sourceHash: sourceHash,
        uri: uri,
        durationUs: 2000000,
      ),
    );

ProxyArtifact _proxy(
  String uri, {
  required String sourceHash,
  required String hash,
  ProxyMode mode = ProxyMode.half,
}) =>
    ProxyArtifact(
      uri: uri,
      sourceHash: sourceHash,
      hash: hash,
      mode: mode,
      width: 640,
      height: 360,
    );

Matcher _cacheError(String code) => throwsA(
  isA<MediaCacheException>().having((e) => e.code, 'code', contains(code)),
);

final class _FakeGenerator implements ProxyGeneratorPort {
  _FakeGenerator(this.onGenerate);
  final Future<ProxyArtifact> Function() onGenerate;
  int calls = 0;

  @override
  Future<ProxyArtifact> generate(MediaBinEntry entry, ProxyMode mode) {
    calls++;
    return onGenerate();
  }
}

void main() {
  late Directory temp;
  late Directory projectRoot;
  late Directory cacheDir;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('ga3_proxy_sandbox_');
    projectRoot = await Directory('${temp.path}/project').create();
    cacheDir = await Directory('${temp.path}/media-cache/proxies').create(
      recursive: true,
    );
  });

  tearDown(() async {
    if (await temp.exists()) {
      await temp.delete(recursive: true);
    }
  });

  final sourceHash = _sha(utf8.encode('original-source'));

  group('T1 importProxyArtifact', () {
    test('copies global cache proxy into <projectRoot>/proxies with identical bytes', () async {
      final bytes = utf8.encode('proxy-bytes-half');
      final src = File('${cacheDir.path}/$sourceHash-half.mkv')
        ..writeAsBytesSync(bytes);
      final store = ProjectSandboxMediaStore(projectRoot: projectRoot.path);
      final out = await store.importProxyArtifact(
        _proxy(src.path, sourceHash: sourceHash, hash: _sha(bytes)),
      );
      final expected = '${projectRoot.path}/proxies/$sourceHash-half.mkv';
      expect(out.uri, expected);
      expect(out.sourceHash, sourceHash);
      expect(out.hash, _sha(bytes));
      expect(out.mode, ProxyMode.half);
      expect(out.width, 640);
      expect(out.height, 360);
      expect(File(expected).readAsBytesSync(), bytes);
      expect(_sha(File(expected).readAsBytesSync()), _sha(bytes));
      expect(src.existsSync(), isTrue, reason: 'global cache copy is kept');
    });

    test('decodes file:// and file://localhost/ URIs with percent-encoded spaces', () async {
      final spaced = await Directory('${cacheDir.path}/with space').create();
      final bytes = utf8.encode('proxy-uri-bytes');
      final src = File('${spaced.path}/proxy file.mkv')..writeAsBytesSync(bytes);
      final store = ProjectSandboxMediaStore(projectRoot: projectRoot.path);

      final fileUri = Uri.file(src.path).toString();
      expect(fileUri, contains('%20'));
      final a = await store.importProxyArtifact(
        _proxy(fileUri, sourceHash: sourceHash, hash: _sha(bytes)),
      );
      expect(a.uri, '${projectRoot.path}/proxies/$sourceHash-half.mkv');
      expect(File(a.uri).readAsBytesSync(), bytes);

      final localhostUri = 'file://localhost${Uri.file(src.path).path}';
      expect(localhostUri, startsWith('file://localhost/'));
      expect(localhostUri, contains('%20'));
      final b = await store.importProxyArtifact(
        _proxy(
          localhostUri,
          sourceHash: sourceHash,
          hash: _sha(bytes),
          mode: ProxyMode.quarter,
        ),
      );
      expect(b.uri, '${projectRoot.path}/proxies/$sourceHash-quarter.mkv');
      expect(File(b.uri).readAsBytesSync(), bytes);
    });

    test('regenerated proxy with different content atomically overwrites', () async {
      final first = utf8.encode('first-generation');
      final second = utf8.encode('second-generation-different');
      final src = File('${cacheDir.path}/$sourceHash-half.mkv')
        ..writeAsBytesSync(first);
      final store = ProjectSandboxMediaStore(projectRoot: projectRoot.path);
      await store.importProxyArtifact(
        _proxy(src.path, sourceHash: sourceHash, hash: _sha(first)),
      );
      src.writeAsBytesSync(second);
      final out = await store.importProxyArtifact(
        _proxy(src.path, sourceHash: sourceHash, hash: _sha(second)),
      );
      expect(File(out.uri).readAsBytesSync(), second);
      final leftovers = Directory('${projectRoot.path}/proxies')
          .listSync()
          .where((e) => e.path.contains('.staging.'));
      expect(leftovers, isEmpty);
    });

    test('originals/ still refuses to overwrite on hash mismatch', () async {
      final good = utf8.encode('AAAA1111BBBB2222');
      final bad = utf8.encode('ZZZZ9999YYYY8888');
      final hash = _sha(good);
      final src = File('${temp.path}/good.mp4')..writeAsBytesSync(good);
      final target = File('${projectRoot.path}/originals/$hash.mp4');
      await target.parent.create(recursive: true);
      await target.writeAsBytes(bad);
      final store = ProjectSandboxMediaStore(projectRoot: projectRoot.path);
      await expectLater(
        () => store.importMediaEntry(
          _entry(id: 'm1', uri: src.path, sourceHash: hash),
        ),
        _cacheError('MEDIA_TARGET_HASH_MISMATCH'),
      );
      expect(target.readAsBytesSync(), bad);
    });

    test('missing proxy throws MEDIA_PROXY_SOURCE_ABSENT without MISSING', () async {
      final store = ProjectSandboxMediaStore(projectRoot: projectRoot.path);
      try {
        await store.importProxyArtifact(
          _proxy(
            '${cacheDir.path}/gone.mkv',
            sourceHash: sourceHash,
            hash: _sha(const [1]),
          ),
        );
        fail('expected exception');
      } on MediaCacheException catch (e) {
        expect(e.code, contains('MEDIA_PROXY_SOURCE_ABSENT'));
        expect(e.code, isNot(contains('MISSING')));
        expect(e.toString(), isNot(contains('MISSING')));
      }
      try {
        await store.importProxyArtifact(
          _proxy(
            'file://localhost${cacheDir.path}/gone%20x.mkv',
            sourceHash: sourceHash,
            hash: _sha(const [1]),
          ),
        );
        fail('expected exception');
      } on MediaCacheException catch (e) {
        expect(e.code, contains('MEDIA_PROXY_SOURCE_ABSENT'));
        expect(e.code, isNot(contains('MISSING')));
      }
    });

    test('rejects symlink escape of proxies/ and invalid sourceHash', () async {
      final escape = await Directory('${temp.path}/escape').create();
      await Link('${projectRoot.path}/proxies').create(escape.path);
      final bytes = utf8.encode('symlink-proxy');
      final src = File('${cacheDir.path}/sym.mkv')..writeAsBytesSync(bytes);
      final store = ProjectSandboxMediaStore(projectRoot: projectRoot.path);
      await expectLater(
        () => store.importProxyArtifact(
          _proxy(src.path, sourceHash: sourceHash, hash: _sha(bytes)),
        ),
        _cacheError('MEDIA_SYMLINK_ESCAPE'),
      );
      expect(escape.listSync(), isEmpty);

      await expectLater(
        () => store.importProxyArtifact(
          _proxy(src.path, sourceHash: '../escape', hash: _sha(bytes)),
        ),
        _cacheError('MEDIA_PATH_TRAVERSAL'),
      );
    });

    test('isCancelled cleans up staging files and keeps existing target', () async {
      final big = List<int>.generate(6 * 1024 * 1024, (i) => i % 251);
      final src = File('${cacheDir.path}/big.mkv')..writeAsBytesSync(big);
      final store = ProjectSandboxMediaStore(projectRoot: projectRoot.path);

      await expectLater(
        () => store.importProxyArtifact(
          _proxy(src.path, sourceHash: sourceHash, hash: _sha(big)),
          isCancelled: () => true,
        ),
        _cacheError('MEDIA_IMPORT_CANCELLED'),
      );

      var checks = 0;
      await expectLater(
        () => store.importProxyArtifact(
          _proxy(src.path, sourceHash: sourceHash, hash: _sha(big)),
          isCancelled: () => ++checks > 2,
        ),
        _cacheError('MEDIA_IMPORT_CANCELLED'),
      );
      final proxiesDir = Directory('${projectRoot.path}/proxies');
      if (proxiesDir.existsSync()) {
        expect(
          proxiesDir.listSync().where((e) => e.path.contains('.staging.')),
          isEmpty,
        );
        expect(File('${proxiesDir.path}/$sourceHash-half.mkv').existsSync(), isFalse);
      }
    });
  });

  group('T2 ProjectSandboxProxyGenerator', () {
    test('with projectRoot copies into sandbox and keeps global cache', () async {
      final bytes = utf8.encode('generated-proxy');
      final src = File('${cacheDir.path}/gen.mkv')..writeAsBytesSync(bytes);
      final inner = _FakeGenerator(
        () async => _proxy(src.path, sourceHash: sourceHash, hash: _sha(bytes)),
      );
      final gen = ProjectSandboxProxyGenerator(
        inner: inner,
        projectRootProvider: () => projectRoot.path,
      );
      final out = await gen.generate(
        _entry(id: 'm1', uri: '${projectRoot.path}/originals/a.mp4', sourceHash: sourceHash),
        ProxyMode.half,
      );
      expect(out.uri, '${projectRoot.path}/proxies/$sourceHash-half.mkv');
      expect(File(out.uri).readAsBytesSync(), bytes);
      expect(src.existsSync(), isTrue);
      expect(inner.calls, 1);
    });

    test('without projectRoot returns the global cache artifact', () async {
      final bytes = utf8.encode('generated-proxy');
      final src = File('${cacheDir.path}/gen.mkv')..writeAsBytesSync(bytes);
      for (final root in <String?>[null, '', '   ']) {
        final gen = ProjectSandboxProxyGenerator(
          inner: _FakeGenerator(
            () async => _proxy(src.path, sourceHash: sourceHash, hash: _sha(bytes)),
          ),
          projectRootProvider: () => root,
        );
        final out = await gen.generate(
          _entry(id: 'm1', uri: '/x/a.mp4', sourceHash: sourceHash),
          ProxyMode.half,
        );
        expect(out.uri, src.path);
      }
      expect(Directory('${projectRoot.path}/proxies').existsSync(), isFalse);
    });

    test('draft switch mid-generation never copies into either draft', () async {
      final other = await Directory('${temp.path}/other').create();
      final bytes = utf8.encode('generated-proxy');
      final src = File('${cacheDir.path}/gen.mkv')..writeAsBytesSync(bytes);
      String? current = projectRoot.path;
      final gen = ProjectSandboxProxyGenerator(
        inner: _FakeGenerator(() async {
          current = other.path;
          return _proxy(src.path, sourceHash: sourceHash, hash: _sha(bytes));
        }),
        projectRootProvider: () => current,
      );
      final out = await gen.generate(
        _entry(id: 'm1', uri: '/x/a.mp4', sourceHash: sourceHash),
        ProxyMode.half,
      );
      expect(out.uri, src.path);
      expect(Directory('${projectRoot.path}/proxies').existsSync(), isFalse);
      expect(Directory('${other.path}/proxies').existsSync(), isFalse);
    });
  });

  group('T3 importMediaEntry with proxies', () {
    test('collects external original and external proxy together', () async {
      final origBytes = utf8.encode('original-bytes');
      final origHash = _sha(origBytes);
      final orig = File('${temp.path}/external/clip.mp4');
      await orig.parent.create(recursive: true);
      orig.writeAsBytesSync(origBytes);
      final proxyBytes = utf8.encode('proxy-bytes');
      final proxyFile = File('${cacheDir.path}/$origHash-half.mkv')
        ..writeAsBytesSync(proxyBytes);

      final store = ProjectSandboxMediaStore(projectRoot: projectRoot.path);
      final out = await store.importMediaEntry(
        _entry(
          id: 'm1',
          uri: orig.path,
          sourceHash: origHash,
          proxies: [
            _proxy(proxyFile.path, sourceHash: origHash, hash: _sha(proxyBytes)),
          ],
        ),
      );
      expect(out.source.uri, '${projectRoot.path}/originals/$origHash.mp4');
      expect(out.offline, isFalse);
      expect(out.proxies, hasLength(1));
      expect(out.proxies.single.uri, '${projectRoot.path}/proxies/$origHash-half.mkv');
      expect(File(out.proxies.single.uri).readAsBytesSync(), proxyBytes);
    });

    test('keeps relative and in-root proxies untouched, collects file:// external proxy', () async {
      final inRoot = File('${projectRoot.path}/proxies/inroot-half.mkv');
      await inRoot.parent.create(recursive: true);
      inRoot.writeAsBytesSync(utf8.encode('in-root'));
      final proxyBytes = utf8.encode('external-proxy');
      final ext = File('${cacheDir.path}/ext.mkv')..writeAsBytesSync(proxyBytes);
      final otherHash = _sha(utf8.encode('other'));

      final store = ProjectSandboxMediaStore(projectRoot: projectRoot.path);
      final out = await store.importMediaEntry(
        _entry(
          id: 'm1',
          uri: 'originals/a.mp4',
          sourceHash: sourceHash,
          proxies: [
            _proxy('proxies/already.mkv', sourceHash: sourceHash, hash: _sha(const [1])),
            _proxy(inRoot.path, sourceHash: sourceHash, hash: _sha(utf8.encode('in-root')), mode: ProxyMode.quarter),
            _proxy(Uri.file(ext.path).toString(), sourceHash: otherHash, hash: _sha(proxyBytes), mode: ProxyMode.original),
          ],
        ),
      );
      expect(out.source.uri, 'originals/a.mp4');
      expect(out.proxies.map((p) => p.uri).toList(), [
        'proxies/already.mkv',
        inRoot.path,
        '${projectRoot.path}/proxies/$otherHash-original.mkv',
      ]);
    });

    test('relative or empty source skips originals copy and preserves offline', () async {
      final proxyBytes = utf8.encode('external-proxy');
      final ext = File('${cacheDir.path}/ext.mkv')..writeAsBytesSync(proxyBytes);
      final store = ProjectSandboxMediaStore(projectRoot: projectRoot.path);

      final rel = await store.importMediaEntry(
        _entry(
          id: 'm1',
          uri: 'originals/a.mp4',
          sourceHash: sourceHash,
          proxies: [_proxy(ext.path, sourceHash: sourceHash, hash: _sha(proxyBytes))],
        ),
      );
      expect(rel.source.uri, 'originals/a.mp4');
      expect(rel.offline, isFalse);
      expect(rel.proxies.single.uri, '${projectRoot.path}/proxies/$sourceHash-half.mkv');
      expect(Directory('${projectRoot.path}/originals').existsSync(), isFalse);

      final empty = await store.importMediaEntry(
        _entry(
          id: 'm2',
          uri: '',
          sourceHash: sourceHash,
          offline: true,
          proxies: [_proxy(ext.path, sourceHash: sourceHash, hash: _sha(proxyBytes))],
        ),
      );
      expect(empty.source.uri, '');
      expect(empty.offline, isTrue);
      expect(empty.proxies.single.uri, '${projectRoot.path}/proxies/$sourceHash-half.mkv');
    });

    test('evicted external proxy is dropped gently and original stays online', () async {
      final origBytes = utf8.encode('original-bytes');
      final origHash = _sha(origBytes);
      final orig = File('${temp.path}/external/clip.mp4');
      await orig.parent.create(recursive: true);
      orig.writeAsBytesSync(origBytes);
      final store = ProjectSandboxMediaStore(projectRoot: projectRoot.path);
      final out = await store.importMediaEntry(
        _entry(
          id: 'm1',
          uri: orig.path,
          sourceHash: origHash,
          proxies: [
            _proxy('${cacheDir.path}/evicted.mkv', sourceHash: origHash, hash: _sha(const [2])),
            _proxy('file://localhost${cacheDir.path}/evicted%20two.mkv', sourceHash: origHash, hash: _sha(const [3]), mode: ProxyMode.quarter),
          ],
        ),
      );
      expect(out.source.uri, '${projectRoot.path}/originals/$origHash.mp4');
      expect(out.offline, isFalse);
      expect(out.proxies, isEmpty);
    });

    test('proxy cancellation propagates MEDIA_IMPORT_CANCELLED', () async {
      final proxyBytes = utf8.encode('external-proxy');
      final ext = File('${cacheDir.path}/ext.mkv')..writeAsBytesSync(proxyBytes);
      final store = ProjectSandboxMediaStore(projectRoot: projectRoot.path);
      var calls = 0;
      await expectLater(
        () => store.importMediaEntry(
          _entry(
            id: 'm1',
            uri: 'originals/a.mp4',
            sourceHash: sourceHash,
            proxies: [_proxy(ext.path, sourceHash: sourceHash, hash: _sha(proxyBytes))],
          ),
          isCancelled: () => ++calls > 1,
        ),
        _cacheError('MEDIA_IMPORT_CANCELLED'),
      );
    });
  });
}
