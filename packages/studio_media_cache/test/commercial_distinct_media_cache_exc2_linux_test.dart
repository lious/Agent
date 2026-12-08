import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_media_cache/studio_media_cache.dart';
import 'package:test/test.dart';

/// ADR 0602 — more distinct media-cache refuse paths (Linux).
Matcher code(String c) =>
    throwsA(isA<MediaCacheException>().having((e) => e.code, 'code', c));

MediaCacheSource src({String? hash, int dur = 1000000}) {
  final h = hash ?? ('a' * 64);
  return MediaCacheSource(
    assetId: 'asset1',
    sourceHash: h,
    uri: 'file:///tmp/x.mp4',
    durationUs: dur,
  );
}

void main() {
  test('L0602 EXC.FILMSTRIP_REQUEST_INVALID zero frames', () {
    expect(
      () => FilmstripRequest(src(), frameCount: 0),
      code('FILMSTRIP_REQUEST_INVALID'),
    );
  });

  test('L0602 EXC.FILMSTRIP_REQUEST_INVALID too many frames', () {
    expect(
      () => FilmstripRequest(src(), frameCount: 129),
      code('FILMSTRIP_REQUEST_INVALID'),
    );
  });

  test('L0602 EXC.FILMSTRIP_REQUEST_INVALID thumb too small', () {
    expect(
      () => FilmstripRequest(src(), frameCount: 1, thumbWidth: 8),
      code('FILMSTRIP_REQUEST_INVALID'),
    );
  });

  test('L0602 EXC.FILMSTRIP_REQUEST_INVALID thumb too wide', () {
    expect(
      () => FilmstripRequest(src(), frameCount: 1, thumbWidth: 2048),
      code('FILMSTRIP_REQUEST_INVALID'),
    );
  });

  test('L0602 EXC.FILMSTRIP_INVALID non-png put', () {
    final req = FilmstripRequest(src(), frameCount: 1);
    final cache = InMemoryFilmstripCache();
    expect(
      () => cache.put(req, [Uint8List.fromList([1, 2, 3])]),
      code('FILMSTRIP_INVALID'),
    );
  });

  test('L0602 EXC.FILMSTRIP_INVALID frame count mismatch', () {
    final req = FilmstripRequest(src(), frameCount: 2);
    final cache = InMemoryFilmstripCache();
    final png = Uint8List.fromList([137, 80, 78, 71, 13, 10, 26, 10, 0]);
    expect(() => cache.put(req, [png]), code('FILMSTRIP_INVALID'));
  });

  test('L0602 EXC.WFPEAK_INVALID bucketFrames zero', () {
    expect(
      () => WaveformPeaks(
        sampleRate: 48000,
        channels: 1,
        bucketFrames: 0,
        totalFrames: 256,
        minimum: const [0],
        maximum: const [0],
        rms: const [0],
      ),
      code('WFPEAK_INVALID'),
    );
  });

  test('L0602 EXC.WFPEAK_INVALID sampleRate too low', () {
    expect(
      () => WaveformPeaks(
        sampleRate: 100,
        channels: 1,
        bucketFrames: 256,
        totalFrames: 256,
        minimum: const [0],
        maximum: const [0],
        rms: const [0],
      ),
      code('WFPEAK_INVALID'),
    );
  });

  test('L0602 EXC.WFPEAK_INVALID min greater than max', () {
    expect(
      () => WaveformPeaks(
        sampleRate: 48000,
        channels: 1,
        bucketFrames: 256,
        totalFrames: 256,
        minimum: const [0.5],
        maximum: const [0.1],
        rms: const [0.2],
      ),
      code('WFPEAK_INVALID'),
    );
  });

  test('L0602 EXC.WFPEAK_INVALID rms negative', () {
    expect(
      () => WaveformPeaks(
        sampleRate: 48000,
        channels: 1,
        bucketFrames: 256,
        totalFrames: 256,
        minimum: const [-0.1],
        maximum: const [0.1],
        rms: const [-0.01],
      ),
      code('WFPEAK_INVALID'),
    );
  });

  test('L0602 EXC.MEDIA_SOURCE_INVALID bad hash', () {
    expect(
      () => MediaCacheSource(
        assetId: 'a',
        sourceHash: 'not-hex',
        uri: 'file:///x',
        durationUs: 1,
      ),
      code('MEDIA_SOURCE_INVALID'),
    );
  });

  test('L0602 EXC.MEDIA_SOURCE_INVALID zero duration', () {
    expect(
      () => MediaCacheSource(
        assetId: 'a',
        sourceHash: 'a' * 64,
        uri: 'file:///x',
        durationUs: 0,
      ),
      code('MEDIA_SOURCE_INVALID'),
    );
  });

  test('L0602 EXC.MEDIA_SOURCE_INVALID channels over range', () {
    expect(
      () => MediaCacheSource(
        assetId: 'a',
        sourceHash: 'a' * 64,
        uri: 'file:///x',
        durationUs: 1,
        channels: 99,
      ),
      code('MEDIA_SOURCE_INVALID'),
    );
  });

  test('L0602 filmstrip happy put png', () async {
    final req = FilmstripRequest(src(), frameCount: 1);
    final cache = InMemoryFilmstripCache();
    final png = Uint8List.fromList([137, 80, 78, 71, 13, 10, 26, 10, 0]);
    cache.put(req, [png]);
    expect(await cache.read(req), isNotNull);
  });
}
