/// Desktop-only external-tool delegate. Never export from the Web-safe library.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import 'studio_media_cache.dart';

Future<void> _verify(MediaCacheSource source) async {
  final file = File(source.uri);
  if (!await file.exists()) throw const MediaCacheException('MEDIA_OFFLINE');
  if ((await sha256.bind(file.openRead()).first).toString() !=
      source.sourceHash) {
    throw const MediaCacheException('SOURCE_HASH_MISMATCH');
  }
}

Future<ProcessResult> _run(String binary, List<String> args) async {
  try {
    final result = await Process.run(
      binary,
      args,
      stdoutEncoding: null,
      stderrEncoding: utf8,
    ).timeout(const Duration(seconds: 60));
    if (result.exitCode != 0) {
      throw const MediaCacheException('FFMPEG_EXTRACTION_FAILED');
    }
    return result;
  } on ProcessException {
    throw const MediaCacheException('FFMPEG_UNAVAILABLE');
  }
}

final class FfmpegFilmstripExtractor implements FilmstripCachePort {
  FfmpegFilmstripExtractor({
    required this.cacheDirectory,
    this.ffmpeg = 'ffmpeg',
  });
  final String cacheDirectory, ffmpeg;
  @override
  Future<List<Uint8List>> read(FilmstripRequest request) async {
    await _verify(request.source);
    final root = await Directory(cacheDirectory).create(recursive: true);
    final frames = <Uint8List>[];
    for (var i = 0; i < request.frameCount; i++) {
      final file = File('${root.path}/${request.key}-$i.png');
      if (await file.exists()) {
        final bytes = await file.readAsBytes();
        if (isPng(bytes)) {
          frames.add(bytes);
          continue;
        }
      }
      final time = request.source.durationUs * i / request.frameCount / 1e6;
      final result = await _run(ffmpeg, [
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
      ]);
      final bytes = Uint8List.fromList(result.stdout as List<int>);
      if (!isPng(bytes)) throw const MediaCacheException('FILMSTRIP_INVALID');
      final temporary = await File('${file.path}.stage')
          .writeAsBytes(bytes, flush: true);
      await temporary.rename(file.path);
      frames.add(bytes);
    }
    return frames;
  }
}

final class FfmpegWaveformPeakExtractor implements WaveformPeakCachePort {
  FfmpegWaveformPeakExtractor({
    required this.cacheDirectory,
    this.ffmpeg = 'ffmpeg',
  });
  final String cacheDirectory, ffmpeg;
  @override
  Future<WaveformPeaks> read(MediaCacheSource source) async {
    await _verify(source);
    final root = await Directory(cacheDirectory).create(recursive: true);
    final file = File('${root.path}/${waveformKey(source)}.wfpeak');
    if (await file.exists()) {
      try {
        return WaveformPeaks.decode(await file.readAsBytes());
      } on MediaCacheException {
        /* Rebuild a corrupt derived cache, not the source. */
      }
    }
    // Bound decoded PCM: long-form background streaming is a later capability.
    if (source.durationUs > 60000000) {
      throw const MediaCacheException('PCM_EXTRACTION_LIMIT');
    }
    final result = await _run(ffmpeg, [
      '-v',
      'error',
      '-nostdin',
      '-i',
      source.uri,
      '-map',
      '0:a:0',
      '-vn',
      '-t',
      '60',
      '-ar',
      '${source.sampleRate}',
      '-ac',
      '${source.channels}',
      '-f',
      'f32le',
      '-c:a',
      'pcm_f32le',
      'pipe:1',
    ]);
    final raw = Uint8List.fromList(result.stdout as List<int>);
    if (raw.isEmpty || raw.length % 4 != 0) {
      throw const MediaCacheException('PCM_INVALID');
    }
    final data = ByteData.sublistView(raw);
    final values = [
      for (var i = 0; i < raw.length; i += 4) data.getFloat32(i, Endian.little),
    ];
    final peaks = WaveformPeaks.fromInterleavedPcm(
      values,
      sampleRate: source.sampleRate,
      channels: source.channels,
    );
    final temporary = await File('${file.path}.stage')
        .writeAsBytes(peaks.encode(), flush: true);
    await temporary.rename(file.path);
    return peaks;
  }
}
