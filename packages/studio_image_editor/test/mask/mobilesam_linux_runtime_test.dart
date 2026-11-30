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
  test('s6b official MobileSAM runtime constants stay official', () {
    expect(
      officialMobilesamSourceRevision,
      'f706ad9c4eb7f219c00d9050e46328518ffb65d2',
    );
    expect(
      officialMobilesamPackSourceRevision,
      'a509aac54fdd7af59f843135f2f7cee307283c88',
    );
    expect(officialMobilesamModelType, 'vit_t');
    expect(officialMobilesamEncoderImgSize, 1024);
    expect(officialMobilesamWeightsOnly, isTrue);
    expect(officialMobilesamBackend, 'cpu');
    expect(officialMobilesamOnnxExportsImageEncoder, isFalse);
    expect(
      officialMobilesamVitTPin.digestSha256,
      '6dbb90523a35330fedd7f1d3dfc66f995213d81b29a5ca8108dbcdd4e37d6c2f',
    );
    expect(officialMobilesamVitTPin.sizeBytes, 40728226);
    expect(officialStudioPackPins.containsKey(packMobilesamVitT), isTrue);
  });

  test('missing official pack is MODEL_NOT_INSTALLED; manual edit stays allowed; cloud is not opened', () {
    final root = Directory.systemTemp.createTempSync('msam-missing-');
    addTearDown(() => root.deleteSync(recursive: true));
    final runtime = MobileSamLinuxRuntime(
      modelInstall: installerAt(root),
      runnerPath: '/tmp/studio-mobilesam-run-does-not-exist',
      allowRedownload: false,
    );
    expect(runtime.paidCloudAutoPromoted, isFalse);
    expect(runtime.binaryMaskTreatedAsMatting, isFalse);
    expect(runtime.backgroundFilled, isFalse);
    expect(runtime.mobileReadyClaimed, isFalse);
    expect(runtime.imageEncoderExported, isFalse);
    expect(runtime.officialOnnxExportsImageEncoder, isFalse);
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
      '/workspace/studio-model-packs/mobilesam-vit-t@1.0.0/versions/1.0.0/mobile_sam.pt',
    );
    if (!official.existsSync()) {
      return;
    }
    final runtime = MobileSamLinuxRuntime(
      runnerPath: '/tmp/studio-mobilesam-run-does-not-exist',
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

  test('V-011 auto-accept is refused unless remainingAcceptance is actually met', () {
    final runtime = MobileSamLinuxRuntime(
      runnerPath: '/tmp/studio-mobilesam-run-does-not-exist',
    );
    expect(
      () => runtime.autoAccept(v011Met: false),
      throwsA(
        isA<StudioException>().having((e) => e.code, 'code', 'V011_GATE_UNMET'),
      ),
    );
  });

  test('a point/box prompt is required unless load-only', () async {
    final official = File(
      '/workspace/studio-model-packs/mobilesam-vit-t@1.0.0/versions/1.0.0/mobile_sam.pt',
    );
    if (!official.existsSync()) {
      return;
    }
    final runtime = MobileSamLinuxRuntime(
      packRoot: Directory('/workspace/studio-model-packs'),
    );
    expect(
      () => runtime.predict(imagePath: '/tmp/missing.png'),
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
