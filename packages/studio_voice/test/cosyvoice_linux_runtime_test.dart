import 'dart:io';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_model_install/studio_model_install.dart';
import 'package:studio_voice/studio_voice.dart';
import 'package:test/test.dart';

ModelPackInstaller installerAt(Directory root) {
  return ModelPackInstaller(
    store: FilesystemModelPackStore(root),
    transport: MemoryModelPackTransport(const []),
    trustedSignatures: const {},
    officialPins: officialStudioPackPins,
  );
}

void main() {
  test('s8s official CosyVoice runtime constants stay official', () {
    expect(
      officialCosyvoiceSourceRevision,
      '074ca6dc9e80a2f424f1f74b48bdd7d3fea531cc',
    );
    expect(
      officialMatchaSourceRevision,
      'dd9105b34bf2be2230f4aa1e4769fb586a3c824e',
    );
    expect(
      officialWetextSourceRevision,
      '887eec2274a4502b9252185d0e6ee4614687c475',
    );
    expect(officialCosyvoiceSampleRate, speechTargetHz);
    expect(officialCosyvoicePromptSampleRate, 16000);
    expect(officialCosyvoiceWeightsOnly, isTrue);
    expect(officialCosyvoiceTextFrontend, 'wetext');
    expect(officialCosyvoiceReferenceMinSeconds, 3.0);
    expect(officialCosyvoiceReferenceMaxSeconds, 15.0);
    expect(officialCosyvoice20p5bPin.digestSha256,
        'd82d9ed7aa77ad8735da7c06b7a28a98d679078b415c43496cf8954fb69353b5');
    expect(officialCosyvoice20p5bPin.sizeBytes, 4856505002);
    expect(officialStudioPackPins.containsKey(packCosyvoice20p5b), isTrue);
  });

  test('missing official pack is MODEL_NOT_INSTALLED; manual edit stays allowed; cloud is not opened', () {
    final root = Directory.systemTemp.createTempSync('cv2-missing-');
    addTearDown(() => root.deleteSync(recursive: true));
    final runtime = CosyVoiceLinuxRuntime(
      modelInstall: installerAt(root),
      runnerPath: '/tmp/studio-cosyvoice-run-does-not-exist',
      allowRedownload: false,
    );
    expect(runtime.paidCloudAutoPromoted, isFalse);
    expect(runtime.ttsIsSinging, isFalse);
    expect(runtime.lipSyncClaimed, isFalse);
    expect(runtime.mobileZeroShotReady, isFalse);
    runtime.modelInstall.assertManualEditAllowed();
    expect(
      () => runtime.resolveOfficialModelPath(),
      throwsA(
        isA<StudioException>().having((e) => e.code, 'code', modelNotInstalled),
      ),
    );
  });

  test('missing official runner is MODEL_ABI_UNVERIFIED when the official pack is present', () async {
    final official = Directory(
      '/workspace/studio-model-packs/cosyvoice2-0.5b@1.0.0/versions/1.0.0',
    );
    if (!official.existsSync()) {
      return;
    }
    final runtime = CosyVoiceLinuxRuntime(
      runnerPath: '/tmp/studio-cosyvoice-run-does-not-exist',
      allowRedownload: false,
      packRoot: Directory('/workspace/studio-model-packs'),
    );
    expect(
      () => runtime.zeroShot(
        text: 'Hello.',
        promptText: 'Hello.',
        promptWav: '/tmp/missing-prompt.wav',
        loadOnly: true,
      ),
      throwsA(
        isA<StudioException>().having(
          (e) => e.code,
          'code',
          'MODEL_ABI_UNVERIFIED',
        ),
      ),
    );
  });

  test('consent is required before the Linux runtime runs; revoke blocks new generation', () async {
    final ledger = VoiceConsentLedger();
    final runtime = CosyVoiceLinuxRuntime(
      runnerPath: '/tmp/studio-cosyvoice-run-does-not-exist',
      allowRedownload: false,
    );
    expect(
      () => runtime.zeroShot(
        text: 'Hello.',
        promptText: 'Hello.',
        promptWav: '/tmp/missing-prompt.wav',
        ledger: ledger,
        voiceProfileId: 'voice-lan',
        loadOnly: true,
      ),
      throwsA(
        isA<StudioException>().having((e) => e.code, 'code', consentRequired),
      ),
    );
    ledger.grant(
      VoiceConsent(
        consentId: 'consent-1',
        subjectPersonId: 'lan',
        voiceProfileId: 'voice-lan',
        uses: {'voiceClone'},
        grantedAt: DateTime.utc(2026, 11, 30),
      ),
    );
    // After consent, a missing runner is still MODEL_ABI_UNVERIFIED,
    // not a fake engine success and not a cloud job.
    expect(
      () => runtime.zeroShot(
        text: 'Hello.',
        promptText: 'Hello.',
        promptWav: '/tmp/missing-prompt.wav',
        ledger: ledger,
        voiceProfileId: 'voice-lan',
        loadOnly: true,
      ),
      throwsA(
        isA<StudioException>().having(
          (e) => e.code,
          'code',
          'MODEL_ABI_UNVERIFIED',
        ),
      ),
    );
    ledger.revoke('voice-lan', at: DateTime.utc(2026, 11, 30, 1));
    expect(
      () => runtime.zeroShot(
        text: 'Hello.',
        promptText: 'Hello.',
        promptWav: '/tmp/missing-prompt.wav',
        ledger: ledger,
        voiceProfileId: 'voice-lan',
        loadOnly: true,
      ),
      throwsA(
        isA<StudioException>().having((e) => e.code, 'code', consentRevoked),
      ),
    );
    expect(ledger.executionCount('voice-lan'), 0);
  });

  test('V-015 auto-accept is refused unless remainingAcceptance is actually met', () {
    final runtime = CosyVoiceLinuxRuntime(
      runnerPath: '/tmp/studio-cosyvoice-run-does-not-exist',
    );
    expect(
      () => runtime.autoAccept(v015Met: false),
      throwsA(
        isA<StudioException>().having((e) => e.code, 'code', 'V015_GATE_UNMET'),
      ),
    );
  });

  test('empty prompt_text is refused; this is not treated as known-correct ASR', () {
    final official = Directory(
      '/workspace/studio-model-packs/cosyvoice2-0.5b@1.0.0/versions/1.0.0',
    );
    if (!official.existsSync()) {
      return;
    }
    final runtime = CosyVoiceLinuxRuntime(
      runnerPath: '/tmp/studio-cosyvoice-run-does-not-exist',
      packRoot: Directory('/workspace/studio-model-packs'),
    );
    expect(
      () => runtime.zeroShot(
        text: 'Hello.',
        promptText: '  ',
        promptWav: '/tmp/missing-prompt.wav',
      ),
      throwsA(
        isA<StudioException>().having(
          (e) => e.code,
          'code',
          'PROMPT_TEXT_REQUIRED',
        ),
      ),
    );
  });
}
