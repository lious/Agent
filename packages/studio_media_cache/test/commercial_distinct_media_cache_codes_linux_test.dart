import 'package:studio_media_cache/studio_media_cache.dart';
import 'package:test/test.dart';

/// ADR 0598 — distinct Linux media-cache refuse codes (t421u/t422u).
Matcher code(String c) =>
    throwsA(isA<MediaCacheException>().having((e) => e.code, 'code', c));

MediaBinEntry entry(String uri, {String? hash, bool offline = false}) {
  final h = hash ?? ('a' * 64);
  return
    MediaBinEntry(
      source: MediaCacheSource(
        assetId: 'media',
        sourceHash: h,
        uri: uri,
        durationUs: 1000000,
      ),
      name: 'take.mov',
      type: MediaBinType.video,
      offline: offline,
    );
}

void main() {
  test('L0598 EXC.MEDIA_SOURCE_INVALID short hash', () {
    expect(
      () => MediaCacheSource(
        assetId: 'x',
        sourceHash: 'abc',
        uri: 'u',
        durationUs: 1,
      ),
      code('MEDIA_SOURCE_INVALID'),
    );
  });

  test('L0598 EXC.MEDIA_SOURCE_INVALID non-hex hash', () {
    expect(
      () => MediaCacheSource(
        assetId: 'x',
        sourceHash: 'g' * 64,
        uri: 'u',
        durationUs: 1,
      ),
      code('MEDIA_SOURCE_INVALID'),
    );
  });

  test('L0598 EXC.RELINK_IDENTITY_MISMATCH hash differs', () {
    final old = entry('/old', offline: true);
    final candidate = entry('/new', hash: 'b' * 64);
    expect(
      () => const OfflineRelinkService().relink(old, candidate),
      code('RELINK_IDENTITY_MISMATCH'),
    );
  });

  test('L0598 EXC.RELINK_IDENTITY_MISMATCH candidate offline', () {
    final old = entry('/old', offline: true);
    final candidate = entry('/new', offline: true);
    expect(
      () => const OfflineRelinkService().relink(old, candidate),
      code('RELINK_IDENTITY_MISMATCH'),
    );
  });

  test('L0598 EXC.RELINK_IDENTITY_MISMATCH duration differs', () {
    final old = entry('/old', offline: true);
    final candidate = MediaBinEntry(
      source: MediaCacheSource(
        assetId: 'media',
        sourceHash: 'a' * 64,
        uri: '/new',
        durationUs: 2000000,
      ),
      name: 'take.mov',
      type: MediaBinType.video,
    );
    expect(
      () => const OfflineRelinkService().relink(old, candidate),
      code('RELINK_IDENTITY_MISMATCH'),
    );
  });

  test('L0598 EXC.MEDIA_OFFLINE playbackSource original', () {
    final mgr = ProxyMediaManager();
    expect(
      () => mgr.playbackSource(entry('/old', offline: true)),
      code('MEDIA_OFFLINE'),
    );
  });

  test('L0598 EXC.PROXY_NOT_READY half without artifact', () {
    final mgr = ProxyMediaManager()..globalMode = ProxyMode.half;
    expect(() => mgr.playbackSource(entry('/old')), code('PROXY_NOT_READY'));
  });

  test('L0598 EXC.PROXY_UNAVAILABLE generate without generator', () async {
    final mgr = ProxyMediaManager();
    expect(
      () => mgr.generate(entry('/old'), ProxyMode.half),
      throwsA(
        isA<MediaCacheException>().having(
          (e) => e.code,
          'code',
          'PROXY_UNAVAILABLE',
        ),
      ),
    );
  });
}
