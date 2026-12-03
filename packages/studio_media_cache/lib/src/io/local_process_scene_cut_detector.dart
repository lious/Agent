import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:studio_nle_ops/studio_nle_ops.dart' as nle;

/// Desktop-only local scene-cut detector. Not exported from the Web-safe library.
final class LocalProcessSceneCutDetector implements nle.LocalSceneCutDetector {
  LocalProcessSceneCutDetector({
    this.python = '/workspace/venv-vision/bin/python',
    this.scriptPath,
    this.timeout = const Duration(minutes: 3),
  });

  final String python;
  final String? scriptPath;
  final Duration timeout;

  @override
  String get engineId => 'studio.local_scene.hsv_framediff.v1';

  @override
  bool get isAvailable => true;

  @override
  bool get performsModelInference => false;

  @override
  String get availabilityNote =>
      '桌面端本地 HSV 帧差镜头切点检测；无深度模型权重入库。';

  String get _resolvedScript {
    if (scriptPath != null) return scriptPath!;
    final candidates = <String>[
      '${Directory.current.path}/tools/local_scene/detect_scenes.py',
      '${Directory.current.path}/../../tools/local_scene/detect_scenes.py',
      '/workspace/agent-foundation-20261125/tools/local_scene/detect_scenes.py',
    ];
    for (final c in candidates) {
      if (File(c).existsSync()) return c;
    }
    return candidates.first;
  }

  @override
  Future<nle.SceneCutDetectResult> detect(
    nle.SceneCutDetectRequest request,
  ) async {
    request.validate();
    final media = File(request.mediaRef);
    if (!await media.exists()) {
      return nle.SceneCutDetectResult.unavailable(
        reasonCode: nle.SceneCutUnavailableReasons.emptyMedia,
        engineId: engineId,
        message: 'scene video not found: ${request.mediaRef}',
        mediaRef: request.mediaRef,
        threshold: request.sensitivityThreshold,
        minSceneDurationMs: request.minSceneDurationMs,
      );
    }
    final script = File(_resolvedScript);
    final py = File(python);
    if (!await script.exists() || !await py.exists()) {
      return nle.SceneCutDetectResult.unavailable(
        reasonCode: nle.SceneCutUnavailableReasons.runnerUnavailable,
        engineId: engineId,
        message:
            'scene-cut runner missing (python=$python script=${script.path})',
        mediaRef: request.mediaRef,
        threshold: request.sensitivityThreshold,
        minSceneDurationMs: request.minSceneDurationMs,
      );
    }

    final tmp = await Directory.systemTemp.createTemp('studio-scene-');
    final report = File('${tmp.path}/scene_cuts.json');
    final args = <String>[
      script.path,
      '--input',
      request.mediaRef,
      '--output-json',
      report.path,
      '--threshold',
      '${request.sensitivityThreshold}',
      '--min-scene-ms',
      '${request.minSceneDurationMs}',
      '--media-ref',
      request.mediaRef,
      if (request.startMs != null) ...['--start-ms', '${request.startMs}'],
      if (request.endMs != null) ...['--end-ms', '${request.endMs}'],
    ];

    try {
      final result = await Process.run(python, args).timeout(timeout);
      if (await report.exists()) {
        return nle.LocalSceneCutDetectJsonParser.parseString(await report.readAsString());
      }
      final stdout = (result.stdout is String)
          ? result.stdout as String
          : utf8.decode(result.stdout as List<int>, allowMalformed: true);
      final stderr = (result.stderr is String)
          ? result.stderr as String
          : utf8.decode(result.stderr as List<int>, allowMalformed: true);
      final lines = stdout
          .trim()
          .split('\n')
          .map((l) => l.trim())
          .where((l) => l.isNotEmpty)
          .toList();
      if (lines.isNotEmpty) {
        try {
          return nle.LocalSceneCutDetectJsonParser.parseString(lines.last);
        } catch (_) {}
      }
      return nle.SceneCutDetectResult.unavailable(
        reasonCode: nle.SceneCutUnavailableReasons.runnerUnavailable,
        engineId: engineId,
        message:
            'scene-cut produced no report; exit=${result.exitCode} '
            'stderr=${stderr.trim()}',
        mediaRef: request.mediaRef,
        threshold: request.sensitivityThreshold,
        minSceneDurationMs: request.minSceneDurationMs,
      );
    } on TimeoutException {
      return nle.SceneCutDetectResult.unavailable(
        reasonCode: nle.SceneCutUnavailableReasons.runnerUnavailable,
        engineId: engineId,
        message: 'scene-cut timed out after ${timeout.inSeconds}s',
        mediaRef: request.mediaRef,
        threshold: request.sensitivityThreshold,
        minSceneDurationMs: request.minSceneDurationMs,
      );
    } on ProcessException catch (e) {
      return nle.SceneCutDetectResult.unavailable(
        reasonCode: nle.SceneCutUnavailableReasons.runnerUnavailable,
        engineId: engineId,
        message: 'failed to spawn scene-cut runner: $e',
        mediaRef: request.mediaRef,
        threshold: request.sensitivityThreshold,
        minSceneDurationMs: request.minSceneDurationMs,
      );
    } on FormatException catch (e) {
      return nle.SceneCutDetectResult.unavailable(
        reasonCode: nle.SceneCutUnavailableReasons.invalidRequest,
        engineId: engineId,
        message: 'invalid scene-cut JSON: $e',
        mediaRef: request.mediaRef,
        threshold: request.sensitivityThreshold,
        minSceneDurationMs: request.minSceneDurationMs,
      );
    } finally {
      try {
        await tmp.delete(recursive: true);
      } catch (_) {}
    }
  }
}
