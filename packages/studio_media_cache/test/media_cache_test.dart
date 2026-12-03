import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:test/test.dart';
import 'package:studio_media_cache/studio_media_cache.dart';
import 'package:studio_media_cache/studio_media_cache_io.dart';

void main() {
  test('wfpeak deterministic versioned min max rms roundtrip and malformed rejection', () {
    final p = WaveformPeaks.fromInterleavedPcm([
      -.5,
      .5,
      0,
      1,
    ], bucketFrames: 2);
    expect(p.minimum, [-.5, 0]);
    expect(p.maximum, [.5, 1]);
    expect(p.rms.first, .5);
    expect(
      WaveformPeaks.decode(p.encode()).encode(),
      orderedEquals(p.encode()),
    );
    expect(
      () => WaveformPeaks.decode([1, 2]),
      throwsA(isA<MediaCacheException>()),
    );
    expect(
      () => WaveformPeaks.fromInterleavedPcm([double.nan]),
      throwsA(isA<MediaCacheException>()),
    );
  });
  test(
    'memory waveform cache isolates source hashes and preserves exact bytes',
    () async {
      final source = MediaCacheSource(
        assetId: 'a',
        sourceHash: 'a' * 64,
        uri: 'not-a-file',
        durationUs: 1000000,
      );
      final other = MediaCacheSource(
        assetId: 'a',
        sourceHash: 'b' * 64,
        uri: 'not-a-file',
        durationUs: 1000000,
      );
      final cache = InMemoryWaveformPeakCache();
      final p = WaveformPeaks.fromInterleavedPcm([-.2, .5]);
      cache.put(source, p);
      expect((await cache.read(source))!.maximum, [.5]);
      expect(await cache.read(other), isNull);
      expect(
        await InMemoryFilmstripCache().read(
          FilmstripRequest(source, frameCount: 2),
        ),
        isNull,
      );
    },
  );
  test('real FFmpeg video PNG and audio wfpeak extraction, disk cache and refusals', () async {
    final root = await Directory.systemTemp.createTemp('studio-cache-test-');
    addTearDown(() => root.delete(recursive: true));
    final path = '${root.path}/fixture.mkv';
    final generated = await Process.run('ffmpeg', [
      '-v',
      'error',
      '-nostdin',
      '-f',
      'lavfi',
      '-i',
      'testsrc2=size=128x72:rate=8:duration=1',
      '-f',
      'lavfi',
      '-i',
      'sine=frequency=440:sample_rate=48000:duration=1',
      '-c:v',
      'mpeg4',
      '-c:a',
      'pcm_s16le',
      '-shortest',
      path,
    ]);
    expect(generated.exitCode, 0, reason: '${generated.stderr}');
    final hash = sha256.convert(await File(path).readAsBytes()).toString();
    final source = MediaCacheSource(
      assetId: 'real',
      sourceHash: hash,
      uri: path,
      durationUs: 1000000,
    );
    final request = FilmstripRequest(source, frameCount: 3, thumbWidth: 64);
    final frames = await FfmpegFilmstripExtractor(
      cacheDirectory: '${root.path}/frames',
    ).read(request);
    expect(frames.length, 3);
    expect(frames.every(isPng), isTrue);
    expect(ByteData.sublistView(frames.first).getUint32(16), 64);
    expect(
      sha256.convert(frames.first).toString(),
      isNot(sha256.convert(frames.last).toString()),
    );
    final again = await FfmpegFilmstripExtractor(
      cacheDirectory: '${root.path}/frames',
      ffmpeg: 'nonexistent-test-binary',
    ).read(request);
    expect(again.first, orderedEquals(frames.first));
    final peaks = await FfmpegWaveformPeakExtractor(
      cacheDirectory: '${root.path}/peaks',
    ).read(source);
    expect(peaks.totalFrames, 48000);
    expect(peaks.channels, 1);
    expect(peaks.maximum.any((v) => v > .1), isTrue);
    expect(peaks.minimum.any((v) => v < -.1), isTrue);
    final disk = Directory('${root.path}/peaks')
        .listSync()
        .whereType<File>()
        .single;
    expect(disk.path, endsWith('.wfpeak'));
    expect(
      WaveformPeaks.decode(await disk.readAsBytes()).encode(),
      orderedEquals(peaks.encode()),
    );
    final saved = await FfmpegWaveformPeakExtractor(
      cacheDirectory: '${root.path}/peaks',
      ffmpeg: 'nonexistent-test-binary',
    ).read(source);
    expect(saved.encode(), orderedEquals(peaks.encode()));
    final missing = MediaCacheSource(
      assetId: 'missing',
      sourceHash: hash,
      uri: '${root.path}/absent',
      durationUs: 1,
    );
    await expectLater(
      FfmpegWaveformPeakExtractor(cacheDirectory: root.path).read(missing),
      throwsA(
        isA<MediaCacheException>().having(
          (e) => e.code,
          'code',
          'MEDIA_OFFLINE',
        ),
      ),
    );
    final wrong = MediaCacheSource(
      assetId: 'wrong',
      sourceHash: '0' * 64,
      uri: path,
      durationUs: 1,
    );
    await expectLater(
      FfmpegFilmstripExtractor(cacheDirectory: root.path)
          .read(FilmstripRequest(wrong, frameCount: 1)),
      throwsA(
        isA<MediaCacheException>().having(
          (e) => e.code,
          'code',
          'SOURCE_HASH_MISMATCH',
        ),
      ),
    );
  }, timeout: const Timeout(Duration(minutes: 2)));
}
