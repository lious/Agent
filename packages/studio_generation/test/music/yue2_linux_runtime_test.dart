import 'dart:io';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_generation/studio_generation.dart';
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
  test('s10 official YuE2 runtime constants stay official', () {
    expect(
      officialYue2SourceRevision,
      '1116bea76032bee5668e5f097294d082fa0b84f0',
    );
    expect(officialYue2Repo, 'https://github.com/multimodal-art-projection/YuE');
    expect(officialYue2InferVersion, '0.1.6');
    expect(officialYue2Backend, 'cpu');
    expect(officialYue2SampleRate, 48000);
    expect(
      officialYue2CatalogDigest,
      '4c1cca66e69fdfc3869607fab55644ab38b642f91e7e273eac65b6e5361918c0',
    );
    expect(officialYue2ModelName, 'YuE2-3B');
    expect(officialYue2VaeName, 'YuE2-Vae');
    expect(officialYue2ModelDtype, 'bfloat16');
    expect(officialYue2VaeDtype, 'float32');
    expect(officialYue2DefaultOdeSteps, 32);
    expect(officialYue23bPin.digestSha256, officialYue2CatalogDigest);
    expect(officialYue23bPin.sizeBytes, 7827121998);
    expect(officialStudioPackPins.containsKey(packYue23b), isTrue);
    expect(officialStudioPackPins.containsKey('rnnoise@1.0.0'), isFalse);
  });

  test('missing official pack is MODEL_NOT_INSTALLED; manual edit stays allowed; cloud is not opened', () {
    final root = Directory.systemTemp.createTempSync('yue2-missing-');
    addTearDown(() => root.deleteSync(recursive: true));
    final runtime = Yue2LinuxRuntime(
      modelInstall: installerAt(root),
      runnerPath: '/tmp/studio-yue2-run-does-not-exist',
      allowRedownload: false,
    );
    expect(runtime.paidCloudAutoPromoted, isFalse);
    expect(runtime.listeningMedianInvented, isFalse);
    expect(runtime.coverGenericInterfaceInvented, isFalse);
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
      '/workspace/studio-model-packs/yue2-3b@1.0.0/versions/1.0.0',
    );
    if (!official.existsSync()) {
      return;
    }
    final runtime = Yue2LinuxRuntime(
      runnerPath: '/tmp/studio-yue2-run-does-not-exist',
      allowRedownload: false,
      packRoot: Directory('/workspace/studio-model-packs'),
    );
    expect(
      () => runtime.text2music(loadOnly: true),
      throwsA(
        isA<StudioException>().having(
          (e) => e.code,
          'code',
          'MODEL_ABI_UNVERIFIED',
        ),
      ),
    );
  });

  test('V-018 auto-accept is refused unless remainingAcceptance is actually met', () {
    final runtime = Yue2LinuxRuntime(
      runnerPath: '/tmp/studio-yue2-run-does-not-exist',
    );
    expect(
      () => runtime.autoAccept(v018Met: false),
      throwsA(
        isA<StudioException>().having((e) => e.code, 'code', 'V018_GATE_UNMET'),
      ),
    );
  });
}
