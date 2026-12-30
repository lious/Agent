import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:studio_document/project_asset_resolver.dart';
import 'package:studio_editor_ui/workbench_session.dart';
import 'package:studio_media_cache/studio_media_cache.dart';
import 'package:studio_media_cache/studio_media_cache_io.dart';


MediaBinEntry _media(
  String id, {
  required String uri,
  required String hash,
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
        uri: uri,
        sourceHash: hash,
        durationUs: 4000000,
      ),
    );

ProxyArtifact _proxy(String uri, String sourceHash, List<int> bytes) =>
    ProxyArtifact(
      uri: uri,
      sourceHash: sourceHash,
      hash: 'proxy-content-hash',
      mode: ProxyMode.half,
      width: 640,
      height: 360,
    );

void main() {
  late Directory temp;
  late String root;
  late Directory cacheDir;

  setUp(() {
    temp = Directory.systemTemp.createTempSync('ga3_proxy_reopen_');
    root = '${temp.path}/projects/d1';
    Directory('$root/originals').createSync(recursive: true);
    cacheDir = Directory('${temp.path}/media-cache/proxies')
      ..createSync(recursive: true);
  });

  tearDown(() {
    if (temp.existsSync()) temp.deleteSync(recursive: true);
  });

  Future<MediaBinEntry> collector(
    MediaBinEntry entry, {
    required String projectRoot,
    bool Function()? isCancelled,
  }) =>
      ProjectSandboxMediaStore(projectRoot: projectRoot)
          .importMediaEntry(entry, isCancelled: isCancelled);

  Future<void> closure({
    required String sourceUri,
    required List<int> proxyBytes,
    required String sourceHash,
  }) async {
    final proxyFile = File('${cacheDir.path}/$sourceHash-half.mkv')
      ..writeAsBytesSync(proxyBytes);
    final s = DesktopWorkbenchSession()..projectRoot = root;
    addTearDown(s.dispose);
    s.putMedia(
      _media(
        'mA',
        uri: sourceUri,
        hash: sourceHash,
        proxies: [_proxy(proxyFile.path, sourceHash, proxyBytes)],
      ),
    );

    expect(s.hasUncollectedExternalMedia, isTrue);
    expect(s.uncollectedExternalMedia.map((e) => e.id), ['mA']);

    final report = await s.collectExternalMedia(collector);
    expect(report.collectedIds, ['mA']);
    expect(report.offlineIds, isEmpty);
    expect(s.hasUncollectedExternalMedia, isFalse);

    final live = s.media.single;
    expect(live.offline, isFalse);
    expect(live.proxies.single.uri, '$root/proxies/$sourceHash-half.mkv');
    expect(File('$root/proxies/$sourceHash-half.mkv').existsSync(), isTrue);

    final saved = s.toProjectJson();
    final savedProxy =
        ((saved['media'] as List).single as Map)['proxies'] as List;
    expect((savedProxy.single as Map)['uri'], 'proxies/$sourceHash-half.mkv');
    expect(ProjectAssetResolver.scanProjectJsonForAbsolutePaths(saved), isEmpty);
    expect(jsonEncode(saved), isNot(contains(cacheDir.path)));

    final reopened = DesktopWorkbenchSession()..projectRoot = root;
    addTearDown(reopened.dispose);
    expect(reopened.restoreProjectJson(saved), isTrue);
    final restored = reopened.media.single;
    expect(restored.proxies, hasLength(1));
    expect(restored.proxies.single.uri, '$root/proxies/$sourceHash-half.mkv');
    expect(File(restored.proxies.single.uri).existsSync(), isTrue);
    expect(File(restored.proxies.single.uri).readAsBytesSync(), proxyBytes);
    expect(restored.offline, isFalse);
  }

  group('T4 uncollectedExternalMedia and save/reopen closure', () {
    test('in-root original with external proxy is collected and survives reopen', () async {
      final origBytes = utf8.encode('original-a');
      final hash = '0edb78421bdc1a76493ffbdf039fbf3f2c0357b6177a3126cbaf39cdacba3369';
      File('$root/originals/a.mp4').writeAsBytesSync(origBytes);
      await closure(
        sourceUri: '$root/originals/a.mp4',
        proxyBytes: utf8.encode('proxy-half-a'),
        sourceHash: hash,
      );
    });

    test('relative originals/a.mp4 source with external proxy is collected and survives reopen', () async {
      final origBytes = utf8.encode('original-a');
      final hash = '0edb78421bdc1a76493ffbdf039fbf3f2c0357b6177a3126cbaf39cdacba3369';
      File('$root/originals/a.mp4').writeAsBytesSync(origBytes);
      await closure(
        sourceUri: 'originals/a.mp4',
        proxyBytes: utf8.encode('proxy-half-rel'),
        sourceHash: hash,
      );
    });

    test('evicted external proxy does not mark a valid original offline', () async {
      final origBytes = utf8.encode('original-b');
      final hash = 'b3770a2dc0d1b6e9f5b3458ab07ddc1abbe8fc87ff0bb588cfe2452aa65e66ad';
      File('$root/originals/b.mp4').writeAsBytesSync(origBytes);
      final s = DesktopWorkbenchSession()..projectRoot = root;
      addTearDown(s.dispose);
      s.putMedia(
        _media(
          'mB',
          uri: '$root/originals/b.mp4',
          hash: hash,
          proxies: [
            _proxy('${cacheDir.path}/evicted-half.mkv', hash, const [9]),
          ],
        ),
      );
      expect(s.hasUncollectedExternalMedia, isTrue);
      final report = await s.collectExternalMedia(collector);
      expect(report.offlineIds, isEmpty);
      expect(report.failedIds, isEmpty);
      expect(report.collectedIds, ['mB']);
      final live = s.media.single;
      expect(live.offline, isFalse);
      expect(File(live.source.uri).existsSync(), isTrue);
      expect(live.source.uri, startsWith('$root/originals/'));
      expect(live.proxies, isEmpty);
      expect(s.hasUncollectedExternalMedia, isFalse);
    });

    test('relative proxy on an in-root original is not treated as uncollected', () {
      final hash = 'c' * 64;
      final s = DesktopWorkbenchSession()..projectRoot = root;
      addTearDown(s.dispose);
      s.putMedia(
        _media(
          'mC',
          uri: '$root/originals/c.mp4',
          hash: hash,
          proxies: [_proxy('proxies/$hash-half.mkv', hash, const [1])],
        ),
      );
      expect(s.hasUncollectedExternalMedia, isFalse);
    });
  });
}
