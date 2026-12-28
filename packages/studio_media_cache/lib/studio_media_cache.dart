library;

export 'proxy_relink.dart';

export 'high_res_proxy.dart';
export 'timeline_prerender.dart';
export 'timeline_filtergraph.dart';
export 'local_asr.dart';
export 'src/scheduler/scheduler.dart';
export 'src/playback/playback.dart';

import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

final class MediaCacheException implements Exception {
  const MediaCacheException(this.code);
  final String code;
  @override
  String toString() => code;
}

/// URI is an adapter locator, never an identity. Hash and stream facts are pinned.
final class MediaCacheSource {
  MediaCacheSource({
    required this.assetId,
    required this.sourceHash,
    required this.uri,
    required this.durationUs,
    this.sampleRate = 48000,
    this.channels = 1,
  }) {
    if (!RegExp(r'^[a-f0-9]{64}$').hasMatch(sourceHash) ||
        durationUs <= 0 ||
        sampleRate < 8000 ||
        sampleRate > 192000 ||
        channels < 1 ||
        channels > 8) {
      throw const MediaCacheException('MEDIA_SOURCE_INVALID');
    }
  }
  final String assetId, sourceHash, uri;
  final int durationUs, sampleRate, channels;
}

/// Sampling parameter version. Bumped when interval sampling replaced whole-source sampling.
const int filmstripSamplingVersion = 2;

final class FilmstripRequest {
  FilmstripRequest(
    this.source, {
    required this.frameCount,
    this.thumbWidth = 160,
    this.sourceInUs = 0,
    int? sourceSpanUs,
    this.samplingVersion = filmstripSamplingVersion,
    this.requestId = '',
    this.generation = 0,
  }) : sourceSpanUs =
           sourceSpanUs ??
           (source.durationUs - sourceInUs > 0
               ? source.durationUs - sourceInUs
               : source.durationUs) {
    if (frameCount < 1 ||
        frameCount > 128 ||
        thumbWidth < 16 ||
        thumbWidth > 1024 ||
        sourceInUs < 0 ||
        this.sourceSpanUs <= 0 ||
        samplingVersion < 1) {
      throw const MediaCacheException('FILMSTRIP_REQUEST_INVALID');
    }
  }
  final MediaCacheSource source;
  final int frameCount, thumbWidth;

  /// Clip source-in, microseconds into the source file.
  final int sourceInUs;

  /// Source interval length actually used by the clip: durationUs * rate.
  final int sourceSpanUs;
  final int samplingVersion;

  /// Not part of [key]. Used only to drop stale derived results.
  final String requestId;
  final int generation;

  /// Uniform sample inside [sourceInUs, sourceInUs + sourceSpanUs).
  int sampleTimeUs(int index) {
    final raw =
        sourceInUs + (sourceSpanUs * index / frameCount).floor();
    final last = source.durationUs > 1 ? source.durationUs - 1 : 0;
    if (raw < 0) return 0;
    if (raw > last) return last;
    return raw;
  }

  String get key => sha256
      .convert(
        utf8.encode(
          jsonEncode([
            'filmstrip-v$samplingVersion',
            source.assetId,
            source.sourceHash,
            source.durationUs,
            frameCount,
            thumbWidth,
            sourceInUs,
            sourceSpanUs,
            samplingVersion,
          ]),
        ),
      )
      .toString();
}

/// Drops derived filmstrip results whose generation or request id is no longer current.
/// Cancellation stops only the derived task; it never touches the source file.
final class FilmstripGenerationGate {
  final _generation = <String, int>{};
  final _requestId = <String, String>{};
  final _cancelled = <String>{};

  int begin(String slot, String requestId) {
    final next = (_generation[slot] ?? 0) + 1;
    _generation[slot] = next;
    _requestId[slot] = requestId;
    _cancelled.remove(slot);
    return next;
  }

  void cancel(String slot) {
    _cancelled.add(slot);
    _generation[slot] = (_generation[slot] ?? 0) + 1;
  }

  void drop(String slot) => cancel(slot);

  bool isCancelled(String slot) => _cancelled.contains(slot);

  bool isCurrent(String slot, int generation, String requestId) {
    if (_cancelled.contains(slot)) return false;
    return _generation[slot] == generation && _requestId[slot] == requestId;
  }
}

abstract interface class FilmstripCancelPort {
  void cancelFilmstrip(String requestId);
}

abstract interface class FilmstripCachePort {
  Future<List<Uint8List>?> read(FilmstripRequest request);
}

final class InMemoryFilmstripCache implements FilmstripCachePort {
  final _items = <String, List<Uint8List>>{};
  void put(FilmstripRequest request, List<Uint8List> frames) {
    if (frames.length != request.frameCount || frames.any((f) => !isPng(f))) {
      throw const MediaCacheException('FILMSTRIP_INVALID');
    }
    _items[request.key] = [for (final f in frames) Uint8List.fromList(f)];
  }

  @override
  Future<List<Uint8List>?> read(FilmstripRequest request) async =>
      _items[request.key]?.map(Uint8List.fromList).toList();
}

bool isPng(List<int> b) =>
    b.length >= 8 &&
    List.generate(8, (i) => b[i]).join(',') == '137,80,78,71,13,10,26,10';

const int waveformFormatVersion = 2;
const List<int> waveformPyramidBuckets = [256, 2048, 16384];

final class WaveformPeaks {
  WaveformPeaks({
    required this.sampleRate,
    required this.channels,
    required this.bucketFrames,
    required this.totalFrames,
    required List<double> minimum,
    required List<double> maximum,
    required List<double> rms,
    List<bool>? ready,
  }) : minimum = List.unmodifiable(minimum),
       maximum = List.unmodifiable(maximum),
       rms = List.unmodifiable(rms),
       ready = List.unmodifiable(
         ready ?? List<bool>.filled(minimum.length, true),
       ) {
    if (bucketFrames < 1) throw const MediaCacheException('WFPEAK_INVALID');
    final count = (totalFrames / bucketFrames).ceil();
    if (sampleRate < 8000 ||
        sampleRate > 192000 ||
        channels < 1 ||
        channels > 8 ||
        bucketFrames < 1 ||
        totalFrames < 1 ||
        count > 1000000 ||
        minimum.length != count ||
        maximum.length != count ||
        rms.length != count ||
        this.ready.length != count) {
      throw const MediaCacheException('WFPEAK_INVALID');
    }
    for (var i = 0; i < count; i++) {
      if (!this.ready[i]) continue;
      if (![minimum[i], maximum[i], rms[i]].every((v) => v.isFinite) ||
          minimum[i] > maximum[i] ||
          rms[i] < 0 ||
          minimum[i] < -1 ||
          maximum[i] > 1 ||
          rms[i] > 1) {
        throw const MediaCacheException('WFPEAK_INVALID');
      }
    }
  }
  final int sampleRate, channels, bucketFrames, totalFrames;
  final List<double> minimum, maximum, rms;

  /// False where the covering segment has not finished. Those buckets are blank.
  final List<bool> ready;

  bool get isComplete => ready.every((v) => v);
  int get readyCount => ready.where((v) => v).length;

  factory WaveformPeaks.fromInterleavedPcm(
    List<double> pcm, {
    int sampleRate = 48000,
    int channels = 1,
    int bucketFrames = 256,
  }) {
    if (channels < 1 ||
        channels > 8 ||
        bucketFrames < 1 ||
        pcm.isEmpty ||
        pcm.length % channels != 0 ||
        pcm.any((v) => !v.isFinite || v.abs() > 1)) {
      throw const MediaCacheException('PCM_INVALID');
    }
    final lo = <double>[], hi = <double>[], rms = <double>[];
    for (var i = 0; i < pcm.length; i += bucketFrames * channels) {
      final end = math.min(i + bucketFrames * channels, pcm.length);
      var min = 1.0, max = -1.0, sum = 0.0;
      for (var j = i; j < end; j++) {
        min = math.min(min, pcm[j]);
        max = math.max(max, pcm[j]);
        sum += pcm[j] * pcm[j];
      }
      lo.add(min);
      hi.add(max);
      rms.add(math.sqrt(sum / (end - i)));
    }
    return WaveformPeaks(
      sampleRate: sampleRate,
      channels: channels,
      bucketFrames: bucketFrames,
      totalFrames: pcm.length ~/ channels,
      minimum: lo,
      maximum: hi,
      rms: rms,
    );
  }

  /// Coarser pyramid level built from this level's ready buckets.
  WaveformPeaks coarsen(int targetBucketFrames) {
    if (targetBucketFrames < bucketFrames ||
        targetBucketFrames % bucketFrames != 0) {
      throw const MediaCacheException('WFPEAK_INVALID');
    }
    final ratio = targetBucketFrames ~/ bucketFrames;
    final count = (totalFrames / targetBucketFrames).ceil();
    final lo = <double>[], hi = <double>[], outRms = <double>[], outReady = <bool>[];
    for (var i = 0; i < count; i++) {
      final start = i * ratio;
      final end = math.min(start + ratio, minimum.length);
      var min = 1.0, max = -1.0, sum = 0.0, n = 0;
      var any = false;
      for (var j = start; j < end; j++) {
        if (!ready[j]) continue;
        any = true;
        min = math.min(min, minimum[j]);
        max = math.max(max, maximum[j]);
        sum += rms[j] * rms[j];
        n++;
      }
      if (!any) {
        lo.add(0);
        hi.add(0);
        outRms.add(0);
        outReady.add(false);
      } else {
        lo.add(min);
        hi.add(max);
        outRms.add(math.sqrt(sum / n));
        outReady.add(true);
      }
    }
    return WaveformPeaks(
      sampleRate: sampleRate,
      channels: channels,
      bucketFrames: targetBucketFrames,
      totalFrames: totalFrames,
      minimum: lo,
      maximum: hi,
      rms: outRms,
      ready: outReady,
    );
  }

  Map<int, WaveformPeaks> pyramid() {
    final fine = bucketFrames == 256 ? this : this;
    final levels = <int, WaveformPeaks>{fine.bucketFrames: fine};
    for (final bucket in waveformPyramidBuckets) {
      if (bucket > fine.bucketFrames && bucket % fine.bucketFrames == 0) {
        levels[bucket] = fine.coarsen(bucket);
      }
    }
    return levels;
  }

  /// Pick a pyramid level from timeline pixels-per-second.
  WaveformPeaks levelForPixelsPerSecond(double pps) {
    final levels = pyramid();
    if (pps >= 80) return levels[256] ?? this;
    if (pps >= 20) return levels[2048] ?? this;
    return levels[16384] ?? levels[2048] ?? this;
  }

  /// Slice peaks to the clip source interval and map that interval onto the clip.
  /// [sourceSpanUs] is durationUs * rate.
  List<double> sliceAbsPeaks({
    required int sourceInUs,
    required int sourceSpanUs,
  }) {
    if (minimum.isEmpty || sourceSpanUs <= 0) return const [];
    final startFrame = sourceInUs * sampleRate / 1e6;
    final endFrame = (sourceInUs + sourceSpanUs) * sampleRate / 1e6;
    final start = (startFrame / bucketFrames).floor().clamp(0, minimum.length);
    final end = (endFrame / bucketFrames).ceil().clamp(0, minimum.length);
    if (end <= start) return const [];
    return [
      for (var i = start; i < end; i++)
        if (!ready[i]) -1 else math.max(minimum[i].abs(), maximum[i].abs()),
    ];
  }

  Uint8List encode() {
    final levels = pyramid();
    Map<String, Object> pack(WaveformPeaks p) => {
      'bucketFrames': p.bucketFrames,
      'min': p.minimum,
      'max': p.maximum,
      'rms': p.rms,
      'ready': p.ready,
    };
    return Uint8List.fromList(
      utf8.encode(
        'WFPEAK\n${jsonEncode({
          'version': waveformFormatVersion,
          'sampleRate': sampleRate,
          'channels': channels,
          'bucketFrames': bucketFrames,
          'totalFrames': totalFrames,
          'min': minimum,
          'max': maximum,
          'rms': rms,
          'ready': ready,
          'levels': {
            for (final e in levels.entries) '${e.key}': pack(e.value),
          },
        })}',
      ),
    );
  }

  factory WaveformPeaks.decode(List<int> bytes) {
    try {
      if (bytes.length > 64000000) throw const FormatException();
      final text = utf8.decode(bytes);
      if (!text.startsWith('WFPEAK\n')) throw const FormatException();
      final d = jsonDecode(text.substring(7)) as Map<String, dynamic>;
      // Version 1 is the pre-pyramid format. Treat it as corrupt and rebuild.
      if (d['version'] != waveformFormatVersion) throw const FormatException();
      List<double> values(String key) =>
          (d[key] as List).map((v) => (v as num).toDouble()).toList();
      List<bool>? ready;
      if (d['ready'] is List) {
        ready = (d['ready'] as List).map((v) => v == true).toList();
      }
      return WaveformPeaks(
        sampleRate: d['sampleRate'] as int,
        channels: d['channels'] as int,
        bucketFrames: d['bucketFrames'] as int,
        totalFrames: d['totalFrames'] as int,
        minimum: values('min'),
        maximum: values('max'),
        rms: values('rms'),
        ready: ready,
      );
    } catch (_) {
      throw const MediaCacheException('WFPEAK_INVALID');
    }
  }
}

String waveformKey(MediaCacheSource s) => sha256
    .convert(
      utf8.encode(
        jsonEncode([
          'waveform-v2',
          s.assetId,
          s.sourceHash,
          s.sampleRate,
          s.channels,
          256,
          2048,
          16384,
        ]),
      ),
    )
    .toString();

abstract interface class WaveformPeakCachePort {
  Future<WaveformPeaks?> read(MediaCacheSource source);
}

final class InMemoryWaveformPeakCache implements WaveformPeakCachePort {
  final _data = <String, Uint8List>{};
  void put(MediaCacheSource source, WaveformPeaks peaks) {
    if (source.sampleRate != peaks.sampleRate ||
        source.channels != peaks.channels) {
      throw const MediaCacheException('WFPEAK_SOURCE_MISMATCH');
    }
    _data[waveformKey(source)] = peaks.encode();
  }

  @override
  Future<WaveformPeaks?> read(MediaCacheSource source) async {
    final bytes = _data[waveformKey(source)];
    return bytes == null ? null : WaveformPeaks.decode(bytes);
  }
}

/// Partial waveform view while segmented extraction is still running.
abstract interface class WaveformPeakProgressPort {
  WaveformPeaks? peekPartial(MediaCacheSource source);
  double? progressOf(MediaCacheSource source);
  void hintPlayhead({required String sourceHash, required int sourceTimeUs});
  void hintVisibleRange({
    required String sourceHash,
    required int startUs,
    required int endUs,
  });
  void cancelSource(String sourceHash);
}

enum MediaCacheKind { frames, peaks, proxies }

final class MediaCacheUsage {
  const MediaCacheUsage({
    required this.framesBytes,
    required this.peaksBytes,
    required this.proxiesBytes,
    required this.quotaBytes,
    required this.pinnedCount,
  });
  final int framesBytes, peaksBytes, proxiesBytes, quotaBytes, pinnedCount;
  int get totalBytes => framesBytes + peaksBytes + proxiesBytes;
}

final class MediaCacheCleanupResult {
  const MediaCacheCleanupResult({
    required this.usage,
    required this.removedBytes,
    this.message,
    this.blockedByPins = false,
  });
  final MediaCacheUsage usage;
  final int removedBytes;
  final String? message;
  final bool blockedByPins;
}

abstract interface class MediaCacheQuotaPort {
  Future<MediaCacheUsage> usage();
  Future<MediaCacheCleanupResult> enforceQuota();
  Future<MediaCacheCleanupResult> clearUnpinned();
  Future<void> setQuotaBytes(int bytes);
  int get quotaBytes;

  /// Hashes of media referenced by the open project.
  void setProjectSourceHashes(Iterable<String> hashes);
}

/// Hosts register local cache directories when extractors are constructed.
/// Web never registers, so the media bin shows the unavailable reason.
final class MediaCacheDirectoryRegistry {
  static String? framesDirectory;
  static String? peaksDirectory;
  static String? proxiesDirectory;
  static MediaCacheQuotaPort? manager;

  static void reset() {
    framesDirectory = null;
    peaksDirectory = null;
    proxiesDirectory = null;
    manager = null;
  }
}

const int mediaCacheDefaultQuotaBytes = 2 * 1024 * 1024 * 1024;
const int mediaCacheMinQuotaBytes = 256 * 1024 * 1024;
const int mediaCacheMaxQuotaBytes = 16 * 1024 * 1024 * 1024;
const int mediaCacheFramesSoftLimitBytes = 512 * 1024 * 1024;
const int mediaCachePeaksSoftLimitBytes = 256 * 1024 * 1024;
const int mediaCacheProxiesSoftLimitBytes = 1280 * 1024 * 1024;
const String mediaCacheAllPinnedMessage = '缓存均被当前任务或工程占用，无法自动清理';
const String mediaCacheWebUnavailableMessage = 'Web 端未配置本地媒体缓存目录';
