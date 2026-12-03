/// Web-safe local ASR contracts. Zero dart:io.
library;

import 'package:studio_document/studio_document.dart' as doc;

/// Stable ASR status / error codes (never invent transcripts).
abstract final class LocalAsrCodes {
  static const audioMissing = 'ASR_AUDIO_MISSING';
  static const modelMissing = 'ASR_MODEL_MISSING';
  static const runtimeUnavailable = 'ASR_RUNTIME_UNAVAILABLE';
  static const ffmpegUnavailable = 'ASR_FFMPEG_UNAVAILABLE';
  static const audioDecodeFailed = 'ASR_AUDIO_DECODE_FAILED';
  static const transcribeFailed = 'ASR_TRANSCRIBE_FAILED';
  static const invalidTimestamps = 'ASR_INVALID_TIMESTAMPS';
  static const unavailableOnWeb = 'ASR_UNAVAILABLE_ON_WEB';
  static const emptyTranscript = 'ASR_EMPTY_TRANSCRIPT';
}

enum LocalAsrStatus { ok, unavailable, failed }

final class AsrWordToken {
  const AsrWordToken({
    required this.text,
    required this.startMs,
    required this.endMs,
    this.confidence = 0,
  });

  final String text;
  final int startMs, endMs;
  final double confidence;

  Map<String, Object?> toJson() => {
        'text': text,
        'startMs': startMs,
        'endMs': endMs,
        'confidence': confidence,
      };

  factory AsrWordToken.fromJson(Map<String, Object?> json) {
    final text = (json['text'] as String? ?? '').trim();
    final start = (json['startMs'] as num?)?.round() ?? 0;
    var end = (json['endMs'] as num?)?.round() ?? start;
    if (end < start) end = start;
    final conf = (json['confidence'] as num?)?.toDouble() ?? 0;
    if (text.isEmpty || text.contains('\u0000') || text.length > 4096) {
      throw const LocalAsrException(LocalAsrCodes.invalidTimestamps);
    }
    return AsrWordToken(
      text: text,
      startMs: start,
      endMs: end,
      confidence: conf.isFinite ? conf : 0,
    );
  }
}

final class AsrTranscriptionRequest {
  const AsrTranscriptionRequest({
    required this.mediaPath,
    this.modelDir = '/workspace/models/whisper',
    this.modelName = 'tiny.en',
    this.language,
    this.captionId = 'asr-primary',
  });

  final String mediaPath;
  final String modelDir;
  final String modelName;
  final String? language;
  final String captionId;
}

final class AsrTranscriptionResult {
  const AsrTranscriptionResult({
    required this.status,
    this.model,
    this.language,
    this.durationMs = 0,
    this.elapsedMs = 0,
    this.backend,
    this.words = const [],
    this.errorCode,
    this.errorMessage,
    this.capabilityNote,
  });

  final LocalAsrStatus status;
  final String? model, language, backend, errorCode, errorMessage, capabilityNote;
  final int durationMs, elapsedMs;
  final List<AsrWordToken> words;

  bool get isOk => status == LocalAsrStatus.ok && words.isNotEmpty;

  factory AsrTranscriptionResult.unavailable({
    required String code,
    required String message,
  }) =>
      AsrTranscriptionResult(
        status: LocalAsrStatus.unavailable,
        errorCode: code,
        errorMessage: message,
        capabilityNote: message,
      );

  factory AsrTranscriptionResult.failed({
    required String code,
    required String message,
  }) =>
      AsrTranscriptionResult(
        status: LocalAsrStatus.failed,
        errorCode: code,
        errorMessage: message,
        capabilityNote: message,
      );

  Map<String, Object?> toJson() => {
        'status': status.name,
        'model': model,
        'language': language,
        'durationMs': durationMs,
        'elapsedMs': elapsedMs,
        'backend': backend,
        'words': [for (final w in words) w.toJson()],
        'errorCode': errorCode,
        'errorMessage': errorMessage,
        'capabilityNote': capabilityNote,
      };
}

/// Platform ASR port. Web stays on [UnavailableLocalAsrTranscriber].
abstract interface class LocalAsrTranscriber {
  bool get supportsLocalInference;
  String get capabilityNote;
  Future<AsrTranscriptionResult> transcribe(AsrTranscriptionRequest request);
}

final class UnavailableLocalAsrTranscriber implements LocalAsrTranscriber {
  const UnavailableLocalAsrTranscriber({
    this.reason =
        'Web 端暂不支持本地 Whisper 推理，请在桌面端运行',
  });

  final String reason;

  @override
  bool get supportsLocalInference => false;

  @override
  String get capabilityNote => reason;

  @override
  Future<AsrTranscriptionResult> transcribe(
    AsrTranscriptionRequest request,
  ) async =>
      AsrTranscriptionResult.unavailable(
        code: LocalAsrCodes.unavailableOnWeb,
        message: reason,
      );
}

/// Deterministic converter into 6.02 [doc.WordLevelCaptionBinding].
doc.WordLevelCaptionBinding toWordLevelCaptionBinding(
  AsrTranscriptionResult result, {
  String captionId = 'asr-primary',
  String? clipId,
  String? trackId,
  String languageFallback = 'en',
}) {
  if (!result.isOk) {
    throw LocalAsrException(
      result.errorCode ?? LocalAsrCodes.emptyTranscript,
    );
  }
  final words = <doc.TimedWord>[
    for (var i = 0; i < result.words.length; i++)
      doc.TimedWord(
        text: result.words[i].text,
        startMs: result.words[i].startMs,
        endMs: result.words[i].endMs < result.words[i].startMs
            ? result.words[i].startMs
            : result.words[i].endMs,
        index: i,
      ),
  ];
  final startMs = words.first.startMs;
  var endMs = words.last.endMs;
  if (endMs <= startMs) endMs = startMs + 1;
  final caption = doc.WordTimedCaption(
    id: captionId,
    startMs: startMs,
    endMs: endMs,
    language: (result.language == null || result.language!.isEmpty)
        ? languageFallback
        : result.language!,
    words: words,
  );
  return doc.WordLevelCaptionBinding(
    clipId: clipId,
    trackId: trackId,
    captions: [caption],
  );
}

final class LocalAsrException implements Exception {
  const LocalAsrException(this.code, [this.detail]);
  final String code;
  final String? detail;
  @override
  String toString() => detail == null || detail!.isEmpty ? code : '$code: $detail';
}
