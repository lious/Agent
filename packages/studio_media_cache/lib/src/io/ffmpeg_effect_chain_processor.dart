/// Desktop-only FFmpeg processor that materializes a clip's upstream visual
/// effect chain into a fingerprint-keyed intermediate video file.
/// Never export from the Web-safe library.
library;

import 'dart:io';

import '../scheduler/effect_dependency_graph.dart';

/// Result of running an external ffmpeg process.
final class FfmpegProcessOutcome {
  const FfmpegProcessOutcome({required this.exitCode, required this.stderr});

  final int exitCode;
  final String stderr;
}

typedef FfmpegProcessRunner =
    Future<FfmpegProcessOutcome> Function(String binary, List<String> args);

Future<FfmpegProcessOutcome> _defaultProcessRunner(
  String binary,
  List<String> args,
) async {
  try {
    final result = await Process.run(binary, args);
    return FfmpegProcessOutcome(
      exitCode: result.exitCode,
      stderr: '${result.stderr}',
    );
  } on ProcessException catch (e) {
    return FfmpegProcessOutcome(exitCode: -1, stderr: e.message);
  }
}

/// Applies ordered upstream visual effects to a clip range via FFmpeg and
/// writes a deterministic fingerprint-keyed intermediate file.
/// Fails honestly on FFmpeg errors without falling back to the raw source.
final class FfmpegEffectChainProcessor implements EffectChainProcessor {
  FfmpegEffectChainProcessor({
    required this.outputDirectory,
    this.ffmpegBinary = 'ffmpeg',
    FfmpegProcessRunner? processRunner,
  }) : _processRunner = processRunner ?? _defaultProcessRunner;

  final String outputDirectory;
  final String ffmpegBinary;
  final FfmpegProcessRunner _processRunner;

  @override
  bool get isAvailable => true;

  @override
  String get capabilityNote => '本地 FFmpeg 效果链处理器（桌面端）';

  static String buildFilterExpression(List<ClipEffectSpec> effects) {
    final filters = <String>[];
    for (final fx in effects) {
      if (!fx.enabled) continue;
      switch (fx.type) {
        case 'crop':
          final left = ((fx.parameters['left'] as num?) ?? 0).toDouble().clamp(0.0, 0.45);
          final right = ((fx.parameters['right'] as num?) ?? 0).toDouble().clamp(0.0, 0.45);
          final top = ((fx.parameters['top'] as num?) ?? 0).toDouble().clamp(0.0, 0.45);
          final bottom = ((fx.parameters['bottom'] as num?) ?? 0).toDouble().clamp(0.0, 0.45);
          final wFactor = (1.0 - left - right).clamp(0.1, 1.0);
          final hFactor = (1.0 - top - bottom).clamp(0.1, 1.0);
          filters.add(
            'crop=iw*${wFactor.toStringAsFixed(4)}:ih*${hFactor.toStringAsFixed(4)}:iw*${left.toStringAsFixed(4)}:ih*${top.toStringAsFixed(4)}',
          );
        case 'colorBasic':
          final exposure = ((fx.parameters['exposure'] as num?) ?? 0).toDouble().clamp(-1.0, 1.0);
          final contrast = ((fx.parameters['contrast'] as num?) ?? 1.0).toDouble().clamp(0.0, 2.0);
          final saturation = ((fx.parameters['saturation'] as num?) ?? 1.0).toDouble().clamp(0.0, 3.0);
          filters.add(
            'eq=brightness=${exposure.toStringAsFixed(3)}:contrast=${contrast.toStringAsFixed(3)}:saturation=${saturation.toStringAsFixed(3)}',
          );
        case 'opacity':
          final alpha = ((fx.parameters['opacity'] as num?) ?? 1.0).toDouble().clamp(0.0, 1.0);
          filters.add('format=rgba,colorchannelmixer=aa=${alpha.toStringAsFixed(3)}');
        case 'blur':
          final radius = ((fx.parameters['radius'] as num?) ?? 2.0).toDouble().clamp(0.5, 20.0);
          filters.add('gblur=sigma=${radius.toStringAsFixed(2)}');
        default:
          filters.add('null');
      }
    }
    return filters.isEmpty ? 'null' : filters.join(',');
  }

  @override
  Future<EffectChainProcessResult> process(
    EffectChainProcessRequest request,
  ) async {
    if (request.sourcePath.trim().isEmpty) {
      return const EffectChainProcessResult.failure(
        errorCode: 'EFFECT_CHAIN_MISSING_SOURCE',
        message: '源媒体路径为空，无法生成效果链中间产物',
      );
    }
    final fpPrefix = request.inputFingerprint.length >= 16
        ? request.inputFingerprint.substring(0, 16)
        : request.inputFingerprint;
    final safeClip = request.clipId.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    final outPath = '$outputDirectory/effect_chain_${safeClip}_$fpPrefix.mp4';

    final startSec = (request.sourceStartUs / 1000000.0).toStringAsFixed(6);
    final durationUs = request.sourceEndUs - request.sourceStartUs;
    final args = <String>[
      '-y',
      '-ss',
      startSec,
      '-i',
      request.sourcePath,
      if (durationUs > 0) ...[
        '-t',
        (durationUs / 1000000.0).toStringAsFixed(6),
      ],
      '-vf',
      buildFilterExpression(request.effects),
      '-c:v',
      'libx264',
      '-preset',
      'ultrafast',
      '-an',
      outPath,
    ];

    final outcome = await _processRunner(ffmpegBinary, args);
    if (outcome.exitCode != 0) {
      return EffectChainProcessResult.failure(
        errorCode: outcome.exitCode == -1
            ? 'FFMPEG_UNAVAILABLE'
            : 'FFMPEG_EFFECT_CHAIN_FAILED',
        message: outcome.stderr.trim().isEmpty
            ? 'FFmpeg 效果链处理失败（exitCode=${outcome.exitCode}）'
            : outcome.stderr.trim(),
      );
    }
    return EffectChainProcessResult.ok(outputPath: outPath);
  }
}
