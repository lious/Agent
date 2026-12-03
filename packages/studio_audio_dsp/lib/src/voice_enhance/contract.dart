/// Web-safe request / result contracts for the Increment 8.02 local
/// voice-enhance runner. Zero dart:io.
library;

import 'dart:convert';

import 'preset.dart';

/// Stable status / error codes. Callers must not invent a successful
/// inference report when the local runner is unbound.
abstract final class VoiceEnhanceCodes {
  static const unavailable = 'VOICE_ENHANCE_UNAVAILABLE';
  static const inputMissing = 'VOICE_ENHANCE_INPUT_MISSING';
  static const invalidRequest = 'VOICE_ENHANCE_INVALID_REQUEST';
  static const invalidPreset = 'VOICE_ENHANCE_INVALID_PRESET';
  static const invalidStrength = 'VOICE_ENHANCE_INVALID_STRENGTH';
  static const modelMissing = 'VOICE_ENHANCE_MODEL_MISSING';
  static const runtimeUnavailable = 'VOICE_ENHANCE_RUNTIME_UNAVAILABLE';
  static const processFailed = 'VOICE_ENHANCE_PROCESS_FAILED';
  static const invalidReport = 'VOICE_ENHANCE_INVALID_REPORT';
}

const String localVoiceEnhanceSchemaVersion = 'studio.localVoiceEnhance.v1';

const String voiceEnhanceUnavailableMessage =
    '当前运行环境未绑定本地语音降噪引擎，不会伪造推理成功。'
    '请在桌面端通过 tools/local_audio_ai/enhance_voice.py 运行。';

final class VoiceEnhanceException implements Exception {
  const VoiceEnhanceException(this.code, [this.detail]);

  final String code;
  final String? detail;

  @override
  String toString() =>
      detail == null || detail!.isEmpty ? code : '$code: $detail';
}

/// Opaque request handed to a [LocalVoiceEnhancer] or to the Linux runner.
final class VoiceEnhanceRequest {
  VoiceEnhanceRequest({
    required this.inputPath,
    required this.outputPath,
    this.reportPath = '',
    this.preset = VoiceEnhancePreset.podcast,
    this.strength = 1.0,
    this.modelDir = '/workspace/models/audio',
    this.modelId = 'std',
  }) {
    _validate();
  }

  final String inputPath;
  final String outputPath;
  final String reportPath;
  final VoiceEnhancePreset preset;
  final double strength;
  final String modelDir;
  final String modelId;

  void _validate() {
    if (inputPath.trim().isEmpty || inputPath.contains('\u0000')) {
      throw const VoiceEnhanceException(
        VoiceEnhanceCodes.invalidRequest,
        'inputPath must be a non-empty path',
      );
    }
    if (outputPath.trim().isEmpty || outputPath.contains('\u0000')) {
      throw const VoiceEnhanceException(
        VoiceEnhanceCodes.invalidRequest,
        'outputPath must be a non-empty path',
      );
    }
    if (!strength.isFinite || strength < 0 || strength > 1) {
      throw VoiceEnhanceException(
        VoiceEnhanceCodes.invalidStrength,
        'strength must be a finite value in [0, 1], got $strength',
      );
    }
  }

  Map<String, Object?> toJson() => {
        'inputPath': inputPath,
        'outputPath': outputPath,
        'reportPath': reportPath,
        'preset': preset.id,
        'strength': strength,
        'modelDir': modelDir,
        'modelId': modelId,
      };

  factory VoiceEnhanceRequest.fromJson(Map<String, Object?> json) {
    final presetRaw = json['preset'];
    final VoiceEnhancePreset preset;
    try {
      preset = presetRaw == null
          ? VoiceEnhancePreset.podcast
          : VoiceEnhancePreset.fromJson(presetRaw);
    } on FormatException catch (error) {
      throw VoiceEnhanceException(
        VoiceEnhanceCodes.invalidPreset,
        error.message,
      );
    }
    return VoiceEnhanceRequest(
      inputPath: (json['inputPath'] as String?) ?? '',
      outputPath: (json['outputPath'] as String?) ?? '',
      reportPath: (json['reportPath'] as String?) ?? '',
      preset: preset,
      strength: (json['strength'] as num?)?.toDouble() ?? 1.0,
      modelDir: (json['modelDir'] as String?) ?? '/workspace/models/audio',
      modelId: (json['modelId'] as String?) ?? 'std',
    );
  }
}

/// Runner JSON aligned with `tools/local_audio_ai/enhance_voice.py`.
final class VoiceEnhanceResult {
  VoiceEnhanceResult({
    required this.ok,
    required this.engineId,
    required this.performsModelInference,
    required this.noiseFloorReductionDb,
    required this.sampleRate,
    required this.durationSec,
    required this.channels,
    required this.preset,
    this.outputPath = '',
    this.errorCode = '',
    this.message = '',
    this.strength = 1.0,
    this.inputNoiseFloorDbFs,
    this.outputNoiseFloorDbFs,
    this.modelId = '',
    this.schemaVersion = localVoiceEnhanceSchemaVersion,
  }) {
    _validate();
  }

  factory VoiceEnhanceResult.unavailable({
    String code = VoiceEnhanceCodes.unavailable,
    String message = voiceEnhanceUnavailableMessage,
    VoiceEnhancePreset preset = VoiceEnhancePreset.podcast,
    String engineId = 'studio.local_voice_enhance.unavailable',
    String outputPath = '',
  }) =>
      VoiceEnhanceResult(
        ok: false,
        engineId: engineId,
        performsModelInference: false,
        noiseFloorReductionDb: 0,
        sampleRate: 0,
        durationSec: 0,
        channels: 0,
        preset: preset,
        outputPath: outputPath,
        errorCode: code,
        message: message,
      );

  final bool ok;
  final String engineId;
  final bool performsModelInference;
  final double noiseFloorReductionDb;
  final int sampleRate;
  final double durationSec;
  final int channels;
  final VoiceEnhancePreset preset;
  final String outputPath;
  final String errorCode;
  final String message;
  final double strength;
  final double? inputNoiseFloorDbFs;
  final double? outputNoiseFloorDbFs;
  final String modelId;
  final String schemaVersion;

  void _validate() {
    if (schemaVersion != localVoiceEnhanceSchemaVersion) {
      throw FormatException('Unsupported schemaVersion: $schemaVersion');
    }
    if (!noiseFloorReductionDb.isFinite) {
      throw const FormatException('noiseFloorReductionDb must be finite');
    }
    if (!durationSec.isFinite || durationSec < 0) {
      throw const FormatException('durationSec must be a finite value >= 0');
    }
    if (!strength.isFinite || strength < 0 || strength > 1) {
      throw const FormatException('strength must be a finite value in [0, 1]');
    }
    if (inputNoiseFloorDbFs != null && !inputNoiseFloorDbFs!.isFinite) {
      throw const FormatException('inputNoiseFloorDbFs must be finite');
    }
    if (outputNoiseFloorDbFs != null && !outputNoiseFloorDbFs!.isFinite) {
      throw const FormatException('outputNoiseFloorDbFs must be finite');
    }
    if (ok) {
      if (sampleRate < 8000 || sampleRate > 192000) {
        throw FormatException('illegal sampleRate: $sampleRate');
      }
      if (durationSec <= 0) {
        throw const FormatException(
          'successful results require durationSec > 0',
        );
      }
      if (channels < 1 || channels > 32) {
        throw FormatException('illegal channels: $channels');
      }
      if (outputPath.trim().isEmpty) {
        throw const FormatException(
          'successful results require a non-empty outputPath',
        );
      }
      if (performsModelInference && engineId.trim().isEmpty) {
        throw const FormatException(
          'A result must not claim model inference without engineId',
        );
      }
      if (errorCode.isNotEmpty) {
        throw FormatException(
          'successful results must not carry errorCode=$errorCode',
        );
      }
    } else {
      if (performsModelInference) {
        throw const FormatException(
          'Failed results must not claim model inference',
        );
      }
      if (errorCode.trim().isEmpty) {
        throw const FormatException('failed results require errorCode');
      }
      if (sampleRate != 0 && (sampleRate < 8000 || sampleRate > 192000)) {
        throw FormatException('illegal sampleRate: $sampleRate');
      }
      if (channels < 0 || channels > 32) {
        throw FormatException('illegal channels: $channels');
      }
    }
  }

  Map<String, Object?> toJson() => {
        'ok': ok,
        'engineId': engineId,
        'performsModelInference': performsModelInference,
        'noiseFloorReductionDb': noiseFloorReductionDb,
        'sampleRate': sampleRate,
        'durationSec': durationSec,
        'channels': channels,
        'preset': preset.id,
        'outputPath': outputPath,
        'errorCode': errorCode,
        'message': message,
        'strength': strength,
        if (inputNoiseFloorDbFs != null)
          'inputNoiseFloorDbFs': inputNoiseFloorDbFs,
        if (outputNoiseFloorDbFs != null)
          'outputNoiseFloorDbFs': outputNoiseFloorDbFs,
        if (modelId.isNotEmpty) 'modelId': modelId,
        'schemaVersion': schemaVersion,
      };

  factory VoiceEnhanceResult.fromJson(Map<String, Object?> json) {
    final schema =
        json['schemaVersion'] as String? ?? localVoiceEnhanceSchemaVersion;
    final VoiceEnhancePreset preset;
    try {
      preset = VoiceEnhancePreset.fromJson(
        json['preset'] ?? VoiceEnhancePreset.podcast.id,
      );
    } on FormatException catch (error) {
      throw VoiceEnhanceException(
        VoiceEnhanceCodes.invalidReport,
        error.message,
      );
    }
    try {
      return VoiceEnhanceResult(
        ok: json['ok'] as bool? ?? false,
        engineId: json['engineId'] as String? ?? '',
        performsModelInference:
            json['performsModelInference'] as bool? ?? false,
        noiseFloorReductionDb:
            (json['noiseFloorReductionDb'] as num?)?.toDouble() ?? 0,
        sampleRate: (json['sampleRate'] as num?)?.round() ?? 0,
        durationSec: (json['durationSec'] as num?)?.toDouble() ?? 0,
        channels: (json['channels'] as num?)?.round() ?? 0,
        preset: preset,
        outputPath: json['outputPath'] as String? ?? '',
        errorCode: json['errorCode'] as String? ?? '',
        message: json['message'] as String? ?? '',
        strength: (json['strength'] as num?)?.toDouble() ?? 1.0,
        inputNoiseFloorDbFs: (json['inputNoiseFloorDbFs'] as num?)?.toDouble(),
        outputNoiseFloorDbFs:
            (json['outputNoiseFloorDbFs'] as num?)?.toDouble(),
        modelId: json['modelId'] as String? ?? '',
        schemaVersion: schema,
      );
    } on FormatException catch (error) {
      throw VoiceEnhanceException(
        VoiceEnhanceCodes.invalidReport,
        error.message,
      );
    }
  }

  static VoiceEnhanceResult parseString(String jsonText) {
    final decoded = jsonDecode(jsonText);
    if (decoded is Map<String, Object?>) {
      return VoiceEnhanceResult.fromJson(decoded);
    }
    if (decoded is Map) {
      return VoiceEnhanceResult.fromJson(
        decoded.map((key, value) => MapEntry(key.toString(), value)),
      );
    }
    throw const VoiceEnhanceException(
      VoiceEnhanceCodes.invalidReport,
      'Voice enhance report JSON must be an object',
    );
  }
}
