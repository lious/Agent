import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../../timeline_prerender.dart';

export '../../timeline_prerender.dart'
    show PreRenderExecutorPort, PreRenderExecuteResult, UnavailablePreRenderExecutor;

/// Desktop FFmpeg executor for dirty timeline pre-render segments.
final class FfmpegPreRenderExecutor implements PreRenderExecutorPort {
  FfmpegPreRenderExecutor({this.ffmpegPath = 'ffmpeg'});

  final String ffmpegPath;

  @override
  Future<PreRenderExecuteResult> renderSegment({
    required String sourcePath,
    required TimelinePreRenderSegment segment,
    required String outputPath,
    void Function(double progress)? onProgress,
    FutureOr<bool> Function()? shouldCancel,
  }) async {
    final source = File(sourcePath);
    if (!await source.exists()) {
      throw StateError('pre-render source missing: $sourcePath');
    }
    final out = File(outputPath);
    if (await out.exists() && await out.length() > 0) {
      onProgress?.call(1);
      return PreRenderExecuteResult(
        segmentId: segment.id,
        outputPath: outputPath,
        cacheHit: true,
        cancelled: false,
        sizeBytes: await out.length(),
      );
    }

    await out.parent.create(recursive: true);
    final stagePath =
        '${out.parent.path}/.stage.prerender.${segment.id}.${DateTime.now().microsecondsSinceEpoch}.mp4';
    final stage = File(stagePath);
    final startSec = segment.startMs / 1000.0;
    final durationSec = segment.durationMs / 1000.0;
    final args = <String>[
      '-y',
      '-hide_banner',
      '-ss',
      startSec.toStringAsFixed(3),
      '-i',
      sourcePath,
      '-t',
      durationSec.toStringAsFixed(3),
      '-c:v',
      'libx264',
      '-preset',
      'ultrafast',
      '-tune',
      'zerolatency',
      '-g',
      '15',
      '-an',
      '-movflags',
      '+faststart',
      '-progress',
      'pipe:1',
      '-nostats',
      stagePath,
    ];

    final process = await Process.start(ffmpegPath, args);
    var cancelled = false;
    Timer? poll;
    if (shouldCancel != null) {
      poll = Timer.periodic(const Duration(milliseconds: 120), (_) async {
        if (cancelled) return;
        if (await shouldCancel()) {
          cancelled = true;
          process.kill(ProcessSignal.sigkill);
        }
      });
    }
    process.stdout.transform(utf8.decoder).listen((chunk) {
      for (final line in chunk.split('\n')) {
        if (line.trim() == 'progress=end') onProgress?.call(1);
        if (line.startsWith('out_time_ms=')) onProgress?.call(0.5);
      }
    });
    final errBuf = StringBuffer();
    process.stderr.transform(utf8.decoder).listen(errBuf.write);
    final code = await process.exitCode;
    poll?.cancel();

    if (cancelled) {
      if (await stage.exists()) await stage.delete();
      return PreRenderExecuteResult(
        segmentId: segment.id,
        outputPath: outputPath,
        cacheHit: false,
        cancelled: true,
        sizeBytes: 0,
      );
    }
    if (code != 0 || !await stage.exists()) {
      if (await stage.exists()) await stage.delete();
      throw StateError('ffmpeg pre-render failed (exit $code): $errBuf');
    }
    if (await out.exists()) await out.delete();
    await stage.rename(outputPath);
    final len = await File(outputPath).length();
    onProgress?.call(1);
    return PreRenderExecuteResult(
      segmentId: segment.id,
      outputPath: outputPath,
      cacheHit: false,
      cancelled: false,
      sizeBytes: len,
    );
  }
}
