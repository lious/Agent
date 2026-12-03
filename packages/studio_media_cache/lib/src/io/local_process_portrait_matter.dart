import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:studio_motion_fx/studio_motion_fx.dart' as motion;

/// Desktop-only local portrait-matting runner. Not exported from the Web-safe library.
final class LocalProcessPortraitMatter implements motion.LocalPortraitMatter {
  LocalProcessPortraitMatter({
    this.python = '/workspace/venv-vision/bin/python',
    this.scriptPath,
    this.defaultModelDir = '/workspace/models/matting',
    this.timeout = const Duration(minutes: 5),
  });

  final String python;
  final String? scriptPath;
  final String defaultModelDir;
  final Duration timeout;

  @override
  String get runnerId => 'studio.local_matting.matte_portrait.v1';

  @override
  bool get isAvailable => true;

  @override
  bool get performsModelInference => true;

  @override
  String get availabilityNote =>
      '桌面端本地 ONNX Runtime + OpenCV Zoo PP-HumanSeg；权重在仓库外 /workspace/models/matting';

  String get _resolvedScript {
    if (scriptPath != null) return scriptPath!;
    final candidates = <String>[
      '${Directory.current.path}/tools/local_matting/matte_portrait.py',
      '${Directory.current.path}/../../tools/local_matting/matte_portrait.py',
      '/workspace/agent-foundation-20261125/tools/local_matting/matte_portrait.py',
    ];
    for (final c in candidates) {
      if (File(c).existsSync()) return c;
    }
    return candidates.first;
  }

  @override
  Future<motion.PortraitMatteResult> matte(
    motion.PortraitMatteRequest request,
  ) async {
    final media = File(request.mediaRef);
    if (!await media.exists()) {
      return motion.PortraitMatteResult.unavailable(
        reasonCode: motion.PortraitMatteUnavailableReasons.invalidRequest,
        runnerId: runnerId,
        request: request,
        message: 'input media not found: ${request.mediaRef}',
      );
    }
    final script = File(_resolvedScript);
    final py = File(python);
    if (!await script.exists() || !await py.exists()) {
      return motion.PortraitMatteResult.unavailable(
        reasonCode: motion.PortraitMatteUnavailableReasons.runnerUnavailable,
        runnerId: runnerId,
        request: request,
        message: 'matting runner missing (python=$python script=${script.path})',
      );
    }

    final tmp = await Directory.systemTemp.createTemp('studio-matting-');
    final outMedia = File('${tmp.path}/composite.mp4');
    final report = File('${tmp.path}/report.json');
    final bg = request.background;
    final args = <String>[
      script.path,
      '--input',
      request.mediaRef,
      '--output',
      outMedia.path,
      '--report',
      report.path,
      '--model-dir',
      defaultModelDir,
      '--background',
      switch (bg.mode) {
        motion.BackgroundReplacementMode.solidColor => 'solid_color',
        motion.BackgroundReplacementMode.gaussianBlur => 'gaussian_blur',
        motion.BackgroundReplacementMode.customImage => 'custom_image',
      },
      '--feather-radius',
      '${request.featherRadius}',
      '--media-ref',
      request.mediaRef,
    ];
    if (bg.solidColor != null) {
      args.addAll(['--solid-color', bg.solidColor!]);
    }
    if (bg.blurRadius != null) {
      args.addAll(['--blur-radius', '${bg.blurRadius}']);
    }
    if (bg.imageRef != null) {
      args.addAll(['--custom-image', bg.imageRef!]);
    }
    if (request.maxFrames != null) {
      args.addAll(['--max-frames', '${request.maxFrames}']);
    }
    if (request.targetFps != null) {
      args.addAll(['--target-fps', '${request.targetFps}']);
    }
    if (request.preferredModelId != null &&
        request.preferredModelId!.isNotEmpty) {
      args.addAll(['--preferred-model-id', request.preferredModelId!]);
    }

    try {
      final result = await Process.run(python, args).timeout(timeout);
      if (!await report.exists()) {
        final stderr = (result.stderr is String)
            ? result.stderr as String
            : utf8.decode(result.stderr as List<int>, allowMalformed: true);
        return motion.PortraitMatteResult.unavailable(
          reasonCode: motion.PortraitMatteUnavailableReasons.runnerUnavailable,
          runnerId: runnerId,
          request: request,
          message:
              'matting runner produced no report; exit=${result.exitCode} '
              'stderr=${stderr.trim()}',
        );
      }
      return motion.LocalPortraitMatteJsonParser.parseString(
        await report.readAsString(),
      );
    } on TimeoutException {
      return motion.PortraitMatteResult.unavailable(
        reasonCode: motion.PortraitMatteUnavailableReasons.runnerUnavailable,
        runnerId: runnerId,
        request: request,
        message: 'matting runner timed out after ${timeout.inSeconds}s',
      );
    } on ProcessException catch (e) {
      return motion.PortraitMatteResult.unavailable(
        reasonCode: motion.PortraitMatteUnavailableReasons.runnerUnavailable,
        runnerId: runnerId,
        request: request,
        message: 'failed to spawn matting runner: $e',
      );
    } on FormatException catch (e) {
      return motion.PortraitMatteResult.unavailable(
        reasonCode: motion.PortraitMatteUnavailableReasons.invalidRequest,
        runnerId: runnerId,
        request: request,
        message: 'invalid matting JSON: $e',
      );
    } finally {
      try {
        await tmp.delete(recursive: true);
      } catch (_) {}
    }
  }
}
