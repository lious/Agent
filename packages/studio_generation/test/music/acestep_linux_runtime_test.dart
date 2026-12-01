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
  test('s10 official ACE-Step runtime constants stay official', () {
    expect(
      officialAcestepSourceRevision,
      'ca1e85fe9430179831e6bc6be790c332190a3866',
    );
    expect(
      officialAcestepLicenseCommit,
      '910a4dd82aa663925451d0b161a32d21d92ac297',
    );
    expect(officialAcestepRepo, 'https://github.com/ACE-Music/ACE-Step-1.5');
    expect(officialAcestepLicense, 'MIT');
    expect(officialAcestepBackend, 'cpu');
    expect(officialAcestepSampleRate, 48000);
    expect(
      officialAcestepCatalogDigest,
      '9be55a72fba19f6d1e9287aaf3ca8f2efa14da0a14a7ebab3c7dc9ea396f2d7a',
    );
    expect(officialAcestepDitName, 'acestep-v15-turbo');
    expect(officialAcestepLmName, 'acestep-5Hz-lm-1.7B');
    expect(officialAcestepDefaultDurationSeconds, 10.0);
    expect(officialAcestepDefaultInferenceSteps, 8);
    expect(officialAcestepTrustRemoteCode, isFalse);
    expect(officialAcestep15Pin.digestSha256, officialAcestepCatalogDigest);
    expect(officialAcestep15Pin.sizeBytes, 10092102593);
    expect(officialStudioPackPins.containsKey(packAcestep15), isTrue);
    expect(officialStudioPackPins.containsKey('rnnoise@1.0.0'), isFalse);
  });

  test('missing official pack is MODEL_NOT_INSTALLED; manual edit stays allowed; cloud is not opened', () {
    final root = Directory.systemTemp.createTempSync('ace-missing-');
    addTearDown(() => root.deleteSync(recursive: true));
    final runtime = AceStepLinuxRuntime(
      modelInstall: installerAt(root),
      runnerPath: '/tmp/studio-acestep-run-does-not-exist',
      allowRedownload: false,
    );
    expect(runtime.paidCloudAutoPromoted, isFalse);
    expect(runtime.officialPromotionalSpeedClaimedAsSla, isFalse);
    expect(runtime.listeningMedianInvented, isFalse);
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
      '/workspace/studio-model-packs/acestep-1.5@1.0.0/versions/1.0.0',
    );
    if (!official.existsSync()) {
      return;
    }
    final runtime = AceStepLinuxRuntime(
      runnerPath: '/tmp/studio-acestep-run-does-not-exist',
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

  test('V-016 auto-accept is refused unless remainingAcceptance is actually met', () {
    final runtime = AceStepLinuxRuntime(
      runnerPath: '/tmp/studio-acestep-run-does-not-exist',
    );
    expect(
      () => runtime.autoAccept(v016Met: false),
      throwsA(
        isA<StudioException>().having((e) => e.code, 'code', 'V016_GATE_UNMET'),
      ),
    );
  });
}
