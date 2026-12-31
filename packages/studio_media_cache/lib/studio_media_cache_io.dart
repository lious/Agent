/// Desktop-only external-tool delegate. Never export from the Web-safe library.
library;

export 'src/io/local_whisper_asr_transcriber.dart';
export 'src/io/local_process_vision_tracker.dart';
export 'src/io/local_process_voice_enhancer.dart';
export 'src/io/local_process_portrait_matter.dart';
export 'src/io/ffmpeg_proxy_transcoder.dart';
export 'src/io/ffmpeg_prerender_executor.dart';
export 'src/io/ffmpeg_effect_chain_processor.dart';
export 'src/io/local_process_caption_translator.dart';
export 'src/io/local_process_scene_cut_detector.dart';

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import 'package:studio_interchange/studio_interchange.dart';

import 'studio_media_cache.dart';

Future<void> _verify(MediaCacheSource source) async {
  final file = File(source.uri);
  if (!await file.exists()) throw const MediaCacheException('MEDIA_OFFLINE');
  if ((await sha256.bind(file.openRead()).first).toString() !=
      source.sourceHash) {
    throw const MediaCacheException('SOURCE_HASH_MISMATCH');
  }
}

final class DerivedMediaCancelled implements Exception {
  const DerivedMediaCancelled();
}

/// Filmstrip extractions and waveform segments share this limiter.
/// Filmstrip default concurrency 2, waveform segments 2, total derived 4.
final class DerivedMediaLimiter {
  DerivedMediaLimiter({
    this.filmstripLimit = 2,
    this.waveformLimit = 2,
    this.totalLimit = 4,
  });
  final int filmstripLimit, waveformLimit, totalLimit;
  int filmstripRunning = 0;
  int waveformRunning = 0;
  int peakFilmstrip = 0;
  int peakWaveform = 0;
  int peakTotal = 0;
  final _waiters = <Completer<void>>[];

  int get totalRunning => filmstripRunning + waveformRunning;

  Future<void> acquireFilmstrip() => _acquire(filmstrip: true);
  Future<void> acquireWaveform() => _acquire(filmstrip: false);

  Future<void> _acquire({required bool filmstrip}) async {
    while (true) {
      final kindOk = filmstrip
          ? filmstripRunning < filmstripLimit
          : waveformRunning < waveformLimit;
      if (kindOk && totalRunning < totalLimit) {
        if (filmstrip) {
          filmstripRunning++;
          if (filmstripRunning > peakFilmstrip) peakFilmstrip = filmstripRunning;
        } else {
          waveformRunning++;
          if (waveformRunning > peakWaveform) peakWaveform = waveformRunning;
        }
        if (totalRunning > peakTotal) peakTotal = totalRunning;
        return;
      }
      final waiter = Completer<void>();
      _waiters.add(waiter);
      await waiter.future;
    }
  }

  void releaseFilmstrip() {
    if (filmstripRunning > 0) filmstripRunning--;
    _wake();
  }

  void releaseWaveform() {
    if (waveformRunning > 0) waveformRunning--;
    _wake();
  }

  void _wake() {
    final pending = List<Completer<void>>.of(_waiters);
    _waiters.clear();
    for (final waiter in pending) {
      if (!waiter.isCompleted) waiter.complete();
    }
  }
}

final DerivedMediaLimiter derivedMediaLimiter = DerivedMediaLimiter();

Future<ProcessResult> _run(
  String binary,
  List<String> args, {
  bool Function()? isCancelled,
  int outputLimit = 64000000,
}) async {
  try {
    final process = await Process.start(binary, args);
    Future<List<int>> output() async {
      final bytes = <int>[];
      await for (final chunk in process.stdout) {
        if (isCancelled != null && isCancelled()) {
          process.kill(ProcessSignal.sigkill);
          throw const DerivedMediaCancelled();
        }
        if (bytes.length + chunk.length > outputLimit) {
          process.kill(ProcessSignal.sigkill);
          throw const MediaCacheException('FFMPEG_OUTPUT_LIMIT');
        }
        bytes.addAll(chunk);
      }
      return bytes;
    }

    final values =
        await Future.wait<Object>([
          output(),
          process.stderr
              .transform(const Utf8Decoder(allowMalformed: true))
              .join(),
          process.exitCode,
        ]).timeout(
          const Duration(seconds: 60),
          onTimeout: () {
            process.kill(ProcessSignal.sigkill);
            throw const MediaCacheException('FFMPEG_TIMEOUT');
          },
        );
    final result = ProcessResult(
      process.pid,
      values[2] as int,
      values[0],
      values[1],
    );
    if (result.exitCode != 0) {
      throw const MediaCacheException('FFMPEG_EXTRACTION_FAILED');
    }
    return result;
  } on ProcessException {
    throw const MediaCacheException('FFMPEG_UNAVAILABLE');
  }
}

final class FfmpegFilmstripExtractor implements FilmstripCachePort, FilmstripCancelPort {
  FfmpegFilmstripExtractor({
    required this.cacheDirectory,
    this.ffmpeg = 'ffmpeg',
    DerivedMediaLimiter? limiter,
    this.managedByScheduler = false,
  }) : limiter = limiter ?? derivedMediaLimiter {
    MediaCacheDirectoryRegistry.framesDirectory = cacheDirectory;
    bindRegisteredMediaCacheQuota();
  }
  final String cacheDirectory, ffmpeg;
  final DerivedMediaLimiter limiter;

  /// When true, skips acquiring [DerivedMediaLimiter] because the shared
  /// [BackgroundMediaJobScheduler] / [BackgroundTaskCoordinator] already holds
  /// the resource permit (R4 §3.3).
  final bool managedByScheduler;
  final _cancelled = <String>{};

  void cancel(String requestId) {
    if (requestId.isNotEmpty) _cancelled.add(requestId);
  }

  @override
  void cancelFilmstrip(String requestId) => cancel(requestId);

  /// Fast-path disk cache lookup without acquiring [DerivedMediaLimiter] or
  /// enqueuing work on the shared scheduler. Returns `null` on any cache miss.
  Future<List<Uint8List>?> readCached(FilmstripRequest request) async {
    final root = Directory(cacheDirectory);
    if (!await root.exists()) return null;
    final frames = <Uint8List>[];
    for (var i = 0; i < request.frameCount; i++) {
      final file = File('${root.path}/${request.key}-$i.png');
      if (!await file.exists()) return null;
      final bytes = await file.readAsBytes();
      if (!isPng(bytes)) return null;
      frames.add(bytes);
    }
    return frames;
  }

  @override
  Future<List<Uint8List>> read(FilmstripRequest request) async {
    if (managedByScheduler) {
      return _read(request);
    }
    await limiter.acquireFilmstrip();
    try {
      return await _read(request);
    } finally {
      limiter.releaseFilmstrip();
    }
  }

  Future<List<Uint8List>> _read(FilmstripRequest request) async {
    await _verify(request.source);
    final root = await Directory(cacheDirectory).create(recursive: true);
    final frames = <Uint8List>[];
    bool cancelled() =>
        request.requestId.isNotEmpty && _cancelled.contains(request.requestId);
    for (var i = 0; i < request.frameCount; i++) {
      if (cancelled()) throw const MediaCacheException('FILMSTRIP_CANCELLED');
      final file = File('${root.path}/${request.key}-$i.png');
      final quota = bindRegisteredMediaCacheQuota();
      quota?.pinTask(file.path);
      try {
      if (await file.exists()) {
        final bytes = await file.readAsBytes();
        if (isPng(bytes)) {
          frames.add(bytes);
          await _touch(file);
          continue;
        }
      }
      final time = request.sampleTimeUs(i) / 1e6;
      late final ProcessResult result;
      try {
        result = await _run(ffmpeg, [
          '-v',
          'error',
          '-nostdin',
          '-ss',
          '$time',
          '-i',
          request.source.uri,
          '-frames:v',
          '1',
          '-vf',
          'scale=${request.thumbWidth}:-1',
          '-threads',
          '1',
          '-f',
          'image2pipe',
          '-c:v',
          'png',
          'pipe:1',
        ], isCancelled: cancelled);
      } on DerivedMediaCancelled {
        throw const MediaCacheException('FILMSTRIP_CANCELLED');
      }
      if (cancelled()) throw const MediaCacheException('FILMSTRIP_CANCELLED');
      final bytes = Uint8List.fromList(result.stdout as List<int>);
      if (!isPng(bytes)) throw const MediaCacheException('FILMSTRIP_INVALID');
      final temporary = await File('${file.path}.stage')
          .writeAsBytes(bytes, flush: true);
      await temporary.rename(file.path);
      await quota?.rememberSource(file.path, request.source.sourceHash);
      frames.add(bytes);
      } finally {
        quota?.unpinTask(file.path);
      }
    }
    await bindRegisteredMediaCacheQuota()?.noteWrite();
    return frames;
  }
}

Future<void> _touch(File file) async {
  try {
    await file.setLastAccessed(DateTime.now());
  } catch (_) {
    /* Access time may be unavailable; index timestamp is updated by quota manager. */
  }
}

const int waveformSegmentUs = 30 * 1000000;
const int waveformLongSourceUs = 60 * 1000000;
const int waveformSegmentBufferLimitBytes = 32 * 1024 * 1024;
const int waveformResidentBudgetBytes = 64 * 1024 * 1024;

final class _PeakBuild {
  _PeakBuild(this.totalFrames, this.bucketFrames)
    : count = (totalFrames / bucketFrames).ceil(),
      minimum = List<double>.filled((totalFrames / bucketFrames).ceil(), 0),
      maximum = List<double>.filled((totalFrames / bucketFrames).ceil(), 0),
      rms = List<double>.filled((totalFrames / bucketFrames).ceil(), 0),
      ready = List<bool>.filled((totalFrames / bucketFrames).ceil(), false),
      sumSq = List<double>.filled((totalFrames / bucketFrames).ceil(), 0),
      samples = List<int>.filled((totalFrames / bucketFrames).ceil(), 0);
  final int totalFrames, bucketFrames, count;
  final List<double> minimum, maximum, rms, sumSq;
  final List<bool> ready;
  final List<int> samples;
  int completedSegments = 0;
  int segmentCount = 0;
  bool cancelled = false;

  void addSample(int frame, double value) {
    final bucket = frame ~/ bucketFrames;
    if (bucket < 0 || bucket >= count) return;
    if (samples[bucket] == 0) {
      minimum[bucket] = value;
      maximum[bucket] = value;
    } else {
      if (value < minimum[bucket]) minimum[bucket] = value;
      if (value > maximum[bucket]) maximum[bucket] = value;
    }
    sumSq[bucket] += value * value;
    samples[bucket]++;
  }

  void markRangeReady(int startFrame, int endFrame) {
    if (count == 0) return;
    final start = (startFrame ~/ bucketFrames).clamp(0, count - 1);
    final end = ((endFrame - 1) ~/ bucketFrames).clamp(0, count - 1);
    for (var i = start; i <= end; i++) {
      if (samples[i] == 0) {
        minimum[i] = 0;
        maximum[i] = 0;
        rms[i] = 0;
      } else {
        rms[i] = math.sqrt(sumSq[i] / samples[i]);
      }
      ready[i] = true;
    }
  }

  WaveformPeaks toPeaks({required int sampleRate, required int channels}) {
    return WaveformPeaks(
      sampleRate: sampleRate,
      channels: channels,
      bucketFrames: bucketFrames,
      totalFrames: totalFrames < 1 ? 1 : totalFrames,
      minimum: minimum,
      maximum: maximum,
      rms: [
        for (var i = 0; i < count; i++)
          samples[i] == 0 ? 0 : math.sqrt(sumSq[i] / samples[i]),
      ],
      ready: ready,
    );
  }
}

final class FfmpegWaveformPeakExtractor
    implements WaveformPeakCachePort, WaveformPeakProgressPort {
  FfmpegWaveformPeakExtractor({
    required this.cacheDirectory,
    this.ffmpeg = 'ffmpeg',
    DerivedMediaLimiter? limiter,
    BackgroundMediaJobScheduler? scheduler,
    bool? managedByScheduler,
  }) : limiter = limiter ?? derivedMediaLimiter,
       scheduler =
           scheduler ??
           BackgroundMediaJobScheduler(clock: () => DateTime.now().toUtc()),
       managedByScheduler = managedByScheduler ?? (scheduler != null) {
    MediaCacheDirectoryRegistry.peaksDirectory = cacheDirectory;
    bindRegisteredMediaCacheQuota();
  }
  final String cacheDirectory, ffmpeg;
  final DerivedMediaLimiter limiter;
  final BackgroundMediaJobScheduler scheduler;

  /// When true (or when a shared [scheduler] is injected), skips acquiring
  /// [DerivedMediaLimiter] a second time to avoid double-locking / deadlock (R4 §3.3).
  final bool managedByScheduler;
  final _partial = <String, _PeakBuild>{};
  final _cancelled = <String>{};
  final _playhead = <String, int>{};
  final _visible = <String, ({int startUs, int endUs})>{};
  final segmentStartOrder = <int>[];
  int residentPcmBytes = 0;
  int peakResidentPcmBytes = 0;
  int peakSegmentBufferBytes = 0;

  @override
  void hintPlayhead({required String sourceHash, required int sourceTimeUs}) {
    _playhead[sourceHash] = sourceTimeUs;
  }

  @override
  void hintVisibleRange({
    required String sourceHash,
    required int startUs,
    required int endUs,
  }) {
    _visible[sourceHash] = (startUs: startUs, endUs: endUs);
  }

  void _applySchedulerIdle() {
    final now = DateTime.now().toUtc();
    scheduler.applySignals(
      SchedulerRuntimeSignals(
        isPlaying: false,
        lastActivityAt: now.subtract(const Duration(minutes: 1)),
        now: now,
        batteryLevelPercent: 100,
        isCharging: true,
        thermalState: SchedulerThermalState.nominal,
        availableDiskBudgetBytes: 1 << 40,
      ),
    );
  }

  @override
  void cancelSource(String sourceHash) {
    _cancelled.add(sourceHash);
    final build = _partial[sourceHash];
    if (build != null) build.cancelled = true;
  }

  @override
  WaveformPeaks? peekPartial(MediaCacheSource source) {
    final build = _partial[waveformKey(source)];
    if (build == null || build.completedSegments == 0) return null;
    return build.toPeaks(sampleRate: source.sampleRate, channels: source.channels);
  }

  @override
  double? progressOf(MediaCacheSource source) {
    final build = _partial[waveformKey(source)];
    if (build == null || build.segmentCount == 0) return null;
    return build.completedSegments / build.segmentCount;
  }

  /// Fast-path disk cache lookup without acquiring [DerivedMediaLimiter] or
  /// enqueuing work on the shared scheduler. Returns `null` on cache miss.
  Future<WaveformPeaks?> readCached(MediaCacheSource source) async {
    final file = File('$cacheDirectory/${waveformKey(source)}.wfpeak');
    if (!await file.exists()) return null;
    try {
      final peaks = WaveformPeaks.decode(await file.readAsBytes());
      if (peaks.isComplete) {
        await _touch(file);
        return peaks;
      }
    } on MediaCacheException {
      return null;
    }
    return null;
  }

  @override
  Future<WaveformPeaks> read(MediaCacheSource source) async {
    await _verify(source);
    final root = await Directory(cacheDirectory).create(recursive: true);
    final file = File('${root.path}/${waveformKey(source)}.wfpeak');
    final quota = bindRegisteredMediaCacheQuota();
    quota?.pinTask(file.path);
    try {
    if (await file.exists()) {
      try {
        final peaks = WaveformPeaks.decode(await file.readAsBytes());
        if (peaks.isComplete) {
          await _touch(file);
          return peaks;
        }
      } on MediaCacheException {
        /* Rebuild a corrupt or old-version derived cache, not the source. */
      }
    }
    _cancelled.remove(source.sourceHash);
    final peaks = await _extract(source);
    if (!peaks.isComplete) return peaks;
    final temporary = await File('${file.path}.stage')
        .writeAsBytes(peaks.encode(), flush: true);
    await temporary.rename(file.path);
    await quota?.rememberSource(file.path, source.sourceHash);
    await bindRegisteredMediaCacheQuota()?.noteWrite();
    return peaks;
    } finally {
      quota?.unpinTask(file.path);
    }
  }

  Future<WaveformPeaks> _extract(MediaCacheSource source) async {
    final totalFrames = math.max(
      1,
      (source.durationUs * source.sampleRate / 1e6).round(),
    );
    final build = _PeakBuild(totalFrames, 256);
    final key = waveformKey(source);
    _partial[key] = build;
    final segmented = source.durationUs > waveformLongSourceUs;
    final segmentUs = segmented ? waveformSegmentUs : source.durationUs;
    final segments = <({int index, int startUs, int durationUs})>[];
    for (var start = 0, index = 0; start < source.durationUs; start += segmentUs, index++) {
      final dur = math.min(segmentUs, source.durationUs - start);
      segments.add((index: index, startUs: start, durationUs: dur));
    }
    build.segmentCount = segments.length;
    final hint = _playhead[source.sourceHash];
    final visible = _visible[source.sourceHash];
    final jobs = <String, ({int index, int startUs, int durationUs})>{};
    // Enqueue in source order so equal-priority work stays FIFO.
    for (final segment in segments) {
      final onPlayhead = hint != null &&
          segment.startUs <= hint &&
          hint < segment.startUs + segment.durationUs;
      final inVisible = visible != null &&
          segment.startUs < visible.endUs &&
          segment.startUs + segment.durationUs > visible.startUs;
      final preferred = onPlayhead || inVisible;
      final enqueued = scheduler.enqueue(
        BackgroundMediaJobRequest(
          fingerprint: '$key:${segment.index}',
          priority: preferred
              ? MediaJobPriority.playheadDirtyPrerender
              : MediaJobPriority.projectBackgroundProxy,
          estimatedBytes: waveformSegmentBufferLimitBytes,
          createdAt: DateTime.now().toUtc(),
          sourceId: source.assetId,
          kind: BackgroundTaskKind.waveform,
          distanceToPlayheadMs: onPlayhead
              ? 0
              : inVisible
              ? 1
              : null,
        ),
      );
      jobs[enqueued.job.jobId] = segment;
    }

    final executing = <String>{};
    final failures = <String, Object>{};
    Object? fatal;

    Future<void> runJob(String jobId) async {
      final segment = jobs[jobId]!;
      segmentStartOrder.add(segment.index);
      if (!managedByScheduler) {
        await limiter.acquireWaveform();
      }
      try {
        if (build.cancelled || _cancelled.contains(source.sourceHash)) {
          final current = scheduler.job(jobId);
          if (current != null && current.status.isActive) {
            scheduler.cancel(jobId);
          }
          return;
        }
        await _decodeSegment(source, build, segment.startUs, segment.durationUs);
        final current = scheduler.job(jobId);
        if (current != null && current.status == BackgroundMediaJobStatus.running) {
          scheduler.complete(jobId);
        }
        build.completedSegments++;
      } catch (error) {
        final current = scheduler.job(jobId);
        if (build.cancelled || _cancelled.contains(source.sourceHash)) {
          if (current != null && current.status.isActive) scheduler.cancel(jobId);
          return;
        }
        if (current != null && current.status == BackgroundMediaJobStatus.running) {
          if (current.attempt < 2) {
            scheduler.scheduleRetry(
              jobId,
              nextRetryAt: DateTime.now().toUtc(),
              errorMessage: '$error',
            );
          } else {
            scheduler.fail(jobId, '$error');
            fatal = error;
          }
        } else {
          fatal = error;
        }
        failures[jobId] = error;
      } finally {
        if (!managedByScheduler) {
          limiter.releaseWaveform();
        }
        executing.remove(jobId);
      }
    }

    while (true) {
      final cancelled = build.cancelled || _cancelled.contains(source.sourceHash);
      if (cancelled) {
        for (final jobId in jobs.keys) {
          final current = scheduler.job(jobId);
          if (current != null && current.status.isActive) {
            scheduler.cancel(jobId);
          }
        }
      }
      _applySchedulerIdle();
      if (!cancelled && fatal == null) {
        for (final job in scheduler.snapshot().jobs) {
          if (!jobs.containsKey(job.jobId)) continue;
          if (job.status != BackgroundMediaJobStatus.running) continue;
          if (executing.contains(job.jobId)) continue;
          executing.add(job.jobId);
          unawaited(runJob(job.jobId));
        }
      }
      final pending = jobs.keys.any((jobId) {
        final current = scheduler.job(jobId);
        return current != null && current.status.isActive;
      });
      if (executing.isEmpty && (!pending || cancelled || fatal != null)) break;
      await Future<void>.delayed(const Duration(milliseconds: 8));
    }
    if (build.cancelled || _cancelled.contains(source.sourceHash)) {
      throw const MediaCacheException('PCM_EXTRACTION_CANCELLED');
    }
    if (fatal != null) {
      for (final jobId in jobs.keys) {
        final current = scheduler.job(jobId);
        if (current != null && current.status.isActive) {
          scheduler.cancel(jobId);
        }
      }
      if (fatal is MediaCacheException) throw fatal!;
      throw const MediaCacheException('FFMPEG_EXTRACTION_FAILED');
    }

    return build.toPeaks(
      sampleRate: source.sampleRate,
      channels: source.channels,
    );
  }

  Future<void> _decodeSegment(
    MediaCacheSource source,
    _PeakBuild build,
    int startUs,
    int durationUs,
  ) async {
    final bytesPerSecond = source.sampleRate * source.channels * 4;
    final maxWindowUs = math.max(
      1,
      (waveformSegmentBufferLimitBytes * 1000000 / bytesPerSecond).floor(),
    );
    var offset = 0;
    var attempt = 0;
    while (offset < durationUs) {
      final window = math.min(maxWindowUs, durationUs - offset);
      while (residentPcmBytes + waveformSegmentBufferLimitBytes >
              waveformResidentBudgetBytes &&
          residentPcmBytes > 0) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      Object? lastError;
      var decoded = false;
      for (attempt = 0; attempt < 1 && !decoded; attempt++) {
        try {
          await _decodeWindow(
            source,
            build,
            startUs + offset,
            window,
          );
          decoded = true;
        } catch (error) {
          lastError = error;
          if (error is MediaCacheException &&
              error.code == 'PCM_EXTRACTION_CANCELLED') {
            rethrow;
          }
        }
      }
      if (!decoded) {
        if (lastError is MediaCacheException) throw lastError;
        throw const MediaCacheException('FFMPEG_EXTRACTION_FAILED');
      }
      offset += window;
    }
    final startFrame = (startUs * source.sampleRate / 1e6).round();
    final endFrame = ((startUs + durationUs) * source.sampleRate / 1e6).round();
    build.markRangeReady(startFrame, math.max(startFrame + 1, endFrame));
  }

  Future<void> _decodeWindow(
    MediaCacheSource source,
    _PeakBuild build,
    int startUs,
    int durationUs,
  ) async {
    final result = await _run(
      ffmpeg,
      [
        '-v',
        'error',
        '-nostdin',
        '-ss',
        (startUs / 1e6).toStringAsFixed(6),
        '-i',
        source.uri,
        '-map',
        '0:a:0',
        '-vn',
        '-t',
        (durationUs / 1e6).toStringAsFixed(6),
        '-ar',
        '${source.sampleRate}',
        '-ac',
        '${source.channels}',
        '-f',
        'f32le',
        '-c:a',
        'pcm_f32le',
        'pipe:1',
      ],
      isCancelled: () =>
          build.cancelled || _cancelled.contains(source.sourceHash),
      outputLimit: waveformSegmentBufferLimitBytes,
    );
    final raw = Uint8List.fromList(result.stdout as List<int>);
    if (raw.isEmpty || raw.length % 4 != 0) {
      throw const MediaCacheException('PCM_INVALID');
    }
    if (raw.length > waveformSegmentBufferLimitBytes) {
      throw const MediaCacheException('PCM_SEGMENT_BUFFER_LIMIT');
    }
    residentPcmBytes += raw.length;
    if (residentPcmBytes > peakResidentPcmBytes) {
      peakResidentPcmBytes = residentPcmBytes;
    }
    if (raw.length > peakSegmentBufferBytes) peakSegmentBufferBytes = raw.length;
    try {
      final data = ByteData.sublistView(raw);
      final startFrame = (startUs * source.sampleRate / 1e6).round();
      var sampleIndex = 0;
      for (var i = 0; i < raw.length; i += 4) {
        final value = data.getFloat32(i, Endian.little);
        if (!value.isFinite) {
          throw const MediaCacheException('PCM_INVALID');
        }
        final clamped = value.clamp(-1.0, 1.0);
        final frame = startFrame + sampleIndex ~/ source.channels;
        build.addSample(frame, clamped);
        sampleIndex++;
      }
    } finally {
      residentPcmBytes -= raw.length;
    }
  }
}

final class FfmpegMediaProbe {
  FfmpegMediaProbe({this.ffprobe = 'ffprobe'});
  final String ffprobe;
  Future<MediaBinEntry> inspect(String uri) async {
    final file = File(uri);
    if (!await file.exists()) throw const MediaCacheException('MEDIA_OFFLINE');
    final hash = (await sha256.bind(file.openRead()).first).toString();
    final result = await _run(ffprobe, [
      '-v',
      'error',
      '-show_streams',
      '-show_format',
      '-of',
      'json',
      uri,
    ]);
    final doc = jsonDecode(utf8.decode(result.stdout as List<int>)) as Map;
    final streams = doc['streams'] as List;
    final video = streams.where((s) => s['codec_type'] == 'video');
    final audio = streams.where((s) => s['codec_type'] == 'audio');
    if (video.isEmpty && audio.isEmpty) {
      throw const MediaCacheException('MEDIA_TYPE_UNSUPPORTED');
    }
    final seconds = double.tryParse('${(doc['format'] as Map)['duration']}');
    if (seconds == null || !seconds.isFinite || seconds <= 0) {
      throw const MediaCacheException('MEDIA_DURATION_UNKNOWN');
    }
    return MediaBinEntry(
      source: MediaCacheSource(
        assetId: hash.substring(0, 24),
        sourceHash: hash,
        uri: uri,
        durationUs: (seconds * 1e6).round(),
        sampleRate: audio.isEmpty
            ? 48000
            : int.parse('${audio.first['sample_rate']}'),
        channels: audio.isEmpty ? 1 : audio.first['channels'] as int,
      ),
      name: file.uri.pathSegments.last,
      type: video.isNotEmpty ? MediaBinType.video : MediaBinType.audio,
    );
  }
}

final class FfmpegProxyGenerator implements ProxyGeneratorPort {
  FfmpegProxyGenerator({
    required this.cacheDirectory,
    this.ffmpeg = 'ffmpeg',
    this.ffprobe = 'ffprobe',
  }) {
    MediaCacheDirectoryRegistry.proxiesDirectory = cacheDirectory;
    bindRegisteredMediaCacheQuota();
  }
  final String cacheDirectory, ffmpeg, ffprobe;
  @override
  Future<ProxyArtifact> generate(MediaBinEntry entry, ProxyMode mode) async {
    if (mode == ProxyMode.original || entry.type != MediaBinType.video) {
      throw const MediaCacheException('PROXY_MODE_INVALID');
    }
    await _verify(entry.source);
    final root = await Directory(cacheDirectory).create(recursive: true);
    final stage = await root.createTemp('proxy-');
    final output = '${stage.path}/output.mkv';
    final divisor = mode == ProxyMode.half ? 2 : 4;
    try {
      await _run(ffmpeg, [
        '-v',
        'error',
        '-nostdin',
        '-i',
        entry.source.uri,
        '-map',
        '0:v:0',
        '-map',
        '0:a:0?',
        '-vf',
        'scale=trunc(iw/$divisor/2)*2:trunc(ih/$divisor/2)*2',
        '-c:v',
        'mpeg4',
        '-q:v',
        '3',
        '-c:a',
        'pcm_s16le',
        output,
      ]);
      final probe = await _run(ffprobe, [
        '-v',
        'error',
        '-select_streams',
        'v:0',
        '-show_entries',
        'stream=width,height',
        '-of',
        'json',
        output,
      ]);
      final data = jsonDecode(utf8.decode(probe.stdout as List<int>)) as Map;
      final stream = (data['streams'] as List).single as Map;
      final hash = (await sha256.bind(File(output).openRead()).first)
          .toString();
      final destination =
          '${root.path}/${entry.source.sourceHash}-${mode.name}.mkv';
      final quota = bindRegisteredMediaCacheQuota();
      quota?.pinTask(destination);
      try {
        await File(output).rename(destination);
        await quota?.rememberSource(destination, entry.source.sourceHash);
      } finally {
        quota?.unpinTask(destination);
      }
      return ProxyArtifact(
        uri: destination,
        sourceHash: entry.source.sourceHash,
        hash: hash,
        mode: mode,
        width: stream['width'] as int,
        height: stream['height'] as int,
      );
    } finally {
      await stage.delete(recursive: true);
    }
  }
}

/// Real local FFmpeg encoder for [RenderQueueManager] jobs.
/// Desktop-only. Never import this library from Web.
final class FfmpegRenderExecutor implements RenderJobExecutor {
  FfmpegRenderExecutor({
    required this.outputDirectory,
    this.ffmpeg = 'ffmpeg',
    this.ffprobe = 'ffprobe',
    this.payloadExists,
  });

  final String outputDirectory;
  final String ffmpeg;
  final String ffprobe;
  final RenderPayloadExists? payloadExists;
  final Map<String, Process> _running = {};

  @override
  String get capabilityNote =>
      '桌面本地 FFmpeg 真实编码（H.264/ProRes/WebM/纯音频）+ TimelineFiltergraphPlan（xfade/变速/LUT/增益淡化）；取消 kill 进程；失败清理半成品并保留 stderr；缓存命中需输出文件真实存在且非空。';

  @override
  bool get supportsLocalEncode => true;

  Future<bool> _existsNonEmpty(String path) async {
    if (payloadExists != null) return payloadExists!(path);
    final file = File(path);
    return await file.exists() && await file.length() > 0;
  }

  Future<_EncoderChoice> _chooseWebm() async {
    try {
      final result = await Process.run(ffmpeg, ['-hide_banner', '-encoders']);
      final text = '${result.stdout}\n${result.stderr}';
      final video = text.contains('libvpx-vp9')
          ? 'libvpx-vp9'
          : (text.contains('libvpx') ? 'libvpx' : null);
      final audio = text.contains('libopus') ? 'libopus' : 'opus';
      if (video == null) {
        throw const RenderExecutionException(
          'WEBM_ENCODER_UNAVAILABLE',
          '本机 FFmpeg 缺少 libvpx / libvpx-vp9',
        );
      }
      return _EncoderChoice(
        video: video,
        audio: audio,
        note: 'webm via $video + $audio',
      );
    } on ProcessException {
      throw const RenderExecutionException('FFMPEG_UNAVAILABLE');
    }
  }

  List<String> _codecArgs(ExportPreset preset, _EncoderChoice? webm) {
    switch (preset.id) {
      case ExportPresetId.h264:
        return [
          '-c:v',
          'libx264',
          '-pix_fmt',
          'yuv420p',
          '-b:v',
          '${preset.videoBitrateKbps ?? 12000}k',
          '-c:a',
          'aac',
          '-b:a',
          '${preset.audioBitrateKbps ?? 320}k',
          '-movflags',
          '+faststart',
        ];
      case ExportPresetId.prores:
        return ['-c:v', 'prores_ks', '-profile:v', '3', '-c:a', 'pcm_s24le'];
      case ExportPresetId.webm:
        final choice = webm!;
        return [
          '-c:v',
          choice.video,
          '-b:v',
          '${preset.videoBitrateKbps ?? 8000}k',
          '-c:a',
          choice.audio,
          '-b:a',
          '${preset.audioBitrateKbps ?? 160}k',
        ];
      case ExportPresetId.audioOnly:
        return [
          '-vn',
          '-c:a',
          'aac',
          '-b:a',
          '${preset.audioBitrateKbps ?? 256}k',
        ];
    }
  }

  Future<void> _validateInputs(List<RenderInputClip> inputs) async {
    if (inputs.isEmpty) {
      throw const RenderExecutionException(
        'RENDER_INPUT_EMPTY',
        '没有可导出的真实媒体输入；未伪造空白片',
      );
    }
    for (final clip in inputs) {
      if (clip.durationUs <= 0 || !clip.rate.isFinite || clip.rate <= 0) {
        throw const RenderExecutionException('RENDER_INPUT_INVALID');
      }
      final file = File(clip.path);
      if (!await file.exists() || await file.length() == 0) {
        throw RenderExecutionException('RENDER_INPUT_MISSING', clip.path);
      }
    }
  }

  @override
  Future<RenderExecutionResult> execute(RenderExecutionRequest request) async {
    await Directory(outputDirectory).create(recursive: true);
    await _validateInputs(request.inputs);
    if (await _existsNonEmpty(request.outputPath)) {
      // Caller may already have decided cache hit; still validate non-empty.
    }
    final webm = request.preset.id == ExportPresetId.webm
        ? await _chooseWebm()
        : null;
    final output = File(request.outputPath);
    await output.parent.create(recursive: true);
    final stage = File(
      '${output.parent.path}/${request.jobId}.stage.${request.preset.container}',
    );
    if (await stage.exists()) {
      await stage.delete();
    }

    for (final clip in request.inputs) {
      if (clip.rate != 1) {
        throw const RenderExecutionException(
          'RENDER_RATE_UNSUPPORTED',
          '非 1.0 变速请改用 executePlan(TimelineFiltergraphPlan)；本路径仅支持 rate=1 裁剪拼接',
        );
      }
    }

    // Phase 37.02: validate/apply Phase 36 bake graphs via the 37.01
    // contract. Never invent a second filter semantics set here.
    final bakePlan = const ExportBakeApplyPlanner().planRequest(request);
    if (!bakePlan.ok) {
      await _cleanupStage(stage);
      final issue = bakePlan.invalidExportBakeIssue ??
          bakePlan.insufficientExportBakeIssue ??
          (bakePlan.issues.isEmpty ? null : bakePlan.issues.first);
      final code = issue?.code.id ??
          ExportBakeApplyIssueCode.invalidExportBakeSpec.id;
      throw RenderExecutionException(
        code,
        issue?.message ?? 'export bake apply rejected',
      );
    }
    // Phase 38.02: multi-input + bake is allowed only when every input
    // is homogeneous under ExportMultiInputBakePreflight. Never delete
    // this gate in favor of blind concat (FFmpeg can exit 0 while
    // stealing the first clip's geometry/sample params).
    if (!bakePlan.isNoOp && request.inputs.length > 1) {
      final requireAudio = bakePlan.appliedAudioFilterComplex.isNotEmpty;
      final facts = <ExportMultiInputStreamFacts>[];
      for (final clip in request.inputs) {
        try {
          facts.add(
            await _probeExportMultiInputFacts(
              clip,
              requireAudioParams: requireAudio || clip.hasAudio,
            ),
          );
        } on RenderExecutionException {
          await _cleanupStage(stage);
          rethrow;
        }
      }
      final preflight = const ExportMultiInputBakePreflight().plan(
        inputCount: request.inputs.length,
        bakeIsNoOp: false,
        facts: facts,
        requireAudioParams: requireAudio,
      );
      if (!preflight.ok) {
        await _cleanupStage(stage);
        final issue = preflight.issues.isEmpty ? null : preflight.issues.first;
        throw RenderExecutionException(
          issue?.code.id ??
              ExportMultiInputBakeIssueCode.probeFailed.id,
          issue?.message ??
              'multi-input finisher-bake preflight rejected',
        );
      }
    }

    final sourceHasVideo = request.inputs.any((clip) => clip.hasVideo);
    final sourceHasAudio = request.inputs.any((clip) => clip.hasAudio);
    // Audio bake requires a real audio track; never pretend [aout] mapped.
    if (bakePlan.appliedAudioFilterComplex.isNotEmpty && !sourceHasAudio) {
      await _cleanupStage(stage);
      throw const RenderExecutionException(
        'EXPORT_BAKE_AUDIO_TRACK_MISSING',
        'export bake audio graph requires an audio track on the source; '
        'refusing to map [aout] without one',
      );
    }

    final args = <String>['-y', '-nostdin', '-hide_banner'];
    File? listFile;
    if (request.inputs.length == 1) {
      final clip = request.inputs.single;
      args.addAll([
        '-ss',
        (clip.sourceInUs / 1e6).toStringAsFixed(6),
        '-t',
        (clip.durationUs / 1e6).toStringAsFixed(6),
        '-i',
        clip.path,
      ]);
    } else {
      // Concat demuxer for ordered clips (deterministic; not a full filtergraph compiler).
      listFile = File('$outputDirectory/concat-${request.jobId}.txt');
      final buffer = StringBuffer();
      for (final clip in request.inputs) {
        final startSec = (clip.sourceInUs / 1e6).toStringAsFixed(6);
        final outSec = (clip.sourceInUs / 1e6 + clip.durationUs / 1e6)
            .toStringAsFixed(6);
        buffer.writeln("file '${clip.path.replaceAll("'", r"'\''")}'");
        buffer.writeln('inpoint $startSec');
        buffer.writeln('outpoint $outSec');
      }
      await listFile.writeAsString(buffer.toString());
      args.addAll(['-f', 'concat', '-safe', '0', '-i', listFile.path]);
    }

    final mapCoverageNotes = <String>[
      ...bakePlan.coverageNotes,
    ];
    // Empty bake => no -filter_complex (bit-compatible with pre-37 encode).
    if (!bakePlan.isNoOp) {
      args.addAll(bakePlan.filterComplexArgv);
      args.addAll(
        _exportBakeMapArgs(
          bakePlan,
          request.preset,
          sourceHasVideo: sourceHasVideo,
          sourceHasAudio: sourceHasAudio,
          coverageNotes: mapCoverageNotes,
        ),
      );
    }

    args.addAll([
      ..._codecArgs(request.preset, webm),
      '-progress',
      'pipe:1',
      stage.path,
    ]);

    // Request carried bake but argv would encode without hanging the
    // graph / terminal maps ⇒ fail closed (never mark success later).
    try {
      _assertExportBakeArgvHonesty(
        bakePlan: bakePlan,
        args: args,
        preset: request.preset,
      );
    } on RenderExecutionException {
      await _cleanupStage(stage);
      rethrow;
    }

    Process process;
    try {
      process = await Process.start(ffmpeg, args);
    } on ProcessException {
      await _cleanupStage(stage);
      throw const RenderExecutionException('FFMPEG_UNAVAILABLE');
    }
    _running[request.jobId] = process;

    final stderrBuf = StringBuffer();
    process.stderr
        .transform(const Utf8Decoder(allowMalformed: true))
        .listen(stderrBuf.write);

    final totalUs = request.inputs.fold<int>(0, (sum, c) => sum + c.durationUs);
    final progressLines = <String>[];
    try {
      await for (final line
          in process.stdout
              .transform(const Utf8Decoder(allowMalformed: true))
              .transform(const LineSplitter())) {
        progressLines.add(line);
        if (request.isCancelled?.call() == true) {
          process.kill(ProcessSignal.sigkill);
          throw const RenderExecutionException('RENDER_CANCELLED');
        }
        if (line.startsWith('out_time_us=')) {
          final us = int.tryParse(line.substring('out_time_us='.length)) ?? 0;
          if (totalUs > 0) {
            request.onProgress?.call((us / totalUs).clamp(0.0, 0.99));
          }
        } else if (line == 'progress=end') {
          request.onProgress?.call(1);
        }
      }
      final code = await process.exitCode;
      if (request.isCancelled?.call() == true) {
        await _cleanupStage(stage);
        throw const RenderExecutionException('RENDER_CANCELLED');
      }
      if (code != 0) {
        final excerpt = _stderrExcerpt(stderrBuf.toString());
        await _cleanupStage(stage);
        throw RenderExecutionException(
          'FFMPEG_ENCODE_FAILED',
          'exit=$code $excerpt',
        );
      }
      if (!await stage.exists() || await stage.length() == 0) {
        await _cleanupStage(stage);
        throw const RenderExecutionException(
          'FFMPEG_OUTPUT_EMPTY',
          '编码器未写出非空文件',
        );
      }
      if (await output.exists()) await output.delete();
      await stage.rename(output.path);
      final probe = await _probeDurationUs(output.path);
      request.onProgress?.call(1);
      final bakeNote = _exportBakeEncoderNote(
        bakePlan: bakePlan,
        coverageNotes: mapCoverageNotes,
      );
      return RenderExecutionResult(
        outputPath: output.path,
        cacheHit: false,
        durationUs: probe,
        encoderNote:
            '${webm?.note ?? 'ffmpeg ${request.preset.id.name}'}$bakeNote',
        bytes: await output.length(),
      );
    } on RenderExecutionException {
      await _cleanupStage(stage);
      rethrow;
    } finally {
      _running.remove(request.jobId);
      final pending = listFile;
      if (pending != null && await pending.exists()) {
        try {
          await pending.delete();
        } catch (_) {}
      }
    }
  }

  /// Build `-map` argv for a validated non-empty export bake plan.
  ///
  /// Increment 37.04: terminals are only `[vout]` / `[aout]`. Never invent
  /// maps for intermediate pads such as `ap_out` / `dn_out`. Coverage notes
  /// are appended for audioOnly ignore, dual/single maps, and missing audio.
  List<String> _exportBakeMapArgs(
    ExportBakeApplyPlan plan,
    ExportPreset preset, {
    required bool sourceHasVideo,
    required bool sourceHasAudio,
    required List<String> coverageNotes,
  }) {
    final hasVideo = plan.appliedVideoFilterComplex.isNotEmpty;
    final hasAudio = plan.appliedAudioFilterComplex.isNotEmpty;
    if (!hasVideo && !hasAudio) {
      return const <String>[];
    }

    final args = <String>[];
    if (preset.isAudioOnly) {
      // Valid video bake was already ignored by ExportBakeApplyPlanner with
      // audioOnlyIgnoredVideoFilterComplex; illegal video still fails earlier.
      if (hasAudio) {
        args.addAll(const <String>['-map', '[aout]']);
        coverageNotes.add('mappedAudioTerminalAout');
      }
      return args;
    }

    if (hasVideo) {
      args.addAll(const <String>['-map', '[vout]']);
      coverageNotes.add('mappedVideoTerminalVout');
    } else if (sourceHasVideo) {
      args.addAll(const <String>['-map', '0:v:0?']);
      coverageNotes.add('mappedPassthroughVideo');
    }

    if (hasAudio) {
      args.addAll(const <String>['-map', '[aout]']);
      coverageNotes.add('mappedAudioTerminalAout');
    } else if (sourceHasAudio) {
      args.addAll(const <String>['-map', '0:a:0?']);
      coverageNotes.add('mappedPassthroughAudio');
    } else {
      // Video-only bake on a video-only source: do not pretend audio mapped.
      coverageNotes.add('sourceMissingAudioTrack');
    }
    return args;
  }

  /// Observable bake + coverage fragment for [RenderExecutionResult.encoderNote].
  String _exportBakeEncoderNote({
    required ExportBakeApplyPlan bakePlan,
    required List<String> coverageNotes,
  }) {
    if (bakePlan.isNoOp) {
      return '';
    }
    if (coverageNotes.isEmpty) {
      return ' +exportBake';
    }
    return ' +exportBake coverage=${coverageNotes.join(',')}';
  }

  /// Fail closed when a non-no-op bake plan would encode without hanging
  /// `-filter_complex` and the required terminal `-map` args.
  void _assertExportBakeArgvHonesty({
    required ExportBakeApplyPlan bakePlan,
    required List<String> args,
    required ExportPreset preset,
  }) {
    if (bakePlan.isNoOp) {
      return;
    }
    if (!_argvHasFlag(args, '-filter_complex')) {
      throw const RenderExecutionException(
        'EXPORT_BAKE_ARGV_DISHONEST',
        'non-empty export bake plan must hang -filter_complex before encode',
      );
    }
    final hasVideo = bakePlan.appliedVideoFilterComplex.isNotEmpty;
    final hasAudio = bakePlan.appliedAudioFilterComplex.isNotEmpty;
    if (hasVideo && !_argvMapsPad(args, '[vout]')) {
      throw const RenderExecutionException(
        'EXPORT_BAKE_ARGV_DISHONEST',
        'video bake requires -map [vout]; refusing dishonest encode',
      );
    }
    if (hasAudio && !_argvMapsPad(args, '[aout]')) {
      throw const RenderExecutionException(
        'EXPORT_BAKE_ARGV_DISHONEST',
        'audio bake requires -map [aout]; refusing dishonest encode',
      );
    }
    // Never treat intermediate pads as honest terminals.
    if (_argvMapsPad(args, '[ap_out]') || _argvMapsPad(args, '[dn_out]')) {
      throw const RenderExecutionException(
        'insufficientExportBakeSpec',
        'refusing to map intermediate ap_out/dn_out pads; terminal must be [aout]',
      );
    }
    if (preset.isAudioOnly && _argvMapsPad(args, '[vout]')) {
      throw const RenderExecutionException(
        'EXPORT_BAKE_ARGV_DISHONEST',
        'audioOnly preset must not map [vout] after video ignore',
      );
    }
  }

  /// Honesty check for [executePlan] argv: if a filter_complex defines
  /// `[vout]` / `[aout]`, the argv must already `-map` them. Do not rewrite
  /// argv to invent a dishonest map (e.g. ap_out+dn_out as aout).
  void _assertTimelineArgvMapHonesty(List<String> args) {
    final filterComplex = _argvFlagValue(args, '-filter_complex');
    if (filterComplex == null || filterComplex.isEmpty) {
      return;
    }
    final hasVout = filterComplex.contains('[vout]');
    final hasAout = filterComplex.contains('[aout]');
    final hasApOut = filterComplex.contains('[ap_out]');
    final hasDnOut = filterComplex.contains('[dn_out]');
    if (hasApOut && hasDnOut && !hasAout) {
      throw const RenderExecutionException(
        'insufficientExportBakeSpec',
        'filter_complex leaves ap_out+dn_out without [aout]; '
        'refusing dishonest map',
      );
    }
    if (hasVout && !_argvMapsPad(args, '[vout]')) {
      throw const RenderExecutionException(
        'EXPORT_BAKE_ARGV_DISHONEST',
        'filter_complex defines [vout] but argv lacks -map [vout]',
      );
    }
    if (hasAout && !_argvMapsPad(args, '[aout]')) {
      throw const RenderExecutionException(
        'EXPORT_BAKE_ARGV_DISHONEST',
        'filter_complex defines [aout] but argv lacks -map [aout]',
      );
    }
  }

  bool _argvHasFlag(List<String> args, String flag) {
    for (var i = 0; i < args.length; i++) {
      if (args[i] == flag) {
        return true;
      }
    }
    return false;
  }

  String? _argvFlagValue(List<String> args, String flag) {
    for (var i = 0; i < args.length - 1; i++) {
      if (args[i] == flag) {
        return args[i + 1];
      }
    }
    return null;
  }

  bool _argvMapsPad(List<String> args, String pad) {
    for (var i = 0; i < args.length - 1; i++) {
      if (args[i] == '-map' && args[i + 1] == pad) {
        return true;
      }
    }
    return false;
  }


  /// Probe one concat input for Phase 38 multi-input bake preflight.
  Future<ExportMultiInputStreamFacts> _probeExportMultiInputFacts(
    RenderInputClip clip, {
    required bool requireAudioParams,
  }) async {
    final file = File(clip.path);
    if (!await file.exists() || await file.length() == 0) {
      throw RenderExecutionException(
        ExportMultiInputBakeIssueCode.probeFailed.id,
        'multi-input bake probe: missing or empty input ${clip.path}',
      );
    }
    late final Map<String, dynamic> doc;
    try {
      final result = await Process.run(ffprobe, [
        '-v',
        'error',
        '-show_streams',
        '-of',
        'json',
        clip.path,
      ]);
      if (result.exitCode != 0) {
        throw RenderExecutionException(
          ExportMultiInputBakeIssueCode.probeFailed.id,
          'ffprobe failed for ${clip.path}: exit=${result.exitCode}',
        );
      }
      doc = jsonDecode('${result.stdout}') as Map<String, dynamic>;
    } on ProcessException catch (e) {
      throw RenderExecutionException(
        ExportMultiInputBakeIssueCode.probeFailed.id,
        'ffprobe unavailable for ${clip.path}: $e',
      );
    } on FormatException catch (e) {
      throw RenderExecutionException(
        ExportMultiInputBakeIssueCode.probeFailed.id,
        'ffprobe JSON invalid for ${clip.path}: $e',
      );
    }
    final streams = (doc['streams'] as List?) ?? const <dynamic>[];
    Map<String, dynamic>? video;
    Map<String, dynamic>? audio;
    for (final raw in streams) {
      if (raw is! Map) continue;
      final s = Map<String, dynamic>.from(raw);
      final type = '${s['codec_type']}';
      if (type == 'video' && video == null) video = s;
      if (type == 'audio' && audio == null) audio = s;
    }
    if (clip.hasVideo && video == null) {
      throw RenderExecutionException(
        ExportMultiInputBakeIssueCode.probeFailed.id,
        'declared hasVideo but no video stream in ${clip.path}',
      );
    }
    if ((clip.hasAudio || requireAudioParams) && audio == null) {
      throw RenderExecutionException(
        ExportMultiInputBakeIssueCode.probeFailed.id,
        'audio params required but no audio stream in ${clip.path}',
      );
    }
    int? width;
    int? height;
    String? pixFmt;
    if (video != null) {
      width = int.tryParse('${video['width']}');
      height = int.tryParse('${video['height']}');
      final pf = '${video['pix_fmt']}'.trim();
      pixFmt = pf.isEmpty ? null : pf;
    }
    int? sampleRate;
    int? channels;
    if (audio != null) {
      sampleRate = int.tryParse('${audio['sample_rate']}');
      channels = int.tryParse('${audio['channels']}');
    }
    return ExportMultiInputStreamFacts(
      hasVideo: clip.hasVideo,
      hasAudio: clip.hasAudio,
      width: width,
      height: height,
      pixFmt: pixFmt,
      sampleRate: sampleRate,
      channels: channels,
      path: clip.path,
    );
  }

  Future<int> _probeDurationUs(String path) async {
    try {
      final result = await Process.run(ffprobe, [
        '-v',
        'error',
        '-show_entries',
        'format=duration',
        '-of',
        'default=noprint_wrappers=1:nokey=1',
        path,
      ]);
      if (result.exitCode != 0) return 0;
      final seconds = double.tryParse('${result.stdout}'.trim()) ?? 0;
      return (seconds * 1e6).round();
    } on ProcessException {
      return 0;
    }
  }

  /// Execute a compiled [TimelineFiltergraphPlan] with optional [SmartRenderCache].
  /// On failure/cancel: capture stderr excerpt and delete unfinished stage output.
  Future<FiltergraphExecutionResult> executePlan({
    required String jobId,
    required TimelineFiltergraphPlan plan,
    SmartRenderCache? cache,
    InterchangeRange? range,
    void Function(double progress)? onProgress,
    bool Function()? isCancelled,
  }) async {
    await Directory(outputDirectory).create(recursive: true);
    final fingerprint = CacheFingerprint.compute(
      sourceContentHash: plan.fingerprintCanonicalJson,
      parameters: {
        'kind': 'timeline-filtergraph-v1',
        'output': plan.outputPath,
      },
    );
    final estimated = plan.estimatedDurationUs <= 0
        ? 1
        : plan.estimatedDurationUs;
    final span =
        range ??
        InterchangeRange(
          start: InterchangeTime.zero,
          end: InterchangeTime.rational(estimated, 1000000),
        );
    if (cache != null) {
      final lookup = cache.query(fingerprint: fingerprint, range: span);
      if (lookup.isFullHit &&
          lookup.hits.isNotEmpty &&
          lookup.hits.first.payloadRef != null) {
        final ref = lookup.hits.first.payloadRef!;
        if (await _existsNonEmpty(ref)) {
          onProgress?.call(1);
          return FiltergraphExecutionResult(
            result: RenderExecutionResult(
              outputPath: ref,
              cacheHit: true,
              durationUs: plan.estimatedDurationUs,
              encoderNote: 'SmartRenderCache hit for filtergraph',
              bytes: await File(ref).length(),
            ),
            coverage: plan.coverage,
          );
        }
      }
    }

    final inputPaths = <String>[];
    for (var i = 0; i < plan.argv.length; i++) {
      if (plan.argv[i] == '-i' && i + 1 < plan.argv.length) {
        inputPaths.add(plan.argv[i + 1]);
      }
    }
    for (final clip in inputPaths) {
      final file = File(clip);
      if (!await file.exists() || await file.length() == 0) {
        throw RenderExecutionException('RENDER_INPUT_MISSING', clip);
      }
    }

    final output = File(plan.outputPath);
    await output.parent.create(recursive: true);
    final container = plan.outputPath.contains('.')
        ? plan.outputPath.split('.').last
        : 'mp4';
    final stage = File(
      '${output.parent.path}/$jobId.filtergraph.stage.$container',
    );
    if (await stage.exists()) {
      await stage.delete();
    }

    final args = <String>[
      for (final arg in plan.argv)
        if (arg == plan.outputPath) stage.path else arg,
    ];
    if (!args.contains('-progress')) {
      final outIndex = args.indexOf(stage.path);
      args.insertAll(outIndex < 0 ? args.length : outIndex, [
        '-progress',
        'pipe:1',
      ]);
    }

    try {
      _assertTimelineArgvMapHonesty(args);
    } on RenderExecutionException {
      await _cleanupStage(stage);
      rethrow;
    }

    late Process process;
    try {
      process = await Process.start(ffmpeg, args);
    } on ProcessException {
      throw const RenderExecutionException('FFMPEG_UNAVAILABLE');
    }
    _running[jobId] = process;
    final stderrBuf = StringBuffer();
    process.stderr
        .transform(const Utf8Decoder(allowMalformed: true))
        .listen(stderrBuf.write);

    String? cleaned;
    try {
      await for (final line
          in process.stdout
              .transform(const Utf8Decoder(allowMalformed: true))
              .transform(const LineSplitter())) {
        if (isCancelled?.call() == true) {
          process.kill(ProcessSignal.sigkill);
          throw const RenderExecutionException('RENDER_CANCELLED');
        }
        if (line.startsWith('out_time_us=')) {
          final us = int.tryParse(line.substring('out_time_us='.length)) ?? 0;
          if (plan.estimatedDurationUs > 0) {
            onProgress?.call((us / plan.estimatedDurationUs).clamp(0.0, 0.99));
          }
        } else if (line == 'progress=end') {
          onProgress?.call(1);
        }
      }
      final code = await process.exitCode;
      final excerpt = _stderrExcerpt(stderrBuf.toString());
      if (isCancelled?.call() == true) {
        cleaned = await _cleanupStage(stage);
        throw RenderExecutionException('RENDER_CANCELLED', excerpt);
      }
      if (code != 0) {
        cleaned = await _cleanupStage(stage);
        throw RenderExecutionException(
          'FFMPEG_ENCODE_FAILED',
          'exit=$code $excerpt',
        );
      }
      if (!await stage.exists() || await stage.length() == 0) {
        cleaned = await _cleanupStage(stage);
        throw RenderExecutionException('FFMPEG_OUTPUT_EMPTY', excerpt);
      }
      if (await output.exists()) {
        await output.delete();
      }
      await stage.rename(output.path);
      final probe = await _probeDurationUs(output.path);
      onProgress?.call(1);
      final result = RenderExecutionResult(
        outputPath: output.path,
        cacheHit: false,
        durationUs: probe,
        encoderNote: 'filtergraph ${plan.coverage.compiledOperators.join(",")}',
        bytes: await output.length(),
      );
      cache?.put(
        fingerprint: fingerprint,
        range: span,
        payloadRef: result.outputPath,
      );
      return FiltergraphExecutionResult(
        result: result,
        coverage: plan.coverage,
      );
    } on RenderExecutionException catch (e) {
      cleaned ??= await _cleanupStage(stage);
      final parts = <String>[
        if (e.detail != null && e.detail!.isNotEmpty) e.detail!,
        'cleaned=${cleaned ?? "none"}',
      ];
      throw RenderExecutionException(e.code, parts.join(' | '));
    } finally {
      _running.remove(jobId);
      // Belt-and-suspenders: never leave unfinished stage files behind.
      await _cleanupStage(stage);
    }
  }

  String _stderrExcerpt(String raw, {int maxChars = 4000}) {
    final trimmed = raw.trim();
    if (trimmed.length <= maxChars) {
      return trimmed;
    }
    return trimmed.substring(trimmed.length - maxChars);
  }

  Future<String?> _cleanupStage(File stage) async {
    try {
      if (await stage.exists()) {
        await stage.delete();
        return stage.path;
      }
    } catch (_) {}
    return null;
  }

  @override
  Future<void> cancel(String jobId) async {
    final process = _running.remove(jobId);
    process?.kill(ProcessSignal.sigkill);
  }
}

/// Local encode result for compiled filtergraphs (keeps interchange result intact).
final class FiltergraphExecutionResult {
  const FiltergraphExecutionResult({
    required this.result,
    required this.coverage,
    this.stderrExcerpt,
    this.cleanedStagePath,
  });

  final RenderExecutionResult result;
  final FiltergraphCoverageReport coverage;
  final String? stderrExcerpt;
  final String? cleanedStagePath;
}

final class _EncoderChoice {
  const _EncoderChoice({
    required this.video,
    required this.audio,
    required this.note,
  });
  final String video;
  final String audio;
  final String note;
}


/// Desktop/IO helper that copies imported media and auxiliary project assets
/// (captions, fonts, LUTs, masks) into the draft's `projectRoot` using
/// streaming IO so drafts never depend on host-specific external absolute paths.
final class ProjectSandboxMediaStore {
  ProjectSandboxMediaStore({required this.projectRoot});

  final String projectRoot;

  static const Set<String> _allowedDirs = <String>{
    'assets',
    'originals',
    'fonts',
    'proxies',
    'thumbnails',
    'captions',
    'renders',
  };

  static final RegExp _sha256HexPattern = RegExp(r'^[0-9a-fA-F]{64}$');

  static String? _normalizeExpectedSha256(String raw) {
    final trimmed = raw.trim();
    final hex = trimmed.startsWith('sha256:') ? trimmed.substring(7) : trimmed;
    return _sha256HexPattern.hasMatch(hex) ? hex.toLowerCase() : null;
  }

  static final RegExp _windowsDrivePathPattern = RegExp(r'^[A-Za-z]:[/\\]');

  /// Empty paths are treated as non-external (relative) so they are never
  /// resolved against the current working directory.
  static bool _isRelativePath(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return true;
    if (trimmed.startsWith('/') ||
        trimmed.startsWith(r'\\') ||
        trimmed.toLowerCase().startsWith('file:') ||
        _windowsDrivePathPattern.hasMatch(trimmed)) {
      return false;
    }
    return true;
  }

  /// Converts a `file:` URI (including `file://localhost/...` and percent
  /// encoding) into a local file path; non-URI paths are returned trimmed.
  static String _decodeFileUriToLocalPath(String raw) {
    final trimmed = raw.trim();
    if (trimmed.toLowerCase().startsWith('file:')) {
      try {
        var uri = Uri.parse(trimmed);
        if (uri.scheme.toLowerCase() != 'file') {
          throw MediaCacheException('MEDIA_PROXY_SOURCE_ABSENT: $raw');
        }
        if (uri.host.toLowerCase() == 'localhost') {
          uri = uri.replace(host: '');
        }
        return uri.toFilePath();
      } on FormatException {
        throw MediaCacheException('MEDIA_PROXY_SOURCE_ABSENT: $raw');
      } on UnsupportedError {
        throw MediaCacheException('MEDIA_PROXY_SOURCE_ABSENT: $raw');
      } on ArgumentError {
        throw MediaCacheException('MEDIA_PROXY_SOURCE_ABSENT: $raw');
      }
    }
    return trimmed;
  }

  Future<bool> _isLocalPathUnderProjectRoot(
    String localPath,
    String resolvedRoot,
  ) async {
    var normalized = File(localPath).absolute.path;
    try {
      final type = await FileSystemEntity.type(localPath, followLinks: false);
      if (type != FileSystemEntityType.notFound) {
        normalized = await File(localPath).resolveSymbolicLinks();
      }
    } catch (_) {
      normalized = File(localPath).absolute.path;
    }
    final rootPrefix = resolvedRoot.endsWith('/') ? resolvedRoot : '$resolvedRoot/';
    return normalized == resolvedRoot || normalized.startsWith(rootPrefix);
  }

  /// Copies a generated proxy artifact into `projectRoot/proxies/<sourceHash>-<mode><ext>`.
  ///
  /// Proxies are regenerable derived cache, so an existing target with a
  /// different hash is atomically replaced. A missing source throws
  /// `MEDIA_PROXY_SOURCE_ABSENT` (deliberately without the word MISSING).
  Future<ProxyArtifact> importProxyArtifact(
    ProxyArtifact proxy, {
    bool Function()? isCancelled,
  }) async {
    if (isCancelled?.call() == true) {
      throw const MediaCacheException('MEDIA_IMPORT_CANCELLED');
    }
    final localPath = _decodeFileUriToLocalPath(proxy.uri);
    final sourceFile = File(localPath);
    if (!await sourceFile.exists()) {
      throw MediaCacheException('MEDIA_PROXY_SOURCE_ABSENT: ${proxy.uri}');
    }
    final safeSourceHash = _validateSafeHashSegment(proxy.sourceHash);
    final rawExt = _safeExtension(localPath);
    final ext = rawExt.isEmpty ? '.mkv' : rawExt;
    final relPath = 'proxies/$safeSourceHash-${proxy.mode.name}$ext';
    final targetPath = await _streamCopyIfNeeded(
      sourceFile,
      relPath,
      expectedSha256: _normalizeExpectedSha256(proxy.hash),
      isCancelled: isCancelled,
      overwriteOnHashMismatch: true,
    );
    return ProxyArtifact(
      uri: targetPath,
      sourceHash: proxy.sourceHash,
      hash: proxy.hash,
      mode: proxy.mode,
      width: proxy.width,
      height: proxy.height,
    );
  }

  static String _validateSafeHashSegment(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty ||
        trimmed.contains('/') ||
        trimmed.contains(r'\') ||
        trimmed.contains('..') ||
        trimmed.contains('\u0000')) {
      throw MediaCacheException('MEDIA_PATH_TRAVERSAL: $raw');
    }
    return trimmed;
  }

  Future<String> _resolveVerifiedRoot() async {
    final rootDir = Directory(projectRoot);
    await rootDir.create(recursive: true);
    return rootDir.resolveSymbolicLinks();
  }

  Future<void> _guardNoSymlinkEscape(String resolvedRoot, String relativePath) async {
    if (relativePath.isEmpty ||
        relativePath.startsWith('/') ||
        relativePath.contains(r'\') ||
        relativePath.split('/').any((seg) => seg.isEmpty || seg == '.' || seg == '..')) {
      throw MediaCacheException('MEDIA_PATH_TRAVERSAL: $relativePath');
    }
    final rootPrefix = resolvedRoot.endsWith('/') ? resolvedRoot : '$resolvedRoot/';
    var current = projectRoot;
    for (final segment in relativePath.split('/')) {
      current = '$current/$segment';
      final type = await FileSystemEntity.type(current, followLinks: false);
      if (type == FileSystemEntityType.link) {
        String resolvedLink;
        try {
          resolvedLink = await File(current).resolveSymbolicLinks();
        } catch (_) {
          try {
            resolvedLink = await Directory(current).resolveSymbolicLinks();
          } catch (_) {
            throw MediaCacheException('MEDIA_SYMLINK_ESCAPE: $relativePath');
          }
        }
        if (resolvedLink != resolvedRoot && !resolvedLink.startsWith(rootPrefix)) {
          throw MediaCacheException('MEDIA_SYMLINK_ESCAPE: $relativePath');
        }
      }
    }
  }

  Future<String> _computeSha256(File file, {bool Function()? isCancelled}) async {
    final sink = _MediaDigestSink();
    final input = sha256.startChunkedConversion(sink);
    await for (final chunk in file.openRead()) {
      if (isCancelled?.call() == true) {
        input.close();
        throw const MediaCacheException('MEDIA_IMPORT_CANCELLED');
      }
      input.add(chunk);
    }
    input.close();
    return sink.digest.toString();
  }

  /// Streams [entry.source.uri] into `projectRoot/originals/<sourceHash><ext>`
  /// while verifying SHA-256 and guarding against symlink escape, then returns
  /// an updated [MediaBinEntry] pointing to the sandboxed file.
  Future<MediaBinEntry> importMediaEntry(
    MediaBinEntry entry, {
    bool Function()? isCancelled,
  }) async {
    if (isCancelled?.call() == true) {
      throw const MediaCacheException('MEDIA_IMPORT_CANCELLED');
    }
    var nextSource = entry.source;
    var nextOffline = entry.offline;
    // Empty or relative source URIs are already project-relative (or absent):
    // never resolve them against the current working directory, and keep the
    // entry's offline state unchanged.
    if (!(entry.source.uri.trim().isEmpty || _isRelativePath(entry.source.uri))) {
      final sourceFile = File(entry.source.uri);
      if (!await sourceFile.exists()) {
        throw MediaCacheException('MEDIA_SOURCE_MISSING: ${entry.source.uri}');
      }
      final safeHash = _validateSafeHashSegment(entry.source.sourceHash);
      final expectedSha256 = _normalizeExpectedSha256(safeHash);
      final ext = _safeExtension(entry.source.uri);
      final relPath = 'originals/$safeHash$ext';
      final targetPath = await _streamCopyIfNeeded(
        sourceFile,
        relPath,
        expectedSha256: expectedSha256,
        isCancelled: isCancelled,
      );
      nextSource = MediaCacheSource(
        assetId: entry.source.assetId,
        sourceHash: entry.source.sourceHash,
        uri: targetPath,
        durationUs: entry.source.durationUs,
        sampleRate: entry.source.sampleRate,
        channels: entry.source.channels,
      );
      nextOffline = false;
    }

    final nextProxies = <ProxyArtifact>[];
    if (entry.proxies.isNotEmpty) {
      final resolvedRoot = await _resolveVerifiedRoot();
      for (final p in entry.proxies) {
        final rawUri = p.uri.trim();
        if (rawUri.isEmpty || _isRelativePath(rawUri)) {
          nextProxies.add(p);
          continue;
        }
        try {
          final localPath = _decodeFileUriToLocalPath(rawUri);
          if (await _isLocalPathUnderProjectRoot(localPath, resolvedRoot)) {
            nextProxies.add(p);
            continue;
          }
          final importedProxy = await importProxyArtifact(
            p,
            isCancelled: isCancelled,
          );
          nextProxies.add(importedProxy);
        } on MediaCacheException catch (e) {
          if (e.code.contains('MEDIA_IMPORT_CANCELLED')) {
            rethrow;
          }
          if (e.code.contains('MEDIA_PROXY_SOURCE_ABSENT')) {
            // Evicted external cache proxy: drop it gently.
            continue;
          }
          rethrow;
        } on FileSystemException {
          // Evicted/unreadable external cache proxy: drop it gently so the
          // original media is never marked offline by the caller.
          continue;
        }
      }
    }
    return entry.copyWith(
      source: nextSource,
      proxies: nextProxies,
      offline: nextOffline,
    );
  }

  /// Streams an auxiliary file (e.g. SRT/VTT/ASS caption sidecar or TTF/OTF
  /// font) into `projectRoot/<directory>/<sha256><ext>` and returns its
  /// relative POSIX path.
  Future<String> importAuxiliaryFile(
    String sourcePath, {
    required String directory,
    bool Function()? isCancelled,
  }) async {
    if (!_allowedDirs.contains(directory)) {
      throw MediaCacheException('ASSET_DIRECTORY_INVALID: $directory');
    }
    final sourceFile = File(sourcePath);
    if (!await sourceFile.exists()) {
      throw MediaCacheException('ASSET_SOURCE_MISSING: $sourcePath');
    }
    final hash = await _computeSha256(sourceFile, isCancelled: isCancelled);
    final ext = _safeExtension(sourcePath);
    final relPath = '$directory/$hash$ext';
    await _streamCopyIfNeeded(
      sourceFile,
      relPath,
      expectedSha256: hash,
      isCancelled: isCancelled,
    );
    return relPath;
  }

  /// Searches `projectRoot/<directory>` for a file whose basename starts with
  /// [hash] and returns its relative POSIX path, or `null` if not found.
  String? findRelativeByHash(String hash, String directory) {
    if (hash.isEmpty || !_allowedDirs.contains(directory)) return null;
    final dir = Directory('$projectRoot/$directory');
    if (!dir.existsSync()) return null;
    for (final entity in dir.listSync(followLinks: false)) {
      if (entity is! File) continue;
      final name = entity.uri.pathSegments.last;
      if (name.startsWith(hash)) {
        return '$directory/$name';
      }
    }
    return null;
  }

  Future<String> _streamCopyIfNeeded(
    File source,
    String relativePath, {
    String? expectedSha256,
    bool Function()? isCancelled,
    bool overwriteOnHashMismatch = false,
  }) async {
    if (isCancelled?.call() == true) {
      throw const MediaCacheException('MEDIA_IMPORT_CANCELLED');
    }
    final resolvedRoot = await _resolveVerifiedRoot();
    await _guardNoSymlinkEscape(resolvedRoot, relativePath);

    final target = File('$projectRoot/$relativePath');
    await target.parent.create(recursive: true);
    // Re-verify parent resolved path stays inside resolvedRoot.
    final resolvedParent = await target.parent.resolveSymbolicLinks();
    final rootPrefix = resolvedRoot.endsWith('/') ? resolvedRoot : '$resolvedRoot/';
    if (resolvedParent != resolvedRoot && !resolvedParent.startsWith(rootPrefix)) {
      throw MediaCacheException('MEDIA_SYMLINK_ESCAPE: $relativePath');
    }

    if (source.absolute.path == target.absolute.path) {
      if (expectedSha256 != null) {
        final actual = await _computeSha256(target, isCancelled: isCancelled);
        if (actual != expectedSha256) {
          throw MediaCacheException(
            'MEDIA_HASH_MISMATCH: expected=$expectedSha256 actual=$actual',
          );
        }
      }
      return target.path;
    }

    if (await target.exists()) {
      final targetHash = await _computeSha256(target, isCancelled: isCancelled);
      final sourceHash = await _computeSha256(source, isCancelled: isCancelled);
      if (expectedSha256 != null && sourceHash != expectedSha256) {
        throw MediaCacheException(
          'MEDIA_HASH_MISMATCH: expected=$expectedSha256 actual=$sourceHash',
        );
      }
      if (targetHash == sourceHash) {
        return target.path;
      }
      if (!overwriteOnHashMismatch) {
        // Existing target has different content (even if same length): refuse without overwriting.
        throw MediaCacheException(
          'MEDIA_TARGET_HASH_MISMATCH: existing target hash=$targetHash does not match source=$sourceHash',
        );
      }
      // Derived cache (proxies): fall through to the atomic staging write,
      // whose rename replaces the existing target.
    }

    final stage = File('${target.path}.staging.${DateTime.now().microsecondsSinceEpoch}');
    final sink = stage.openWrite();
    final digestSink = _MediaDigestSink();
    final hashInput = sha256.startChunkedConversion(digestSink);
    var closed = false;
    try {
      await for (final chunk in source.openRead()) {
        if (isCancelled?.call() == true) {
          throw const MediaCacheException('MEDIA_IMPORT_CANCELLED');
        }
        hashInput.add(chunk);
        sink.add(chunk);
      }
      hashInput.close();
      await sink.flush();
      await sink.close();
      closed = true;
      final actualHash = digestSink.digest.toString();
      if (expectedSha256 != null && actualHash != expectedSha256) {
        if (await stage.exists()) {
          await stage.delete();
        }
        throw MediaCacheException(
          'MEDIA_HASH_MISMATCH: expected=$expectedSha256 actual=$actualHash',
        );
      }
      if (isCancelled?.call() == true) {
        if (await stage.exists()) {
          await stage.delete();
        }
        throw const MediaCacheException('MEDIA_IMPORT_CANCELLED');
      }
      await stage.rename(target.path);
    } catch (_) {
      if (!closed) {
        try {
          await sink.close();
        } catch (_) {}
      }
      if (await stage.exists()) {
        try {
          await stage.delete();
        } catch (_) {}
      }
      rethrow;
    }
    return target.path;
  }
  static String _safeExtension(String path) {
    final slash = path.lastIndexOf('/');
    final back = path.lastIndexOf(r'\');
    final sep = slash > back ? slash : back;
    final name = sep >= 0 ? path.substring(sep + 1) : path;
    final dot = name.lastIndexOf('.');
    if (dot <= 0 || dot == name.length - 1) return '';
    final ext = name.substring(dot).toLowerCase();
    return RegExp(r'^\.[a-z0-9]{1,12}$').hasMatch(ext) ? ext : '';
  }
}

/// Wraps a [ProxyGeneratorPort] so generated proxies are also copied into the
/// active draft's `<projectRoot>/proxies/`. The global cache copy is kept.
final class ProjectSandboxProxyGenerator implements ProxyGeneratorPort {
  ProjectSandboxProxyGenerator({
    required this.inner,
    required this.projectRootProvider,
  });

  final ProxyGeneratorPort inner;
  final String? Function() projectRootProvider;

  @override
  Future<ProxyArtifact> generate(MediaBinEntry entry, ProxyMode mode) async {
    final startRoot = projectRootProvider()?.trim();
    final artifact = await inner.generate(entry, mode);
    if (startRoot == null || startRoot.isEmpty) {
      return artifact;
    }
    if (projectRootProvider()?.trim() != startRoot) {
      // Draft/root switched mid-generation: never copy into the wrong draft.
      return artifact;
    }
    return ProjectSandboxMediaStore(projectRoot: startRoot)
        .importProxyArtifact(artifact);
  }
}

MediaCacheQuotaManager? bindRegisteredMediaCacheQuota() {
  final frames = MediaCacheDirectoryRegistry.framesDirectory;
  final peaks = MediaCacheDirectoryRegistry.peaksDirectory;
  final proxies = MediaCacheDirectoryRegistry.proxiesDirectory;
  if (frames == null && peaks == null && proxies == null) return null;
  final existing = MediaCacheDirectoryRegistry.manager;
  if (existing is MediaCacheQuotaManager &&
      existing.framesDirectory == frames &&
      existing.peaksDirectory == peaks &&
      existing.proxiesDirectory == proxies) {
    return existing;
  }
  final manager = MediaCacheQuotaManager(
    framesDirectory: frames,
    peaksDirectory: peaks,
    proxiesDirectory: proxies,
  );
  MediaCacheDirectoryRegistry.manager = manager;
  return manager;
}

final class _CacheEntry {
  _CacheEntry({
    required this.file,
    required this.kind,
    required this.bytes,
    required this.accessedMs,
    required this.pinned,
  });
  final File file;
  final MediaCacheKind kind;
  final int bytes;
  int accessedMs;
  bool pinned;
}

/// Disk quota and LRU for derived frames, peaks and proxies. Never deletes originals.
final class MediaCacheQuotaManager implements MediaCacheQuotaPort {
  MediaCacheQuotaManager({
    required this.framesDirectory,
    required this.peaksDirectory,
    required this.proxiesDirectory,
    int? quotaBytes,
    this.framesSoftLimitBytes = mediaCacheFramesSoftLimitBytes,
    this.peaksSoftLimitBytes = mediaCachePeaksSoftLimitBytes,
    this.proxiesSoftLimitBytes = mediaCacheProxiesSoftLimitBytes,
  }) : _quotaBytes = quotaBytes ?? mediaCacheDefaultQuotaBytes;

  final String? framesDirectory;
  final String? peaksDirectory;
  final String? proxiesDirectory;
  final int framesSoftLimitBytes;
  final int peaksSoftLimitBytes;
  final int proxiesSoftLimitBytes;
  int _quotaBytes;
  final _taskPins = <String>{};
  final _manualPins = <String>{};
  final _projectHashes = <String>{};

  @override
  int get quotaBytes => _quotaBytes;

  String get _configPath {
    final base = framesDirectory ?? peaksDirectory ?? proxiesDirectory ?? Directory.systemTemp.path;
    return '${Directory(base).parent.path}/media-cache-quota.json';
  }

  Future<void> loadSavedQuota() async {
    final file = File(_configPath);
    if (!await file.exists()) return;
    try {
      final doc = jsonDecode(await file.readAsString()) as Map<String, dynamic>;
      final value = doc['quotaBytes'];
      if (value is int) _quotaBytes = value.clamp(mediaCacheMinQuotaBytes, mediaCacheMaxQuotaBytes);
    } catch (_) {}
  }

  @override
  Future<void> setQuotaBytes(int bytes) async {
    if (bytes < mediaCacheMinQuotaBytes || bytes > mediaCacheMaxQuotaBytes) {
      throw const MediaCacheException('MEDIA_CACHE_QUOTA_RANGE');
    }
    _quotaBytes = bytes;
    final file = File(_configPath);
    await file.parent.create(recursive: true);
    await file.writeAsString(jsonEncode({'quotaBytes': bytes}), flush: true);
  }

  void pinTask(String path) => _taskPins.add(path);
  void unpinTask(String path) => _taskPins.remove(path);
  void pinEntry(String path) => _manualPins.add(path);
  void unpinEntry(String path) => _manualPins.remove(path);

  Future<void> noteWrite() async {
    await enforceQuota();
  }

  final _sourceByPath = <String, String>{};

  Future<void> rememberSource(String path, String sourceHash) async {
    _sourceByPath[path] = sourceHash;
    final file = File(_sourceIndexPath);
    await file.parent.create(recursive: true);
    final existing = await _readSourceIndex();
    existing[path] = sourceHash;
    await file.writeAsString(jsonEncode(existing), flush: true);
  }

  String get _sourceIndexPath {
    final base = framesDirectory ?? peaksDirectory ?? proxiesDirectory ?? Directory.systemTemp.path;
    return '${Directory(base).parent.path}/.cache-sources.json';
  }

  Future<Map<String, String>> _readSourceIndex() async {
    final file = File(_sourceIndexPath);
    if (!await file.exists()) return Map<String, String>.of(_sourceByPath);
    try {
      final doc = jsonDecode(await file.readAsString());
      if (doc is Map) {
        return {
          for (final e in doc.entries) '${e.key}': '${e.value}',
          ..._sourceByPath,
        };
      }
    } catch (_) {}
    return Map<String, String>.of(_sourceByPath);
  }

  @override
  void setProjectSourceHashes(Iterable<String> hashes) {
    _projectHashes
      ..clear()
      ..addAll(hashes);
  }

  bool _markedPinned(_CacheEntry entry) {
    return _manualPins.contains(entry.file.path) || entry.pinned;
  }

  bool _isPinned(_CacheEntry entry) {
    if (_taskPins.contains(entry.file.path)) return true;
    if (_manualPins.contains(entry.file.path) || entry.pinned) {
      final hash = _sourceByPath[entry.file.path];
      final referenced = hash != null && _projectHashes.contains(hash);
      // A marked pin protects the entry. Open-project references are protected
      // only when they are also marked pinned.
      if (referenced || _projectHashes.isEmpty || _markedPinned(entry)) return true;
    }
    return false;
  }

  Future<List<_CacheEntry>> _scan() async {
    final entries = <_CacheEntry>[];
    Future<void> scan(String? dir, MediaCacheKind kind) async {
      if (dir == null) return;
      final root = Directory(dir);
      if (!await root.exists()) return;
      await for (final entity in root.list(recursive: true, followLinks: false)) {
        if (entity is! File) continue;
        final name = entity.uri.pathSegments.isEmpty ? '' : entity.uri.pathSegments.last;
        if (name.endsWith('.stage') || name == 'media-cache-quota.json' || name == '.pins.json' || name == '.cache-sources.json') {
          continue;
        }
        final stat = await entity.stat();
        var accessed = stat.accessed.millisecondsSinceEpoch;
        final modified = stat.modified.millisecondsSinceEpoch;
        if (accessed <= 0) accessed = modified;
        entries.add(
          _CacheEntry(
            file: entity,
            kind: kind,
            bytes: stat.size,
            accessedMs: accessed < modified ? modified : accessed,
            pinned: false,
          ),
        );
      }
    }
    await scan(framesDirectory, MediaCacheKind.frames);
    await scan(peaksDirectory, MediaCacheKind.peaks);
    await scan(proxiesDirectory, MediaCacheKind.proxies);
    final pins = await _readPins();
    _sourceByPath.addAll(await _readSourceIndex());
    for (final entry in entries) {
      if (pins.contains(entry.file.path)) entry.pinned = true;
    }
    return entries;
  }

  Future<Set<String>> _readPins() async {
    final base = framesDirectory ?? peaksDirectory ?? proxiesDirectory;
    if (base == null) return {};
    final file = File('${Directory(base).parent.path}/.pins.json');
    if (!await file.exists()) return {};
    try {
      final doc = jsonDecode(await file.readAsString());
      if (doc is List) return doc.map((e) => '$e').toSet();
    } catch (_) {}
    return {};
  }

  MediaCacheUsage _usage(List<_CacheEntry> entries) {
    int sum(MediaCacheKind kind) =>
        entries.where((e) => e.kind == kind).fold<int>(0, (a, e) => a + e.bytes);
    return MediaCacheUsage(
      framesBytes: sum(MediaCacheKind.frames),
      peaksBytes: sum(MediaCacheKind.peaks),
      proxiesBytes: sum(MediaCacheKind.proxies),
      quotaBytes: _quotaBytes,
      pinnedCount: entries.where(_isPinned).length,
    );
  }

  @override
  Future<MediaCacheUsage> usage() async {
    await loadSavedQuota();
    return _usage(await _scan());
  }

  bool _over(List<_CacheEntry> entries) {
    final usage = _usage(entries);
    if (usage.totalBytes > _quotaBytes) return true;
    if (usage.framesBytes > framesSoftLimitBytes) return true;
    if (usage.peaksBytes > peaksSoftLimitBytes) return true;
    if (usage.proxiesBytes > proxiesSoftLimitBytes) return true;
    return false;
  }

  bool _settled(List<_CacheEntry> entries) {
    final usage = _usage(entries);
    final target = (_quotaBytes * 0.85).floor();
    if (usage.totalBytes > target) return false;
    if (usage.framesBytes > framesSoftLimitBytes) return false;
    if (usage.peaksBytes > peaksSoftLimitBytes) return false;
    if (usage.proxiesBytes > proxiesSoftLimitBytes) return false;
    return true;
  }

  Future<MediaCacheCleanupResult> _evict({
    required bool onlyIfOver,
    required bool clearUnpinned,
  }) async {
    await loadSavedQuota();
    final entries = await _scan();
    var removed = 0;
    if (onlyIfOver && !_over(entries) && !clearUnpinned) {
      return MediaCacheCleanupResult(usage: _usage(entries), removedBytes: 0);
    }
    final candidates = entries.where((e) => !_isPinned(e)).toList()
      ..sort((a, b) => a.accessedMs.compareTo(b.accessedMs));
    if (candidates.isEmpty && (clearUnpinned ? entries.isNotEmpty : _over(entries))) {
      final pinnedLeft = entries.where(_isPinned).isNotEmpty;
      if (pinnedLeft && (clearUnpinned || _over(entries))) {
        return MediaCacheCleanupResult(
          usage: _usage(entries),
          removedBytes: 0,
          message: mediaCacheAllPinnedMessage,
          blockedByPins: true,
        );
      }
    }
    for (final entry in candidates) {
      if (!clearUnpinned && _settled(entries)) break;
      if (clearUnpinned || !_settled(entries)) {
        if (await entry.file.exists()) {
          removed += entry.bytes;
          await entry.file.delete();
        }
        entries.remove(entry);
      }
    }
    final blocked = !clearUnpinned && !_settled(entries) && entries.isNotEmpty && entries.every(_isPinned);
    return MediaCacheCleanupResult(
      usage: _usage(entries),
      removedBytes: removed,
      message: blocked ? mediaCacheAllPinnedMessage : null,
      blockedByPins: blocked,
    );
  }

  @override
  Future<MediaCacheCleanupResult> enforceQuota() =>
      _evict(onlyIfOver: true, clearUnpinned: false);

  @override
  Future<MediaCacheCleanupResult> clearUnpinned() =>
      _evict(onlyIfOver: false, clearUnpinned: true);
}


final class _MediaDigestSink implements Sink<Digest> {
  late Digest digest;
  @override
  void add(Digest data) {
    digest = data;
  }

  @override
  void close() {}
}


/// Routes timeline [FilmstripCachePort] misses through a shared
/// [BackgroundTaskCoordinator] so filmstrip generation is visible to the
/// unified scheduler, respects queued/running user-export blocking, and takes
/// only one permit (the wrapped [FfmpegFilmstripExtractor] has
/// `managedByScheduler: true`). Disk cache hits return immediately without
/// waiting on the scheduler (R4 §3.3 & §4).
final class SchedulerManagedFilmstripCachePort
    implements FilmstripCachePort, FilmstripCancelPort {
  SchedulerManagedFilmstripCachePort({
    required this.extractor,
    BackgroundTaskCoordinator? coordinator,
    void Function()? ensureSignals,
  }) : _coordinator = coordinator,
       _ensureSignals = ensureSignals;

  final FfmpegFilmstripExtractor extractor;
  BackgroundTaskCoordinator? _coordinator;
  void Function()? _ensureSignals;
  final Map<String, String> _jobIdByRequestId = {};

  void bindCoordinator(
    BackgroundTaskCoordinator coordinator, {
    void Function()? ensureSignals,
  }) {
    _coordinator = coordinator;
    _ensureSignals = ensureSignals;
  }

  @override
  void cancelFilmstrip(String requestId) {
    extractor.cancelFilmstrip(requestId);
    final jobId = _jobIdByRequestId.remove(requestId);
    final coordinator = _coordinator;
    if (jobId != null && coordinator != null) {
      final existing = coordinator.scheduler.job(jobId);
      if (existing != null && existing.status.isActive) {
        coordinator.cancel(jobId);
      }
    }
  }

  @override
  Future<List<Uint8List>?> read(FilmstripRequest request) async {
    final cached = await extractor.readCached(request);
    if (cached != null) return cached;
    final coordinator = _coordinator;
    if (coordinator == null) {
      return extractor.read(request);
    }
    _ensureSignals?.call();
    final now = DateTime.now().toUtc();
    try {
      return await coordinator.runScheduled<List<Uint8List>>(
        BackgroundMediaJobRequest(
          fingerprint: 'filmstrip:${request.key}',
          priority: MediaJobPriority.selectedHighResProxy,
          kind: BackgroundTaskKind.filmstrip,
          writeLocks: {'filmstrip:${request.key}'},
          sourceId: request.source.assetId,
          estimatedBytes: request.frameCount * 32 * 1024,
          createdAt: now,
          metadata: {
            'sourceId': request.source.assetId,
            'sourceHash': request.source.sourceHash,
            'frameCount': '${request.frameCount}',
            if (request.requestId.isNotEmpty) 'requestId': request.requestId,
          },
        ),
        (context) async {
          context.cancellationToken.addListener(
            () => extractor.cancelFilmstrip(
              request.requestId.isNotEmpty ? request.requestId : context.job.jobId,
            ),
          );
          context.reportIndeterminateProgress(stage: 'extracting_filmstrip');
          final frames = await extractor.read(request);
          context.reportProgress(1.0, stage: 'completed');
          return frames;
        },
        onJobEnqueued: (jobId) {
          if (request.requestId.isNotEmpty) {
            _jobIdByRequestId[request.requestId] = jobId;
          }
        },
      );
    } on ScheduledTaskCanceledException {
      throw const MediaCacheException('FILMSTRIP_CANCELLED');
    } finally {
      if (request.requestId.isNotEmpty) {
        _jobIdByRequestId.remove(request.requestId);
      }
    }
  }
}

/// Routes timeline [WaveformPeakCachePort] misses through a shared
/// [BackgroundTaskCoordinator] so waveform extraction is visible to the
/// unified scheduler, respects queued/running user-export blocking, and takes
/// only one permit (the wrapped [FfmpegWaveformPeakExtractor] uses
/// `managedByScheduler: true` without injecting the shared scheduler into the
/// extractor's internal segment queue). Disk cache hits return immediately
/// without waiting on the scheduler (R4 §3.3 & §4).
final class SchedulerManagedWaveformCachePort
    implements WaveformPeakCachePort, WaveformPeakProgressPort {
  SchedulerManagedWaveformCachePort({
    required this.extractor,
    BackgroundTaskCoordinator? coordinator,
    void Function()? ensureSignals,
  }) : _coordinator = coordinator,
       _ensureSignals = ensureSignals;

  final FfmpegWaveformPeakExtractor extractor;
  BackgroundTaskCoordinator? _coordinator;
  void Function()? _ensureSignals;
  final Map<String, String> _jobIdBySourceHash = {};

  void bindCoordinator(
    BackgroundTaskCoordinator coordinator, {
    void Function()? ensureSignals,
  }) {
    _coordinator = coordinator;
    _ensureSignals = ensureSignals;
  }

  @override
  void hintPlayhead({required String sourceHash, required int sourceTimeUs}) =>
      extractor.hintPlayhead(sourceHash: sourceHash, sourceTimeUs: sourceTimeUs);

  @override
  void hintVisibleRange({
    required String sourceHash,
    required int startUs,
    required int endUs,
  }) => extractor.hintVisibleRange(
    sourceHash: sourceHash,
    startUs: startUs,
    endUs: endUs,
  );

  @override
  WaveformPeaks? peekPartial(MediaCacheSource source) =>
      extractor.peekPartial(source);

  @override
  double? progressOf(MediaCacheSource source) => extractor.progressOf(source);

  @override
  void cancelSource(String sourceHash) {
    extractor.cancelSource(sourceHash);
    final jobId = _jobIdBySourceHash.remove(sourceHash);
    final coordinator = _coordinator;
    if (jobId != null && coordinator != null) {
      final existing = coordinator.scheduler.job(jobId);
      if (existing != null && existing.status.isActive) {
        coordinator.cancel(jobId);
      }
    }
  }

  @override
  Future<WaveformPeaks?> read(MediaCacheSource source) async {
    final cached = await extractor.readCached(source);
    if (cached != null) return cached;
    final coordinator = _coordinator;
    if (coordinator == null) {
      return extractor.read(source);
    }
    _ensureSignals?.call();
    final key = waveformKey(source);
    final now = DateTime.now().toUtc();
    try {
      return await coordinator.runScheduled<WaveformPeaks>(
        BackgroundMediaJobRequest(
          fingerprint: 'waveform:$key',
          priority: MediaJobPriority.selectedHighResProxy,
          kind: BackgroundTaskKind.waveform,
          writeLocks: {'waveform:$key'},
          sourceId: source.assetId,
          estimatedBytes: 128 * 1024,
          createdAt: now,
          metadata: {
            'sourceId': source.assetId,
            'sourceHash': source.sourceHash,
          },
        ),
        (context) async {
          context.cancellationToken.addListener(
            () => extractor.cancelSource(source.sourceHash),
          );
          context.reportIndeterminateProgress(stage: 'extracting_waveform');
          final peaks = await extractor.read(source);
          context.reportProgress(1.0, stage: 'completed');
          return peaks;
        },
        onJobEnqueued: (jobId) {
          _jobIdBySourceHash[source.sourceHash] = jobId;
        },
      );
    } on ScheduledTaskCanceledException {
      return null;
    } finally {
      _jobIdBySourceHash.remove(source.sourceHash);
    }
  }
}
