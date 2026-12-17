/// Desktop post-compose remux for export size/fps (design 3.10).
/// Uses FFmpeg after the program compositor has already written the MP4.
library;

import 'dart:convert';
import 'dart:io';

import 'package:studio_interchange/studio_interchange.dart';

/// Remap an already-composed MP4 to [plan] size/fps. Audio stream is copied
/// (no resample). Video is re-encoded.
///
/// Frame-rate remap follows [deliveryFrameIndexForOutputFrame]: copy or drop
/// only — never blend. The FFmpeg `fps` filter is not used for the map because
/// it disagrees with that formula on non-integer ratios (e.g. 30→24).
Future<void> remuxExportPostCompose({
  required String sourcePath,
  required String outputPath,
  required ExportPostComposePlan plan,
  String ffmpegPath = 'ffmpeg',
}) async {
  if (!plan.needsRemap) {
    throw ArgumentError('remuxExportPostCompose requires a remap plan');
  }
  final level = h264LevelIdcForFrameSize(plan.outputWidth, plan.outputHeight);
  if (level == null) {
    throw StateError('ENCODER_LEVEL_LIMIT');
  }
  final levelStr = switch (level) {
    40 => '4.0',
    50 => '5.0',
    51 => '5.1',
    62 => '6.2',
    _ => '4.0',
  };

  if (!plan.needsFrameRateRemap) {
    // Size only: proportional scale + opaque black pad.
    final vf = exportPostComposeSizeFilter(plan.outputWidth, plan.outputHeight);
    final r = await Process.run(ffmpegPath, [
      '-y',
      '-hide_banner',
      '-i',
      sourcePath,
      '-vf',
      vf,
      '-c:v',
      'libx264',
      '-preset',
      'veryfast',
      '-profile:v',
      'main',
      '-level',
      levelStr,
      '-pix_fmt',
      'yuv420p',
      '-c:a',
      'copy',
      '-movflags',
      '+faststart',
      outputPath,
    ]);
    if (r.exitCode != 0 || !File(outputPath).existsSync()) {
      throw StateError('export post-compose remux failed: ${r.stderr}');
    }
    return;
  }

  await _remuxWithExactFrameMap(
    sourcePath: sourcePath,
    outputPath: outputPath,
    plan: plan,
    levelStr: levelStr,
    ffmpegPath: ffmpegPath,
  );
}

Future<void> _remuxWithExactFrameMap({
  required String sourcePath,
  required String outputPath,
  required ExportPostComposePlan plan,
  required String levelStr,
  required String ffmpegPath,
}) async {
  final work = await Directory.systemTemp.createTemp(
    'export_post_compose_map_',
  );
  try {
    final probe = await Process.run('ffprobe', [
      '-v',
      'error',
      '-select_streams',
      'v:0',
      '-show_entries',
      'stream=width,height,nb_frames',
      '-count_frames',
      '-of',
      'json',
      sourcePath,
    ]);
    if (probe.exitCode != 0) {
      throw StateError('export post-compose probe failed: ${probe.stderr}');
    }
    final info = jsonDecode(probe.stdout as String) as Map<String, dynamic>;
    final stream = (info['streams'] as List).first as Map<String, dynamic>;
    final srcW = stream['width'] as int;
    final srcH = stream['height'] as int;
    final nbFramesRaw = stream['nb_frames'];
    var srcCount = nbFramesRaw is String
        ? int.tryParse(nbFramesRaw)
        : nbFramesRaw is int
        ? nbFramesRaw
        : null;

    final rawIn = '${work.path}/in.rgb';
    final dec = await Process.run(ffmpegPath, [
      '-v',
      'error',
      '-y',
      '-i',
      sourcePath,
      '-pix_fmt',
      'rgb24',
      '-f',
      'rawvideo',
      rawIn,
    ]);
    if (dec.exitCode != 0 || !File(rawIn).existsSync()) {
      throw StateError('export post-compose decode failed: ${dec.stderr}');
    }
    final bytes = await File(rawIn).readAsBytes();
    final frameBytes = srcW * srcH * 3;
    if (frameBytes <= 0 || bytes.length % frameBytes != 0) {
      throw StateError('export post-compose raw size mismatch');
    }
    final decodedCount = bytes.length ~/ frameBytes;
    srcCount ??= decodedCount;
    if (decodedCount != srcCount) {
      // Prefer decoded count when nb_frames was wrong/missing.
      srcCount = decodedCount;
    }

    final outCount = plan.outputFrameCount;
    final rawOut = File('${work.path}/out.rgb');
    final sink = rawOut.openWrite();
    for (var k = 0; k < outCount; k++) {
      var n = deliveryFrameIndexForOutputFrame(
        outputFrame: k,
        sequenceFps: plan.sequenceFps,
        outputFps: plan.outputFps,
      );
      if (n < 0) n = 0;
      if (n >= srcCount) n = srcCount - 1;
      final start = n * frameBytes;
      sink.add(bytes.sublist(start, start + frameBytes));
    }
    await sink.close();

    final fpsArg = plan.outputFps.d == 1
        ? '${plan.outputFps.n}'
        : '${plan.outputFps.n}/${plan.outputFps.d}';
    final stagedVideo = '${work.path}/video.mp4';
    final encodeArgs = <String>[
      '-y',
      '-hide_banner',
      '-f',
      'rawvideo',
      '-pix_fmt',
      'rgb24',
      '-s',
      '${srcW}x$srcH',
      '-r',
      fpsArg,
      '-i',
      rawOut.path,
      '-frames:v',
      '$outCount',
    ];
    if (plan.needsSizeRemap) {
      encodeArgs.addAll([
        '-vf',
        exportPostComposeSizeFilter(plan.outputWidth, plan.outputHeight),
      ]);
    }
    encodeArgs.addAll([
      '-c:v',
      'libx264',
      '-preset',
      'veryfast',
      '-profile:v',
      'main',
      '-level',
      levelStr,
      '-pix_fmt',
      'yuv420p',
      '-an',
      stagedVideo,
    ]);
    final enc = await Process.run(ffmpegPath, encodeArgs);
    if (enc.exitCode != 0 || !File(stagedVideo).existsSync()) {
      throw StateError('export post-compose encode failed: ${enc.stderr}');
    }

    // Mux copied audio from the composed source when present.
    final mux = await Process.run(ffmpegPath, [
      '-y',
      '-hide_banner',
      '-i',
      stagedVideo,
      '-i',
      sourcePath,
      '-map',
      '0:v:0',
      '-map',
      '1:a:0?',
      '-c:v',
      'copy',
      '-c:a',
      'copy',
      '-shortest',
      '-movflags',
      '+faststart',
      outputPath,
    ]);
    if (mux.exitCode != 0 || !File(outputPath).existsSync()) {
      throw StateError('export post-compose mux failed: ${mux.stderr}');
    }
  } finally {
    if (await work.exists()) await work.delete(recursive: true);
  }
}

/// Convert export-file audio from the evaluated 48 kHz program sound to
/// [sampleRateHz] without re-evaluating program audio (design 3.10).
/// Keeps video stream; re-encodes AAC. Uses the existing native AAC bit rate
/// 192 kbps — does not invent a new product audio-bitrate tier.
Future<void> remuxExportAudioSampleRate({
  required String sourcePath,
  required String outputPath,
  required int sampleRateHz,
  required int expectedSampleCount,
  String ffmpegPath = 'ffmpeg',
  int audioBitrateBps = 192000,
}) async {
  if (sampleRateHz != 44100 && sampleRateHz != 48000) {
    throw ArgumentError('unsupported export audio sample rate: $sampleRateHz');
  }
  if (sampleRateHz == 48000) {
    throw ArgumentError('remuxExportAudioSampleRate is only for a rate change');
  }
  if (expectedSampleCount < 1) {
    throw ArgumentError('expectedSampleCount must be >= 1');
  }
  // aresample then atrim to the duration-keeping sample count (design 3.10).
  final r = await Process.run(ffmpegPath, [
    '-y',
    '-hide_banner',
    '-i',
    sourcePath,
    '-map',
    '0:v:0?',
    '-map',
    '0:a:0',
    '-c:v',
    'copy',
    '-af',
    'aresample=$sampleRateHz:async=1,atrim=end_sample=$expectedSampleCount,asetpts=N/SR/TB',
    '-c:a',
    'aac',
    '-ar',
    '$sampleRateHz',
    '-ac',
    '2',
    '-b:a',
    '$audioBitrateBps',
    '-movflags',
    '+faststart',
    outputPath,
  ]);
  if (r.exitCode != 0 || !File(outputPath).existsSync()) {
    throw StateError('export audio sample-rate remux failed: ${r.stderr}');
  }
}
