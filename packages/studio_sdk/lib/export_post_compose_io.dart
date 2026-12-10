/// Desktop post-compose remux for export size/fps (design 3.10).
/// Uses FFmpeg after the program compositor has already written the MP4.
library;

import 'dart:io';

import 'package:studio_interchange/studio_interchange.dart';

/// Remap an already-composed MP4 to [plan] size/fps. Audio stream is copied
/// (no resample). Video is re-encoded; fps filter duplicates/drops only.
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
  final filters = <String>[];
  if (plan.needsSizeRemap) {
    filters.add(
      exportPostComposeSizeFilter(plan.outputWidth, plan.outputHeight),
    );
  }
  if (plan.needsFrameRateRemap) {
    final fps = plan.outputFps.n / plan.outputFps.d;
    // fps filter duplicates/drops; it does not blend or invent motion.
    filters.add('fps=$fps');
  }
  final vf = filters.join(',');
  final args = <String>[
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
  ];
  final r = await Process.run(ffmpegPath, args);
  if (r.exitCode != 0 || !File(outputPath).existsSync()) {
    throw StateError('export post-compose remux failed: ${r.stderr}');
  }
}
