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
    final process = await Process.start(binary, args);
    Future<List<int>> output() async {
      final bytes = <int>[];
      await for (final chunk in process.stdout) {
        if (bytes.length + chunk.length > 64000000) {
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
  });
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
      await File(output).rename(destination);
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
