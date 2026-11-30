import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_model_install/studio_model_install.dart';

import 'voice_codes.dart';
import 'voice_consent.dart';

/// DEV s8s CosyVoice3 independent clone profile. Does not replace
/// CosyVoice2 CloneJob ABI and is not a real CosyVoice runtime.
final class CosyVoice3Receipt {
  CosyVoice3Receipt({
    required this.packId,
    required this.realInferenceClaimed,
    required this.replacesCosyVoice2,
  });

  final String packId;
  final bool realInferenceClaimed, replacesCosyVoice2;
}

final class CosyVoice3Job {
  CosyVoice3Job({
    required this.id,
    required this.voiceProfileId,
    required this.ledger,
    this.modelInstall,
    this.modelLifecycle,
  }) {
    requireId(id);
    requireId(voiceProfileId);
  }

  final String id, voiceProfileId;
  final VoiceConsentLedger ledger;
  final ModelPackInstaller? modelInstall;
  final ModelReadyGate? modelLifecycle;
  bool paidApiCalled = false;

  CosyVoice3Receipt execute({required List<int> referencePcm}) {
    ledger.require(voiceProfileId, 'voiceClone');
    requireInstalledPack(modelInstall, packCosyvoice30p5b2512);
    requireReadyPack(modelLifecycle, packCosyvoice30p5b2512);
    paidApiCalled = false;
    if (referencePcm.isEmpty) {
      throw const StudioException('INVALID_ID', 'referencePcm');
    }
    throw const StudioException(cloneInferenceUnavailable, 'cosyvoice3');
  }
}

/// DEV s8s OpenVoiceV2 tone-color conversion. Not integral TTS and not
/// a real OpenVoice runtime.
final class OpenVoiceReceipt {
  OpenVoiceReceipt({
    required this.packId,
    required this.realInferenceClaimed,
    required this.integralTts,
  });

  final String packId;
  final bool realInferenceClaimed, integralTts;
}

final class OpenVoiceConversionJob {
  OpenVoiceConversionJob({
    required this.id,
    required this.voiceProfileId,
    required this.ledger,
    this.modelInstall,
    this.modelLifecycle,
  }) {
    requireId(id);
    requireId(voiceProfileId);
  }

  final String id, voiceProfileId;
  final VoiceConsentLedger ledger;
  final ModelPackInstaller? modelInstall;
  final ModelReadyGate? modelLifecycle;
  bool paidApiCalled = false;

  OpenVoiceReceipt convert({required List<int> sourcePcm}) {
    ledger.require(voiceProfileId, 'voiceClone');
    requireInstalledPack(modelInstall, packOpenvoiceV2);
    requireReadyPack(modelLifecycle, packOpenvoiceV2);
    paidApiCalled = false;
    if (sourcePcm.isEmpty) {
      throw const StudioException('INVALID_ID', 'sourcePcm');
    }
    throw const StudioException(cloneInferenceUnavailable, 'openvoice');
  }
}
