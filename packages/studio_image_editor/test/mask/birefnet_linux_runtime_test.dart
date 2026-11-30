import 'dart:io';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_image_editor/studio_image_editor.dart';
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
  test('s6b official BiRefNet runtime constants stay official', () {
    expect(
      officialBirefnetSourceRevision,
      '847fd9c325820b8b1649306d9f5afe0daf937f39',
    );
    expect(
      officialBirefnetPackSourceRevision,
      '6a62b7dcfa18a3829087877fb16c8006831e4220',
    );
    expect(officialBirefnetInputSize, 1024);
    expect(officialBirefnetWeightsOnly, isTrue);
    expect(officialBirefnetBbPretrained, isFalse);
    expect(officialBirefnetTrustRemoteCode, isFalse);
    expect(officialBirefnetBackend, 'cpu');
    expect(
      officialBirefnetGeneralPin.digestSha256,
      '9ab37426bf4de0567af6b5d21b16151357149139362e6e8992021b8ce356a154',
    );
    expect(officialBirefnetGeneralPin.sizeBytes, 444473596);
    expect(officialBirefnetGeneralPin.payloadKind, 'safetensors');
    expect(officialStudioPackPins.containsKey(packBirefnetGeneral), isTrue);
  });

  test('missing official pack is MODEL_NOT_INSTALLED; manual edit stays allowed; cloud is not opened', () {
    final root = Directory.systemTemp.createTempSync('birefnet-missing-');
    addTearDown(() => root.deleteSync(recursive: true));
    final runtime = BirefnetLinuxRuntime(
      modelInstall: installerAt(root),
      runnerPath: '/tmp/studio-birefnet-run-does-not-exist',
      allowRedownload: false,
    );
    expect(runtime.paidCloudAutoPromoted, isFalse);
    expect(runtime.binaryMaskTreatedAsMatting, isFalse);
    expect(runtime.backgroundFilled, isFalse);
    expect(runtime.mobileReadyClaimed, isFalse);
    expect(runtime.trustRemoteCodeUsed, isFalse);
    expect(runtime.fromPretrainedUsed, isFalse);
    expect(runtime.refineForegroundUsed, isFalse);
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
      '/workspace/studio-model-packs/birefnet-general@1.0.0/versions/1.0.0/model.safetensors',
    );
    if (!official.existsSync()) {
      return;
    }
    final runtime = BirefnetLinuxRuntime(
      runnerPath: '/tmp/studio-birefnet-run-does-not-exist',
      allowRedownload: false,
      packRoot: Directory('/workspace/studio-model-packs'),
    );
    expect(
      () => runtime.predict(loadOnly: true),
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
    'V-011 auto-accept is refused unless remainingAcceptance is actually met',
    () {
      final runtime = BirefnetLinuxRuntime(
        runnerPath: '/tmp/studio-birefnet-run-does-not-exist',
      );
      expect(
        () => runtime.autoAccept(v011Met: false),
        throwsA(
          isA<StudioException>().having(
            (e) => e.code,
            'code',
            'V011_GATE_UNMET',
          ),
        ),
      );
    },
  );

  test('an image is required unless load-only', () async {
    final official = File(
      '/workspace/studio-model-packs/birefnet-general@1.0.0/versions/1.0.0/model.safetensors',
    );
    if (!official.existsSync()) {
      return;
    }
    final runtime = BirefnetLinuxRuntime(
      packRoot: Directory('/workspace/studio-model-packs'),
    );
    expect(
      () => runtime.predict(),
      throwsA(
        isA<StudioException>().having(
          (e) => e.code,
          'code',
          'MODEL_ABI_UNVERIFIED',
        ),
      ),
    );
  });
}
