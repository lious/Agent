import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:studio_media_cache/studio_media_cache.dart';
import 'package:studio_media_cache/studio_media_cache_io.dart';
import 'package:test/test.dart';

MediaCacheSource source({
  String id = 'asset',
  String hash =
      'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',
  String uri = 'fixture',
  int durationUs = 10000000,
  int sampleRate = 48000,
  int channels = 1,
}) => MediaCacheSource(
  assetId: id,
  sourceHash: hash,
  uri: uri,
  durationUs: durationUs,
  sampleRate: sampleRate,
  channels: channels,
);

void main() {
  test('T1 trimmed clip samples inside its source interval, not the file start', () {
    final src = source(durationUs: 10000000);
    final request = FilmstripRequest(
      src,
      frameCount: 4,
      sourceInUs: 4000000,
      sourceSpanUs: 2000000,
    );
    final first = request.sampleTimeUs(0);
    expect(first, greaterThanOrEqualTo(4000000));
    expect(first, lessThan(6000000));
    expect(first, isNot(0));
    for (var i = 0; i < request.frameCount; i++) {
      final t = request.sampleTimeUs(i);
      expect(t, greaterThanOrEqualTo(request.sourceInUs));
      expect(t, lessThan(request.sourceInUs + request.sourceSpanUs));
    }
  });

  test('T2 different sourceInUs values produce different cache keys', () {
    final src = source();
    final a = FilmstripRequest(
      src,
      frameCount: 3,
      sourceInUs: 0,
      sourceSpanUs: 2000000,
    );
    final b = FilmstripRequest(
      src,
      frameCount: 3,
      sourceInUs: 3000000,
      sourceSpanUs: 2000000,
    );
    expect(a.key, isNot(b.key));
    final rate = FilmstripRequest(
      src,
      frameCount: 3,
      sourceInUs: 0,
      sourceSpanUs: 4000000,
    );
    expect(a.key, isNot(rate.key));
  });

  test('T3 stale generation does not replace the current filmstrip result', () {
    final gate = FilmstripGenerationGate();
    final oldGen = gate.begin('clip', 'old');
    final newGen = gate.begin('clip', 'new');
    expect(gate.isCurrent('clip', oldGen, 'old'), isFalse);
    expect(gate.isCurrent('clip', newGen, 'new'), isTrue);
    gate.drop('clip');
    expect(gate.isCurrent('clip', newGen, 'new'), isFalse);
  });

  test('T4 waveform slice follows sourceIn and duration times rate', () {
    final pcm = <double>[
      for (var i = 0; i < 48000 * 4; i++) i < 48000 * 2 ? 0.1 : 0.8,
    ];
    final peaks = WaveformPeaks.fromInterleavedPcm(pcm, sampleRate: 48000);
    final trimmed = peaks.sliceAbsPeaks(sourceInUs: 2000000, sourceSpanUs: 2000000);
    expect(trimmed, isNotEmpty);
    expect(trimmed.every((v) => v > 0.5), isTrue);
    final head = peaks.sliceAbsPeaks(sourceInUs: 0, sourceSpanUs: 2000000);
    expect(head.every((v) => v < 0.3), isTrue);
    final sped = peaks.sliceAbsPeaks(sourceInUs: 0, sourceSpanUs: 4000000);
    expect(sped.length, greaterThan(head.length));
    final encoded = peaks.encode();
    expect(WaveformPeaks.decode(encoded).bucketFrames, 256);
    expect(peaks.pyramid().keys, containsAll([256, 2048, 16384]));
    final v1 = Uint8List.fromList(
      'WFPEAK\n{"version":1,"sampleRate":48000,"channels":1,"bucketFrames":256,"totalFrames":1,"min":[0],"max":[0],"rms":[0]}'
          .codeUnits,
    );
    expect(
      () => WaveformPeaks.decode(v1),
      throwsA(isA<MediaCacheException>()),
    );
  });

  test('T5 source longer than 60s is split into 30s segments within concurrency', () async {
    final root = await Directory.systemTemp.createTemp('d1-wave-');
    addTearDown(() => root.delete(recursive: true));
    final path = '${root.path}/long.wav';
    final generated = await Process.run('ffmpeg', [
      '-v',
      'error',
      '-nostdin',
      '-f',
      'lavfi',
      '-i',
      'sine=frequency=440:sample_rate=48000:duration=62',
      '-c:a',
      'pcm_s16le',
      path,
    ]);
    expect(generated.exitCode, 0, reason: '${generated.stderr}');
    final hash = sha256.convert(await File(path).readAsBytes()).toString();
    final src = source(
      id: 'long',
      hash: hash,
      uri: path,
      durationUs: 62000000,
    );
    final limiter = DerivedMediaLimiter();
    final extractor = FfmpegWaveformPeakExtractor(
      cacheDirectory: '${root.path}/peaks',
      limiter: limiter,
    );
    final peaks = await extractor.read(src);
    expect(peaks.isComplete, isTrue);
    expect(peaks.totalFrames, greaterThan(60 * 48000));
    expect(limiter.peakWaveform, lessThanOrEqualTo(2));
    expect(limiter.peakTotal, lessThanOrEqualTo(4));
    expect(extractor.peakSegmentBufferBytes, lessThanOrEqualTo(32 * 1024 * 1024));
    final segments = (62000000 / waveformSegmentUs).ceil();
    expect(segments, 3);
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('T6 quota LRU keeps pins, reports all-pinned, and leaves originals', () async {
    final root = await Directory.systemTemp.createTemp('d1-quota-');
    addTearDown(() => root.delete(recursive: true));
    final frames = Directory('${root.path}/frames')..createSync();
    final peaks = Directory('${root.path}/peaks')..createSync();
    final proxies = Directory('${root.path}/proxies')..createSync();
    final original = File('${root.path}/original.mov')..writeAsBytesSync(List.filled(32, 7));
    File('${frames.path}/old.bin').writeAsBytesSync(List.filled(80, 1));
    File('${frames.path}/new.bin').writeAsBytesSync(List.filled(80, 2));
    File('${peaks.path}/pin.bin').writeAsBytesSync(List.filled(40, 3));
    final old = File('${frames.path}/old.bin');
    old.setLastModifiedSync(DateTime.now().subtract(const Duration(days: 2)));
    old.setLastAccessedSync(DateTime.now().subtract(const Duration(days: 2)));
    final manager = MediaCacheQuotaManager(
      framesDirectory: frames.path,
      peaksDirectory: peaks.path,
      proxiesDirectory: proxies.path,
      quotaBytes: 150,
      framesSoftLimitBytes: 150,
      peaksSoftLimitBytes: 150,
      proxiesSoftLimitBytes: 150,
    );
    manager.pinEntry('${peaks.path}/pin.bin');
    final cleaned = await manager.enforceQuota();
    expect(cleaned.usage.totalBytes, lessThanOrEqualTo((150 * 0.85).floor()));
    expect(File('${peaks.path}/pin.bin').existsSync(), isTrue);
    expect(old.existsSync(), isFalse);
    expect(original.existsSync(), isTrue);

    File('${frames.path}/a.bin').writeAsBytesSync(List.filled(90, 4));
    manager.pinEntry('${frames.path}/a.bin');
    manager.pinEntry('${frames.path}/new.bin');
    final blocked = await manager.clearUnpinned();
    expect(blocked.blockedByPins, isTrue);
    expect(blocked.message, mediaCacheAllPinnedMessage);
    expect(File('${frames.path}/a.bin').existsSync(), isTrue);
    expect(original.readAsBytesSync(), List.filled(32, 7));
  });

  test('P-003 relink rejects a different hash and export path stays the master', () {
    final original = MediaBinEntry(
      source: source(id: 'bin', durationUs: 1000000),
      name: 'a.mov',
      type: MediaBinType.video,
    );
    final other = MediaBinEntry(
      source: source(
        id: 'other',
        hash:
            'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb',
        durationUs: 1000000,
      ),
      name: 'b.mov',
      type: MediaBinType.video,
    );
    expect(
      () => const OfflineRelinkService().relink(original, other),
      throwsA(
        isA<MediaCacheException>().having(
          (e) => e.code,
          'code',
          'RELINK_IDENTITY_MISMATCH',
        ),
      ),
    );
  });
  test('scheduler starts the playhead segment before later FIFO segments', () async {
    final root = await Directory.systemTemp.createTemp('d1-order-');
    addTearDown(() => root.delete(recursive: true));
    final path = '${root.path}/long.wav';
    final generated = await Process.run('ffmpeg', [
      '-v', 'error', '-nostdin', '-f', 'lavfi',
      '-i', 'sine=frequency=440:sample_rate=48000:duration=62',
      '-c:a', 'pcm_s16le', path,
    ]);
    expect(generated.exitCode, 0, reason: '${generated.stderr}');
    final hash = sha256.convert(await File(path).readAsBytes()).toString();
    final src = source(id: 'long', hash: hash, uri: path, durationUs: 62000000);
    final extractor = FfmpegWaveformPeakExtractor(
      cacheDirectory: '${root.path}/peaks',
      limiter: DerivedMediaLimiter(),
    );
    extractor.hintPlayhead(sourceHash: hash, sourceTimeUs: 45000000);
    final peaks = await extractor.read(src);
    expect(peaks.isComplete, isTrue);
    expect(extractor.segmentStartOrder, isNotEmpty);
    expect(extractor.segmentStartOrder.first, 1);
    final jobs = extractor.scheduler.snapshot().jobs;
    expect(jobs, isNotEmpty);
    expect(
      jobs.every((job) => job.status == BackgroundMediaJobStatus.completed),
      isTrue,
    );
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('cancel stops scheduled waveform segments', () async {
    final root = await Directory.systemTemp.createTemp('d1-cancel-');
    addTearDown(() => root.delete(recursive: true));
    final path = '${root.path}/long.wav';
    final generated = await Process.run('ffmpeg', [
      '-v', 'error', '-nostdin', '-f', 'lavfi',
      '-i', 'sine=frequency=440:sample_rate=48000:duration=62',
      '-c:a', 'pcm_s16le', path,
    ]);
    expect(generated.exitCode, 0, reason: '${generated.stderr}');
    final hash = sha256.convert(await File(path).readAsBytes()).toString();
    final src = source(id: 'long', hash: hash, uri: path, durationUs: 62000000);
    final extractor = FfmpegWaveformPeakExtractor(
      cacheDirectory: '${root.path}/peaks',
      limiter: DerivedMediaLimiter(),
    );
    final pending = extractor.read(src);
    for (var i = 0; i < 200 && extractor.scheduler.snapshot().jobs.isEmpty; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    extractor.cancelSource(hash);
    await expectLater(
      pending,
      throwsA(
        isA<MediaCacheException>().having(
          (e) => e.code,
          'code',
          'PCM_EXTRACTION_CANCELLED',
        ),
      ),
    );
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('failed segment is retried by the scheduler and then fails', () async {
    final root = await Directory.systemTemp.createTemp('d1-retry-');
    addTearDown(() => root.delete(recursive: true));
    final path = '${root.path}/video.mkv';
    final generated = await Process.run('ffmpeg', [
      '-v', 'error', '-nostdin',
      '-f', 'lavfi', '-i', 'testsrc2=size=64x36:rate=5:duration=62',
      '-c:v', 'mpeg4', '-an', path,
    ]);
    expect(generated.exitCode, 0, reason: '${generated.stderr}');
    final hash = sha256.convert(await File(path).readAsBytes()).toString();
    final src = source(id: 'silent', hash: hash, uri: path, durationUs: 62000000);
    final extractor = FfmpegWaveformPeakExtractor(
      cacheDirectory: '${root.path}/peaks',
      limiter: DerivedMediaLimiter(),
    );
    Object? caught;
    try {
      await extractor.read(src);
    } catch (error) {
      caught = error;
    }
    final jobs = extractor.scheduler.snapshot().jobs;
    expect(caught, isA<MediaCacheException>());
    expect(jobs, isNotEmpty);
    expect(jobs.any((job) => job.attempt >= 2), isTrue);
    expect(
      jobs.any((job) => job.status == BackgroundMediaJobStatus.failed),
      isTrue,
    );
    expect(
      jobs.every(
        (job) =>
            job.status == BackgroundMediaJobStatus.failed ||
            job.status == BackgroundMediaJobStatus.canceled,
      ),
      isTrue,
    );
  }, timeout: const Timeout(Duration(minutes: 3)));

  test('quota saved on this machine is loaded by a new manager', () async {
    final root = await Directory.systemTemp.createTemp('d1-quota-save-');
    addTearDown(() => root.delete(recursive: true));
    final frames = Directory('${root.path}/frames')..createSync();
    final manager = MediaCacheQuotaManager(
      framesDirectory: frames.path,
      peaksDirectory: null,
      proxiesDirectory: null,
    );
    await manager.setQuotaBytes(512 * 1024 * 1024);
    final saved = File('${root.path}/media-cache-quota.json');
    expect(saved.existsSync(), isTrue);
    final reloaded = MediaCacheQuotaManager(
      framesDirectory: frames.path,
      peaksDirectory: null,
      proxiesDirectory: null,
    );
    final usage = await reloaded.usage();
    expect(usage.quotaBytes, 512 * 1024 * 1024);
  });

  test('task pin and marked open-project reference survive cleanup', () async {
    final root = await Directory.systemTemp.createTemp('d1-pins-');
    addTearDown(() => root.delete(recursive: true));
    final peaks = Directory('${root.path}/peaks')..createSync();
    final taskFile = File('${peaks.path}/task.wfpeak')..writeAsBytesSync(List.filled(20, 1));
    final projectFile = File('${peaks.path}/project.wfpeak')..writeAsBytesSync(List.filled(20, 2));
    final other = File('${peaks.path}/other.wfpeak')..writeAsBytesSync(List.filled(20, 3));
    final manager = MediaCacheQuotaManager(
      framesDirectory: null,
      peaksDirectory: peaks.path,
      proxiesDirectory: null,
      quotaBytes: 10,
      peaksSoftLimitBytes: 10,
    );
    manager.pinTask(taskFile.path);
    await manager.rememberSource(projectFile.path, 'c' * 64);
    manager.setProjectSourceHashes(['c' * 64]);
    manager.pinEntry(projectFile.path);
    final result = await manager.clearUnpinned();
    expect(taskFile.existsSync(), isTrue);
    expect(projectFile.existsSync(), isTrue);
    expect(other.existsSync(), isFalse);
    expect(result.removedBytes, greaterThan(0));
    manager.unpinTask(taskFile.path);
    await manager.clearUnpinned();
    expect(taskFile.existsSync(), isFalse);
    expect(projectFile.existsSync(), isTrue);
  });

  test('extraction releases the task pin so derived peaks can be cleaned', () async {
    final root = await Directory.systemTemp.createTemp('d1-unpin-');
    addTearDown(() => root.delete(recursive: true));
    final path = '${root.path}/tone.wav';
    final generated = await Process.run('ffmpeg', [
      '-v', 'error', '-nostdin', '-f', 'lavfi',
      '-i', 'sine=frequency=440:sample_rate=48000:duration=1',
      '-c:a', 'pcm_s16le', path,
    ]);
    expect(generated.exitCode, 0, reason: '${generated.stderr}');
    final hash = sha256.convert(await File(path).readAsBytes()).toString();
    final src = source(id: 'tone', hash: hash, uri: path, durationUs: 1000000);
    MediaCacheDirectoryRegistry.reset();
    final extractor = FfmpegWaveformPeakExtractor(cacheDirectory: '${root.path}/peaks');
    await extractor.read(src);
    final manager = MediaCacheDirectoryRegistry.manager! as MediaCacheQuotaManager;
    final before = Directory('${root.path}/peaks').listSync().whereType<File>().where((f) => f.path.endsWith('.wfpeak')).toList();
    expect(before, isNotEmpty);
    await manager.clearUnpinned();
    final after = Directory('${root.path}/peaks').listSync().whereType<File>().where((f) => f.path.endsWith('.wfpeak')).toList();
    expect(after, isEmpty);
    expect(File(path).existsSync(), isTrue);
  });


}
