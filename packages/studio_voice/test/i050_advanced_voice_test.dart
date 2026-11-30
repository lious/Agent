import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_model_install/studio_model_install.dart';
import 'package:studio_voice/studio_voice.dart';
import 'package:test/test.dart';

/// Increment 3.80 official DEV CosyVoice3 and OpenVoiceV2 entrypoints.
/// They do not replace CosyVoice2 CloneJob and are not a real
/// CosyVoice / OpenVoice runtime or V-014 / V-015 qualification.
/// Consent is checked before install. Inference stays unavailable.

Matcher code(String value) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', value));

VoiceConsentLedger granted() {
  final ledger = VoiceConsentLedger();
  ledger.grant(
    VoiceConsent(
      consentId: 'consent-adv',
      subjectPersonId: 'ada',
      voiceProfileId: 'voice-ada',
      uses: {'voiceClone'},
      grantedAt: DateTime.utc(2026, 11, 27),
    ),
  );
  return ledger;
}

void main() {
  test(
    'CosyVoice3 without consent reports CONSENT_REQUIRED before install',
    () {
      final job = CosyVoice3Job(
        id: 'cv3-1',
        voiceProfileId: 'voice-ada',
        ledger: VoiceConsentLedger(),
      );
      expect(
        () => job.execute(referencePcm: const [1, 2, 3]),
        code(consentRequired),
      );
      expect(job.paidApiCalled, isFalse);
    },
  );

  test(
    'CosyVoice3 after consent without install reports MODEL_NOT_INSTALLED',
    () {
      final job = CosyVoice3Job(
        id: 'cv3-2',
        voiceProfileId: 'voice-ada',
        ledger: granted(),
      );
      expect(
        () => job.execute(referencePcm: const [1, 2, 3]),
        code(modelNotInstalled),
      );
    },
  );

  test(
    'CosyVoice3 installed but not ready reports MODEL_PACK_NOT_READY',
    () async {
      final installer = await SyntheticModelPacks.install([
        packCosyvoice30p5b2512,
      ]);
      final job = CosyVoice3Job(
        id: 'cv3-3',
        voiceProfileId: 'voice-ada',
        ledger: granted(),
        modelInstall: installer,
      );
      expect(
        () => job.execute(referencePcm: const [1, 2, 3]),
        code(modelPackNotReady),
      );
    },
  );

  test('CosyVoice3 after ready stays CLONE_INFERENCE_UNAVAILABLE and does not replace CosyVoice2', () async {
    final packs = await SyntheticModelPacks.installAndReady([
      packCosyvoice30p5b2512,
    ]);
    final job = CosyVoice3Job(
      id: 'cv3-4',
      voiceProfileId: 'voice-ada',
      ledger: granted(),
      modelInstall: packs.installer,
      modelLifecycle: packs.lifecycle,
    );
    expect(
      () => job.execute(referencePcm: const [1, 2, 3]),
      throwsA(
        isA<StudioException>()
            .having((e) => e.code, 'code', cloneInferenceUnavailable)
            .having((e) => e.path, 'path', 'cosyvoice3'),
      ),
    );
    expect(job.paidApiCalled, isFalse);
  });

  test('OpenVoice without consent reports CONSENT_REQUIRED before install', () {
    final job = OpenVoiceConversionJob(
      id: 'ov-1',
      voiceProfileId: 'voice-ada',
      ledger: VoiceConsentLedger(),
    );
    expect(
      () => job.convert(sourcePcm: const [1, 2, 3]),
      code(consentRequired),
    );
  });

  test(
    'OpenVoice after consent without install reports MODEL_NOT_INSTALLED',
    () {
      final job = OpenVoiceConversionJob(
        id: 'ov-2',
        voiceProfileId: 'voice-ada',
        ledger: granted(),
      );
      expect(
        () => job.convert(sourcePcm: const [1, 2, 3]),
        code(modelNotInstalled),
      );
    },
  );

  test('OpenVoice after ready stays CLONE_INFERENCE_UNAVAILABLE and is not integral TTS', () async {
    final packs = await SyntheticModelPacks.installAndReady([packOpenvoiceV2]);
    final job = OpenVoiceConversionJob(
      id: 'ov-3',
      voiceProfileId: 'voice-ada',
      ledger: granted(),
      modelInstall: packs.installer,
      modelLifecycle: packs.lifecycle,
    );
    expect(
      () => job.convert(sourcePcm: const [1, 2, 3]),
      throwsA(
        isA<StudioException>()
            .having((e) => e.code, 'code', cloneInferenceUnavailable)
            .having((e) => e.path, 'path', 'openvoice'),
      ),
    );
    expect(job.paidApiCalled, isFalse);
  });
}
