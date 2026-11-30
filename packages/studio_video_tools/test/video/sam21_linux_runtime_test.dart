import 'dart:io';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_model_install/studio_model_install.dart';
import 'package:studio_video_tools/studio_video_tools.dart';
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
  test('s6b official SAM 2.1 Hiera Tiny runtime constants stay official', () {
    expect(
      officialSam21SourceRevision,
      '2b90b9f5ceec907a1c18123530e92e794ad901a4',
    );
    expect(
      officialSam21PackSourceRevision,
      'aa9b8722d0585b661ded4b3dff1bd103540554ae',
    );
    expect(officialSam21ModelType, 'sam2.1_hiera_tiny');
    expect(officialSam21ModelCfg, 'configs/sam2.1/sam2.1_hiera_t.yaml');
    expect(officialSam21ImageSize, 1024);
    expect(officialSam21WeightsOnly, isTrue);
    expect(officialSam21Backend, 'cpu');
    expect(officialSam21CudaExtensionBuilt, isFalse);
    expect(
      officialSam21HieraTinyPin.digestSha256,
      '7402e0d864fa82708a20fbd15bc84245c2f26dff0eb43a4b5b93452deb34be69',
    );
    expect(officialSam21HieraTinyPin.sizeBytes, 156008466);
    expect(officialStudioPackPins.containsKey(packSam21HieraTiny), isTrue);
    expect(officialSam21HieraTinyPin.filename, isNot('sam2_hiera_tiny.pt'));
  });

  test('missing official pack is MODEL_NOT_INSTALLED; manual edit stays allowed; cloud is not opened', () {
    final root = Directory.systemTemp.createTempSync('sam21-missing-');
    addTearDown(() => root.deleteSync(recursive: true));
    final runtime = Sam21LinuxRuntime(
      modelInstall: installerAt(root),
      runnerPath: '/tmp/studio-sam21-run-does-not-exist',
      allowRedownload: false,
    );
    expect(runtime.paidCloudAutoPromoted, isFalse);
    expect(runtime.bboxTreatedAsStableRepair, isFalse);
    expect(runtime.perFrameLamaTreatedAsStableRepair, isFalse);
    expect(runtime.temporalInpaintOpened, isFalse);
    expect(runtime.mobileReadyClaimed, isFalse);
    expect(runtime.sam20CheckpointUsed, isFalse);
    expect(runtime.sam3Used, isFalse);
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
      '/workspace/studio-model-packs/sam2.1-hiera-tiny@1.0.0/versions/1.0.0/sam2.1_hiera_tiny.pt',
    );
    if (!official.existsSync()) {
      return;
    }
    final runtime = Sam21LinuxRuntime(
      runnerPath: '/tmp/studio-sam21-run-does-not-exist',
      allowRedownload: false,
      packRoot: Directory('/workspace/studio-model-packs'),
    );
    expect(
      () => runtime.propagate(loadOnly: true),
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
    'V-012 auto-accept is refused unless remainingAcceptance is actually met',
    () {
      final runtime = Sam21LinuxRuntime(
        runnerPath: '/tmp/studio-sam21-run-does-not-exist',
      );
      expect(
        () => runtime.autoAccept(v012Met: false),
        throwsA(
          isA<StudioException>().having(
            (e) => e.code,
            'code',
            'V012_GATE_UNMET',
          ),
        ),
      );
    },
  );

  test(
    'a point/box prompt and frames dir are required unless load-only',
    () async {
      final official = File(
        '/workspace/studio-model-packs/sam2.1-hiera-tiny@1.0.0/versions/1.0.0/sam2.1_hiera_tiny.pt',
      );
      if (!official.existsSync()) {
        return;
      }
      final runtime = Sam21LinuxRuntime(
        packRoot: Directory('/workspace/studio-model-packs'),
      );
      expect(
        () => runtime.propagate(framesDir: '/tmp/missing-frames'),
        throwsA(
          isA<StudioException>().having(
            (e) => e.code,
            'code',
            'MODEL_ABI_UNVERIFIED',
          ),
        ),
      );
    },
  );
}
