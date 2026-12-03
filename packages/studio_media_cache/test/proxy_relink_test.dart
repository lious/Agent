import 'dart:io';

import 'package:test/test.dart';
import 'package:studio_media_cache/studio_media_cache.dart';
import 'package:studio_media_cache/studio_media_cache_io.dart';

MediaBinEntry entry({
  String uri = '/old',
  String hash = '',
  bool offline = false,
  String name = 'take.mov',
  MediaBinType type = MediaBinType.video,
}) => MediaBinEntry(
  source: MediaCacheSource(
    assetId: 'asset',
    sourceHash: hash.isEmpty ? 'a' * 64 : hash,
    uri: uri,
    durationUs: 1000000,
  ),
  name: name,
  type: type,
  offline: offline,
  tags: ['hero'],
);

void main() {
  test(
    'offline detection, hash-ranked candidates and relink identity fail closed',
    () async {
      final old = entry();
      final other = entry(hash: 'b' * 64);
      final replacement = entry(uri: '/new');
      final service = OfflineRelinkService();
      expect(
        (await service.detect([old], (_) async => false)).single.offline,
        isTrue,
      );
      final candidates = service.candidates(old, [other, replacement]);
      expect(candidates.first.source.uri, '/new');
      expect(
        () => service.relink(old, other),
        throwsA(isA<MediaCacheException>()),
      );
      final linked = service.relink(old.copyWith(offline: true), replacement);
      expect(linked.id, old.id);
      expect(linked.source.uri, '/new');
      expect(linked.offline, isFalse);
      expect(MediaBinEntry.fromJson(linked.toJson()).toJson(), linked.toJson());
    },
  );
  test('media bin filters compose type, status, keyword and tags', () {
    final bin = MediaBinController();
    final items = [
      entry(),
      entry(type: MediaBinType.audio, name: 'music', offline: true),
    ];
    expect(bin.filter(items).length, 2);
    bin.status = MediaBinStatus.offline;
    expect(bin.filter(items).single.name, 'music');
    bin.type = MediaBinType.video;
    expect(bin.filter(items), isEmpty);
    bin.status = null;
    bin.query = 'TAKE';
    bin.tags = {'hero'};
    expect(bin.filter(items).single.name, 'take.mov');
    bin.tags = {'missing'};
    expect(bin.filter(items), isEmpty);
  });
  test('global and single asset proxy modes preserve original identity', () {
    final old = entry();
    final artifact = ProxyArtifact(
      uri: '/half',
      sourceHash: old.source.sourceHash,
      hash: 'b' * 64,
      mode: ProxyMode.half,
      width: 64,
      height: 36,
    );
    final ready = old.copyWith(proxies: [artifact]);
    final manager = ProxyMediaManager();
    expect(manager.status(old, ProxyMode.half), ProxyStatus.none);
    manager.globalMode = ProxyMode.half;
    expect(manager.playbackSource(ready).uri, '/half');
    expect(
      manager
          .playbackSource(ready.copyWith(proxyOverride: ProxyMode.original))
          .uri,
      '/old',
    );
    expect(old.source.sourceHash, 'a' * 64);
    expect(
      () => manager.playbackSource(old),
      throwsA(isA<MediaCacheException>()),
    );
  });
  test(
    'real half and quarter FFmpeg proxies have decoded dimensions and states',
    () async {
      final root = await Directory.systemTemp.createTemp('proxy-fixture-');
      addTearDown(() => root.delete(recursive: true));
      final file = '${root.path}/original.mkv';
      final generated = await Process.run('ffmpeg', [
        '-v',
        'error',
        '-nostdin',
        '-f',
        'lavfi',
        '-i',
        'testsrc2=size=128x72:rate=8:duration=1',
        '-c:v',
        'mpeg4',
        file,
      ]);
      expect(generated.exitCode, 0, reason: '${generated.stderr}');
      final original = await FfmpegMediaProbe().inspect(file);
      final manager = ProxyMediaManager(
        generator: FfmpegProxyGenerator(cacheDirectory: '${root.path}/derived'),
      );
      for (final mode in [ProxyMode.half, ProxyMode.quarter]) {
        final pending = manager.generate(original, mode);
        expect(manager.status(original, mode), ProxyStatus.generating);
        final proxy = await pending;
        expect(manager.status(original, mode), ProxyStatus.ready);
        expect(proxy.width, mode == ProxyMode.half ? 64 : 32);
        expect(proxy.height, mode == ProxyMode.half ? 36 : 18);
        expect(await File(proxy.uri).exists(), isTrue);
        expect(proxy.sourceHash, original.source.sourceHash);
        expect(
          (await FfmpegMediaProbe().inspect(proxy.uri)).source.durationUs,
          original.source.durationUs,
        );
      }
      final broken = ProxyMediaManager(
        generator: FfmpegProxyGenerator(
          cacheDirectory: root.path,
          ffmpeg: 'nonexistent-test-binary',
        ),
      );
      await expectLater(
        broken.generate(original, ProxyMode.half),
        throwsA(isA<MediaCacheException>()),
      );
      expect(broken.status(original, ProxyMode.half), ProxyStatus.failed);
      expect(await File(file).exists(), isTrue);
    },
    timeout: const Timeout(Duration(minutes: 2)),
  );
}
