import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:studio_audio_dsp/studio_audio_dsp.dart' as audio;

/// Desktop-only local RNNoise voice enhancer. Not exported from the Web-safe library.
final class LocalProcessVoiceEnhancer implements audio.LocalVoiceEnhancer {
  LocalProcessVoiceEnhancer({
    this.python = '/workspace/venv-audio/bin/python',
    this.scriptPath,
    this.defaultModelDir = '/workspace/models/audio',
    this.timeout = const Duration(minutes: 3),
  });

  final String python;
  final String? scriptPath;
  final String defaultModelDir;
  final Duration timeout;

  @override
  bool get isAvailable => true;

  @override
  bool get performsModelInference => true;

  @override
  String get engineId => 'ffmpeg-arnndn-xiph-rnnoise-std';

  @override
  String get capabilityNote =>
      '桌面端本地 FFmpeg arnndn + Xiph RNNoise；权重在仓库外 /workspace/models/audio';

  String get _resolvedScript {
    if (scriptPath != null) return scriptPath!;
    final candidates = <String>[
      '${Directory.current.path}/tools/local_audio_ai/enhance_voice.py',
      '${Directory.current.path}/../../tools/local_audio_ai/enhance_voice.py',
      '/workspace/agent-foundation-20261125/tools/local_audio_ai/enhance_voice.py',
    ];
    for (final c in candidates) {
      if (File(c).existsSync()) return c;
    }
    return candidates.first;
  }

  @override
  Future<audio.VoiceEnhanceResult> enhance(
    audio.VoiceEnhanceRequest request,
  ) async {
    final media = File(request.inputPath);
    if (!await media.exists()) {
      return audio.VoiceEnhanceResult.unavailable(
        code: audio.VoiceEnhanceCodes.inputMissing,
        message: 'audio not found: ${request.inputPath}',
        preset: request.preset,
        engineId: engineId,
        outputPath: request.outputPath,
      );
    }
    final script = File(_resolvedScript);
    final py = File(python);
    if (!await script.exists() || !await py.exists()) {
      return audio.VoiceEnhanceResult.unavailable(
        code: audio.VoiceEnhanceCodes.runtimeUnavailable,
        message: 'voice enhance runner missing (python=$python script=${script.path})',
        preset: request.preset,
        engineId: engineId,
        outputPath: request.outputPath,
      );
    }

    final tmp = await Directory.systemTemp.createTemp('studio-voice-');
    final out = File(
      request.outputPath.isNotEmpty
          ? request.outputPath
          : '${tmp.path}/enhanced.wav',
    );
    if (request.outputPath.isEmpty) {
      await out.parent.create(recursive: true);
    }
    final report = File(
      request.reportPath.isNotEmpty
          ? request.reportPath
          : '${tmp.path}/report.json',
    );
    final args = <String>[
      script.path,
      '--input',
      request.inputPath,
      '--output',
      out.path,
      '--report',
      report.path,
      '--preset',
      request.preset.id,
      '--strength',
      '${request.strength}',
      '--model-dir',
      request.modelDir.isEmpty ? defaultModelDir : request.modelDir,
      '--model',
      request.modelId,
    ];

    try {
      final result = await Process.run(python, args).timeout(timeout);
      if (!await report.exists()) {
        final stderr = (result.stderr is String)
            ? result.stderr as String
            : utf8.decode(result.stderr as List<int>, allowMalformed: true);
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
            return audio.VoiceEnhanceResult.parseString(lines.last);
          } catch (_) {}
        }
        return audio.VoiceEnhanceResult.unavailable(
          code: audio.VoiceEnhanceCodes.runtimeUnavailable,
          message:
              'voice enhance produced no report; exit=${result.exitCode} '
              'stderr=${stderr.trim()}',
          preset: request.preset,
          engineId: engineId,
          outputPath: out.path,
        );
      }
      return audio.VoiceEnhanceResult.parseString(await report.readAsString());
    } on TimeoutException {
      return audio.VoiceEnhanceResult.unavailable(
        code: audio.VoiceEnhanceCodes.runtimeUnavailable,
        message: 'voice enhance timed out after ${timeout.inSeconds}s',
        preset: request.preset,
        engineId: engineId,
        outputPath: request.outputPath,
      );
    } on ProcessException catch (e) {
      return audio.VoiceEnhanceResult.unavailable(
        code: audio.VoiceEnhanceCodes.runtimeUnavailable,
        message: 'failed to spawn voice enhance runner: $e',
        preset: request.preset,
        engineId: engineId,
        outputPath: request.outputPath,
      );
    } on FormatException catch (e) {
      return audio.VoiceEnhanceResult.unavailable(
        code: audio.VoiceEnhanceCodes.invalidRequest,
        message: 'invalid voice enhance JSON: $e',
        preset: request.preset,
        engineId: engineId,
        outputPath: request.outputPath,
      );
    } finally {
      try {
        if (request.reportPath.isEmpty || request.outputPath.isEmpty) {
          await tmp.delete(recursive: true);
        }
      } catch (_) {}
    }
  }
}
