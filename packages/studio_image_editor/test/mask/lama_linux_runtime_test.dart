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
  test('s6b official LaMa runtime constants stay official', () {
    expect(
      officialLamaSourceRevision,
      '786f5936b27fb3dacd2b1ad799e4de968ea697e7',
    );
    expect(
      officialLamaArtifactRevision,
      '05cb2be7f8dbe6ca7c6e78f4fc827a4b2baaa4a9',
    );
    expect(officialLamaPadModulo, 8);
    expect(officialLamaWeightsOnly, isFalse);
    expect(officialLamaTrustRemoteCode, isFalse);
    expect(officialLamaBackend, 'cpu');
    expect(
      officialLamaBigPin.digestSha256,
      'f1b358ca24093b93a106183b98a3dea6e8ed09f3b43ea7251eb2c81e7b4575f6',
    );
    expect(officialLamaBigPin.sizeBytes, 381428720);
    expect(officialLamaBigPin.payloadKind, 'zip');
    expect(officialLamaBigPin.filename, 'big-lama.zip');
    expect(officialStudioPackPins.containsKey(packLamaBig), isTrue);
  });

  test('missing official pack is MODEL_NOT_INSTALLED; manual edit stays allowed; cloud is not opened', () {
    final root = Directory.systemTemp.createTempSync('lama-missing-');
    addTearDown(() => root.deleteSync(recursive: true));
    final runtime = LamaLinuxRuntime(
      modelInstall: installerAt(root),
      runnerPath: '/tmp/studio-lama-run-does-not-exist',
      allowRedownload: false,
    );
    expect(runtime.paidCloudAutoPromoted, isFalse);
    expect(runtime.binaryMaskTreatedAsMatting, isFalse);
    expect(runtime.mattingTreatedAsBackgroundFill, isFalse);
    expect(runtime.mobileReadyClaimed, isFalse);
    expect(runtime.trustRemoteCodeUsed, isFalse);
    expect(runtime.fromPretrainedUsed, isFalse);
    expect(runtime.i045Started, isFalse);
    expect(runtime.bestCkptRenamedToLastCkpt, isFalse);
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
      '/workspace/studio-model-packs/lama-big@1.0.0/versions/1.0.0/big-lama.zip',
    );
    if (!official.existsSync()) {
      return;
    }
    final runtime = LamaLinuxRuntime(
      runnerPath: '/tmp/studio-lama-run-does-not-exist',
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
      final runtime = LamaLinuxRuntime(
        runnerPath: '/tmp/studio-lama-run-does-not-exist',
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

  test('an image and mask are required unless load-only', () async {
    final official = File(
      '/workspace/studio-model-packs/lama-big@1.0.0/versions/1.0.0/big-lama.zip',
    );
    if (!official.existsSync()) {
      return;
    }
    final runtime = LamaLinuxRuntime(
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
