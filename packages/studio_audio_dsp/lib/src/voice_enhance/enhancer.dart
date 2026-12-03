/// Web-safe local voice-enhance port. Implementations must not import
/// `dart:io` or claim inference they did not run.
library;

import 'contract.dart';

/// Platform voice-enhance port. Web stays on [UnavailableLocalVoiceEnhancer].
abstract interface class LocalVoiceEnhancer {
  bool get isAvailable;
  bool get performsModelInference;
  String get engineId;
  String get capabilityNote;

  Future<VoiceEnhanceResult> enhance(VoiceEnhanceRequest request);
}

/// Honest degradation when running on Web or when no local runner is bound.
final class UnavailableLocalVoiceEnhancer implements LocalVoiceEnhancer {
  const UnavailableLocalVoiceEnhancer({
    this.reasonCode = VoiceEnhanceCodes.unavailable,
    this.capabilityNote = voiceEnhanceUnavailableMessage,
    this.engineId = 'studio.local_voice_enhance.unavailable',
  });

  static const defaultMessage = voiceEnhanceUnavailableMessage;

  final String reasonCode;

  @override
  final String capabilityNote;

  @override
  final String engineId;

  @override
  bool get isAvailable => false;

  @override
  bool get performsModelInference => false;

  @override
  Future<VoiceEnhanceResult> enhance(VoiceEnhanceRequest request) async =>
      VoiceEnhanceResult.unavailable(
        code: reasonCode,
        message: capabilityNote,
        preset: request.preset,
        engineId: engineId,
        outputPath: request.outputPath,
      );
}

