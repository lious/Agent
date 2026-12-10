import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../../high_res_proxy.dart';

export '../../high_res_proxy.dart'
    show ProxyTranscoderPort, ProxyTranscodeResult, UnavailableProxyTranscoder;

/// Desktop FFmpeg proxy transcoder with progress, atomic stage files, cancel.
final class FfmpegProxyTranscoder implements ProxyTranscoderPort {
  FfmpegProxyTranscoder({this.ffmpegPath = 'ffmpeg'});

  final String ffmpegPath;

  @override
  Future<ProxyTranscodeResult> transcode({
    required String sourcePath,
    required String outputPath,
    required HighResProxyPlan plan,
    void Function(double progress)? onProgress,
    FutureOr<bool> Function()? shouldCancel,
  }) async {
    if (plan.tier == HighResProxyTier.proxy720p &&
        !HighResProxyPolicy.shouldGenerateProxy720p(
          sourceWidth: plan.sourceWidth,
          sourceHeight: plan.sourceHeight,
        )) {
      // Design 3.10: no proxy 720P when source short side <= 720. Refuse even
      // if a caller hand-built a plan; never write a same-size or upscaled file.
      throw StateError(
        'proxy720p is not generated when source short side is <= 720',
      );
    }
    final source = File(sourcePath);
    if (!await source.exists()) {
      throw StateError('proxy source missing: $sourcePath');
    }
    final out = File(outputPath);
    if (await out.exists()) {
      final len = await out.length();
      if (len > 0) {
        onProgress?.call(1);
        return ProxyTranscodeResult(
          outputPath: outputPath,
          cacheHit: true,
          cancelled: false,
          outputWidth: plan.outputWidth,
          outputHeight: plan.outputHeight,
          sizeBytes: len,
        );
      }
    }

    await out.parent.create(recursive: true);
    final base = out.uri.pathSegments.last;
    final stagePath =
        '${out.parent.path}/.stage.$base.${DateTime.now().microsecondsSinceEpoch}.mp4';
    final stage = File(stagePath);
    final filter = proxyVideoFilter(plan);
    final args = <String>[
      '-y',
      '-hide_banner',
      '-i',
      sourcePath,
      '-vf',
      filter,
      '-c:v',
      'libx264',
      '-preset',
      'veryfast',
      '-b:v',
      '${plan.targetBitrateKbps}k',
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
        if (line.startsWith('out_time_ms=')) {
          onProgress?.call(0.5);
        } else if (line.trim() == 'progress=end') {
          onProgress?.call(1);
        }
      }
    });
    final errBuf = StringBuffer();
    process.stderr.transform(utf8.decoder).listen(errBuf.write);
    final code = await process.exitCode;
    poll?.cancel();

    if (cancelled) {
      if (await stage.exists()) await stage.delete();
      return ProxyTranscodeResult(
        outputPath: outputPath,
        cacheHit: false,
        cancelled: true,
        outputWidth: plan.outputWidth,
        outputHeight: plan.outputHeight,
        sizeBytes: 0,
      );
    }
    if (code != 0 || !await stage.exists()) {
      if (await stage.exists()) await stage.delete();
      throw StateError('ffmpeg proxy failed (exit $code): $errBuf');
    }
    if (await out.exists()) await out.delete();
    await stage.rename(outputPath);
    final len = await File(outputPath).length();
    onProgress?.call(1);
    return ProxyTranscodeResult(
      outputPath: outputPath,
      cacheHit: false,
      cancelled: false,
      outputWidth: plan.outputWidth,
      outputHeight: plan.outputHeight,
      sizeBytes: len,
    );
  }
}
