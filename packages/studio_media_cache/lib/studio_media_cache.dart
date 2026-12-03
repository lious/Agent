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

final class FilmstripRequest {
  FilmstripRequest(
    this.source, {
    required this.frameCount,
    this.thumbWidth = 160,
  }) {
    if (frameCount < 1 ||
        frameCount > 128 ||
        thumbWidth < 16 ||
        thumbWidth > 1024) {
      throw const MediaCacheException('FILMSTRIP_REQUEST_INVALID');
    }
  }
  final MediaCacheSource source;
  final int frameCount, thumbWidth;
  String get key => sha256
      .convert(
        utf8.encode(
          jsonEncode([
            'filmstrip-v1',
            source.assetId,
            source.sourceHash,
            source.durationUs,
            frameCount,
            thumbWidth,
          ]),
        ),
      )
      .toString();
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

final class WaveformPeaks {
  WaveformPeaks({
    required this.sampleRate,
    required this.channels,
    required this.bucketFrames,
    required this.totalFrames,
    required List<double> minimum,
    required List<double> maximum,
    required List<double> rms,
  }) : minimum = List.unmodifiable(minimum),
       maximum = List.unmodifiable(maximum),
       rms = List.unmodifiable(rms) {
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
        rms.length != count) {
      throw const MediaCacheException('WFPEAK_INVALID');
    }
    for (var i = 0; i < count; i++) {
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
  Uint8List encode() => Uint8List.fromList(
    utf8.encode(
      'WFPEAK\n${jsonEncode({'version': 1, 'sampleRate': sampleRate, 'channels': channels, 'bucketFrames': bucketFrames, 'totalFrames': totalFrames, 'min': minimum, 'max': maximum, 'rms': rms})}',
    ),
  );
  factory WaveformPeaks.decode(List<int> bytes) {
    try {
      if (bytes.length > 64000000) throw const FormatException();
      final text = utf8.decode(bytes);
      if (!text.startsWith('WFPEAK\n')) throw const FormatException();
      final d = jsonDecode(text.substring(7)) as Map<String, dynamic>;
      if (d['version'] != 1) throw const FormatException();
      List<double> values(String key) =>
          (d[key] as List).map((v) => (v as num).toDouble()).toList();
      return WaveformPeaks(
        sampleRate: d['sampleRate'] as int,
        channels: d['channels'] as int,
        bucketFrames: d['bucketFrames'] as int,
        totalFrames: d['totalFrames'] as int,
        minimum: values('min'),
        maximum: values('max'),
        rms: values('rms'),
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
          'waveform-v1',
          s.assetId,
          s.sourceHash,
          s.sampleRate,
          s.channels,
          256,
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
