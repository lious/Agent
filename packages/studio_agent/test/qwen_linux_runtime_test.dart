import 'dart:io';

import 'package:studio_agent/studio_agent.dart';
import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_model_install/studio_model_install.dart';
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
  test('s12a official Qwen Linux runtime constants stay official', () {
    expect(officialLlamaCppRepo, 'https://github.com/ggml-org/llama.cpp');
    expect(officialLlamaCppTag, 'b12886');
    expect(
      officialLlamaCppSourceRevision,
      '1f1e6cb26a478c772d8d1c1d456f62ecd1a3be6c',
    );
    expect(officialLlamaCppLicense, 'MIT');
    expect(officialQwenBackend, 'cpu');
    expect(officialQwenContextTokens, 4096);
    expect(officialQwenMaxOutputTokens, 1024);
    expect(officialQwenThinkingDefault, isFalse);
    expect(
      officialQwen317bPin.digestSha256,
      '061b54daade076b5d3362dac252678d17da8c68f07560be70818cace6590cb1a',
    );
    expect(officialQwen317bPin.sizeBytes, 1834426016);
    expect(officialQwen317bPin.payloadKind, 'gguf');
    expect(officialQwen317bPin.filename, 'Qwen3-1.7B-Q8_0.gguf');
    expect(officialStudioPackPins.containsKey(packQwen317b), isTrue);
  });

  test('missing official pack is MODEL_NOT_INSTALLED; manual edit stays allowed; cloud is not opened', () {
    final root = Directory.systemTemp.createTempSync('qwen-missing-');
    addTearDown(() => root.deleteSync(recursive: true));
    final runtime = QwenLinuxRuntime(
      modelInstall: installerAt(root),
      runnerPath: '/tmp/studio-qwen-run-does-not-exist',
      allowRedownload: false,
    );
    expect(runtime.paidCloudAutoPromoted, isFalse);
    expect(runtime.videoGenerationClaimed, isFalse);
    expect(runtime.q4KmClaimedMetByQ8, isFalse);
    expect(runtime.secondHeterogeneousTextModelQualified, isFalse);
    expect(runtime.mobileP0FirstTokenP95Claimed, isFalse);
    expect(runtime.heldOut100PassRateInvented, isFalse);
    expect(runtime.llamaCppXcframeworkOpened, isFalse);
    runtime.modelInstall.assertManualEditAllowed();
    expect(
      () => runtime.resolveOfficialModelPath(),
      throwsA(
        isA<StudioException>().having((e) => e.code, 'code', modelNotInstalled),
      ),
    );
  });

  test('missing official runner is MODEL_ABI_UNVERIFIED when the official pack is present', () async {
    final official = File(
      '/workspace/studio-model-packs/qwen3-1.7b@1.0.0/versions/1.0.0/Qwen3-1.7B-Q8_0.gguf',
    );
    if (!official.existsSync()) {
      return;
    }
    final runtime = QwenLinuxRuntime(
      runnerPath: '/tmp/studio-qwen-run-does-not-exist',
      allowRedownload: false,
      packRoot: Directory('/workspace/studio-model-packs'),
    );
    expect(
      () => runtime.complete(loadOnly: true),
      throwsA(
        isA<StudioException>().having(
          (e) => e.code,
          'code',
          'MODEL_ABI_UNVERIFIED',
        ),
      ),
    );
  });

  test(
    'V-008 auto-accept is refused unless remainingAcceptance is actually met',
    () {
      final runtime = QwenLinuxRuntime(
        runnerPath: '/tmp/studio-qwen-run-does-not-exist',
      );
      expect(
        () => runtime.autoAccept(v008Met: false),
        throwsA(
          isA<StudioException>().having(
            (e) => e.code,
            'code',
            'V008_GATE_UNMET',
          ),
        ),
      );
    },
  );

  test('output budget above 1024 is refused', () async {
    final official = File(
      '/workspace/studio-model-packs/qwen3-1.7b@1.0.0/versions/1.0.0/Qwen3-1.7B-Q8_0.gguf',
    );
    if (!official.existsSync()) {
      return;
    }
    final runtime = QwenLinuxRuntime(
      packRoot: Directory('/workspace/studio-model-packs'),
    );
    expect(
      () => runtime.complete(prompt: 'hello', maxOutputTokens: 2048),
      throwsA(
        isA<StudioException>().having((e) => e.code, 'code', budgetExceeded),
      ),
    );
  });
}
