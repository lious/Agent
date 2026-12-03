import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:studio_motion_fx/studio_motion_fx.dart' as motion;

/// Desktop-only local vision runner. Not exported from the Web-safe library.
final class LocalProcessVisionTracker implements motion.LocalVisionTracker {
  LocalProcessVisionTracker({
    this.python = '/workspace/venv-vision/bin/python',
    this.scriptPath,
    this.defaultModelDir = '/workspace/models/vision',
    this.timeout = const Duration(minutes: 3),
    this.downloadYunetIfMissing = false,
  });

  final String python;
  final String? scriptPath;
  final String defaultModelDir;
  final Duration timeout;
  final bool downloadYunetIfMissing;

  @override
  String get runnerId => 'studio.local_vision.track_subject.v1';

  @override
  bool get isAvailable => true;

  @override
  bool get performsModelInference => true;

  @override
  String get availabilityNote =>
      '桌面端本地 OpenCV YuNet/HOG 视觉追踪；权重在仓库外 /workspace/models/vision';

  String get _resolvedScript {
    if (scriptPath != null) return scriptPath!;
    final candidates = <String>[
      '${Directory.current.path}/tools/local_vision/track_subject.py',
      '${Directory.current.path}/../../tools/local_vision/track_subject.py',
      '/workspace/agent-foundation-20261125/tools/local_vision/track_subject.py',
    ];
    for (final c in candidates) {
      if (File(c).existsSync()) return c;
    }
    return candidates.first;
  }

  @override
  Future<motion.VisionTrackResult> track(
    motion.VisionTrackRequest request,
  ) async {
    final media = File(request.mediaRef);
    if (!await media.exists()) {
      return motion.VisionTrackResult.unavailable(
        reasonCode: motion.VisionUnavailableReasons.invalidRequest,
        runnerId: runnerId,
        request: request,
        honesty: 'input video not found: ${request.mediaRef}',
      );
    }
    final script = File(_resolvedScript);
    final py = File(python);
    if (!await script.exists() || !await py.exists()) {
      return motion.VisionTrackResult.unavailable(
        reasonCode: motion.VisionUnavailableReasons.runnerUnavailable,
        runnerId: runnerId,
        request: request,
        honesty:
            'vision runner missing (python=$python script=${script.path})',
      );
    }

    final tmp = await Directory.systemTemp.createTemp('studio-vision-');
    final out = File('${tmp.path}/track.json');
    final args = <String>[
      script.path,
      '--input',
      request.mediaRef,
      '--output',
      out.path,
      '--model-dir',
      defaultModelDir,
      '--preference',
      request.subjectPreference.name,
      '--confidence-threshold',
      '${request.confidenceThreshold}',
      '--media-ref',
      request.mediaRef,
    ];
    if (request.startTimeMs != null) {
      args.addAll(['--start-ms', '${request.startTimeMs}']);
    }
    if (request.endTimeMs != null) {
      args.addAll(['--end-ms', '${request.endTimeMs}']);
    }
    if (downloadYunetIfMissing) args.add('--download-yunet');

    try {
      final result = await Process.run(python, args).timeout(timeout);
      final stderr = (result.stderr is String)
          ? result.stderr as String
          : utf8.decode(result.stderr as List<int>, allowMalformed: true);
      if (!await out.exists()) {
        // Some runners print JSON to stdout on error.
        final stdout = (result.stdout is String)
            ? result.stdout as String
            : utf8.decode(result.stdout as List<int>, allowMalformed: true);
        final lines = stdout
            .trim()
            .split('\n')
            .map((l) => l.trim())
            .where((l) => l.isNotEmpty)
            .toList();
        if (lines.isNotEmpty) {
          try {
            return motion.LocalVisionTrackJsonParser.parseString(lines.last);
          } catch (_) {}
        }
        return motion.VisionTrackResult.unavailable(
          reasonCode: motion.VisionUnavailableReasons.runnerUnavailable,
          runnerId: runnerId,
          request: request,
          honesty:
              'vision runner produced no output file; exit=${result.exitCode} '
              'stderr=${stderr.trim()}',
        );
      }
      final jsonText = await out.readAsString();
      return motion.LocalVisionTrackJsonParser.parseString(jsonText);
    } on TimeoutException {
      return motion.VisionTrackResult.unavailable(
        reasonCode: motion.VisionUnavailableReasons.runnerUnavailable,
        runnerId: runnerId,
        request: request,
        honesty: 'vision runner timed out after ${timeout.inSeconds}s',
      );
    } on ProcessException catch (e) {
      return motion.VisionTrackResult.unavailable(
        reasonCode: motion.VisionUnavailableReasons.runnerUnavailable,
        runnerId: runnerId,
        request: request,
        honesty: 'failed to spawn vision runner: $e',
      );
    } on FormatException catch (e) {
      return motion.VisionTrackResult.unavailable(
        reasonCode: motion.VisionUnavailableReasons.invalidRequest,
        runnerId: runnerId,
        request: request,
        honesty: 'invalid vision JSON: $e',
      );
    } finally {
      try {
        await tmp.delete(recursive: true);
      } catch (_) {}
    }
  }
}
