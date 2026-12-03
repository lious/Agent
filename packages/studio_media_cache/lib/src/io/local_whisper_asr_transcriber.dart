import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:studio_media_cache/local_asr.dart';

/// Desktop-only Whisper ASR delegate. Not exported from the Web-safe library.
final class LocalWhisperAsrTranscriber implements LocalAsrTranscriber {
  LocalWhisperAsrTranscriber({
    this.python = '/workspace/venv-asr/bin/python',
    this.scriptPath,
    this.ffmpeg = 'ffmpeg',
    this.defaultModelDir = '/workspace/models/whisper',
    this.timeout = const Duration(minutes: 3),
  });

  final String python;
  final String? scriptPath;
  final String ffmpeg;
  final String defaultModelDir;
  final Duration timeout;

  @override
  bool get supportsLocalInference => true;

  @override
  String get capabilityNote =>
      '桌面端本地 faster-whisper（tiny.en）词级识别；权重在仓库外 /workspace/models/whisper';

  String get _resolvedScript {
    if (scriptPath != null) return scriptPath!;
    final candidates = <String>[
      // Typical workspace layouts when tests run from package or repo root.
      '${Directory.current.path}/tools/local_asr/transcribe_words.py',
      '${Directory.current.path}/../../tools/local_asr/transcribe_words.py',
      '/workspace/agent-foundation-20261125/tools/local_asr/transcribe_words.py',
    ];
    for (final c in candidates) {
      if (File(c).existsSync()) return c;
    }
    return candidates.first;
  }

  @override
  Future<AsrTranscriptionResult> transcribe(
    AsrTranscriptionRequest request,
  ) async {
    final media = File(request.mediaPath);
    if (!await media.exists()) {
      return AsrTranscriptionResult.failed(
        code: LocalAsrCodes.audioMissing,
        message: 'audio not found: ${request.mediaPath}',
      );
    }
    final modelDir = Directory(
      request.modelDir.isEmpty ? defaultModelDir : request.modelDir,
    );
    if (!await modelDir.exists()) {
      return AsrTranscriptionResult.failed(
        code: LocalAsrCodes.modelMissing,
        message: 'model directory missing: ${modelDir.path}',
      );
    }
    final script = File(_resolvedScript);
    if (!await script.exists()) {
      return AsrTranscriptionResult.failed(
        code: LocalAsrCodes.runtimeUnavailable,
        message: 'ASR script missing: ${script.path}',
      );
    }
    final py = File(python);
    if (!await py.exists()) {
      return AsrTranscriptionResult.failed(
        code: LocalAsrCodes.runtimeUnavailable,
        message: 'ASR python missing: $python',
      );
    }

    final args = <String>[
      script.path,
      '--audio',
      request.mediaPath,
      '--model-dir',
      modelDir.path,
      '--model',
      request.modelName,
      '--ffmpeg',
      ffmpeg,
    ];
    if (request.language != null && request.language!.isNotEmpty) {
      args.addAll(['--language', request.language!]);
    }

    late ProcessResult result;
    try {
      result = await Process.run(python, args).timeout(timeout);
    } on ProcessException catch (e) {
      return AsrTranscriptionResult.failed(
        code: LocalAsrCodes.runtimeUnavailable,
        message: 'failed to spawn ASR process: $e',
      );
    } on TimeoutException {
      return AsrTranscriptionResult.failed(
        code: LocalAsrCodes.transcribeFailed,
        message: 'ASR process timed out after ${timeout.inSeconds}s',
      );
    }

    final stdout = (result.stdout is String)
        ? result.stdout as String
        : utf8.decode(result.stdout as List<int>, allowMalformed: true);
    final stderr = (result.stderr is String)
        ? result.stderr as String
        : utf8.decode(result.stderr as List<int>, allowMalformed: true);
    final line = stdout
        .trim()
        .split('\n')
        .where((l) => l.trim().isNotEmpty)
        .map((l) => l.trim())
        .lastOrNull;
    if (line == null) {
      return AsrTranscriptionResult.failed(
        code: LocalAsrCodes.transcribeFailed,
        message: 'empty ASR stdout; stderr=${stderr.trim().right(500)}',
      );
    }

    late final Map<String, Object?> json;
    try {
      final decoded = jsonDecode(line);
      if (decoded is! Map) {
        throw const FormatException('ASR payload is not an object');
      }
      json = Map<String, Object?>.from(decoded);
    } catch (e) {
      return AsrTranscriptionResult.failed(
        code: LocalAsrCodes.transcribeFailed,
        message: 'invalid ASR JSON: $e',
      );
    }

    if (json['ok'] != true) {
      final err = json['error'];
      final map = err is Map ? Map<String, Object?>.from(err) : const {};
      final code = (map['code'] as String?) ?? LocalAsrCodes.transcribeFailed;
      final message =
          (map['message'] as String?) ?? 'ASR failed without message';
      return AsrTranscriptionResult.failed(code: code, message: message);
    }

    final rawWords = json['words'];
    if (rawWords is! List || rawWords.isEmpty) {
      return AsrTranscriptionResult.failed(
        code: LocalAsrCodes.emptyTranscript,
        message: 'Whisper returned no word tokens',
      );
    }

    final words = <AsrWordToken>[];
    try {
      for (final item in rawWords) {
        if (item is! Map) {
          throw const LocalAsrException(LocalAsrCodes.invalidTimestamps);
        }
        words.add(AsrWordToken.fromJson(Map<String, Object?>.from(item)));
      }
    } on LocalAsrException catch (e) {
      return AsrTranscriptionResult.failed(code: e.code, message: '$e');
    }

    // Validate monotonic non-decreasing start times (soft: already clamped in CLI).
    for (var i = 1; i < words.length; i++) {
      if (words[i].startMs < words[i - 1].startMs) {
        return AsrTranscriptionResult.failed(
          code: LocalAsrCodes.invalidTimestamps,
          message: 'non-monotonic word starts at index $i',
        );
      }
    }

    return AsrTranscriptionResult(
      status: LocalAsrStatus.ok,
      model: json['model'] as String? ?? request.modelName,
      language: json['language'] as String? ?? request.language,
      durationMs: (json['durationMs'] as num?)?.round() ?? 0,
      elapsedMs: (json['elapsedMs'] as num?)?.round() ?? 0,
      backend: json['backend'] as String? ?? 'faster-whisper',
      words: words,
      capabilityNote: capabilityNote,
    );
  }
}

extension on String {
  String right(int max) => length <= max ? this : substring(length - max);
}
