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

void plantCorruptKokoro(Directory root) {
  final version = Directory('${root.path}/kokoro-82m@1.0.0/versions/1.0.0')
    ..createSync(recursive: true);
  File('${version.path}/kokoro-v1_0.pth').writeAsBytesSync([1, 2, 3, 4]);
  File('${version.path}/manifest.json').writeAsStringSync(
    '{"packId":"kokoro-82m@1.0.0","version":"1.0.0",'
    '"digestSha256":"${officialKokoro82mPin.digestSha256}",'
    '"sizeBytes":4,"filename":"kokoro-v1_0.pth",'
    '"verifyKind":"upstreamDigest","licenseStatus":"unknown"}',
  );
  File('${root.path}/kokoro-82m@1.0.0/current').writeAsStringSync('1.0.0');
  File('${root.path}/kokoro-82m@1.0.0/versions.json')
      .writeAsStringSync('["1.0.0"]');
}

void main() {
  test('s8s official runtime constants stay official', () {
    expect(officialKokoroVersion, '0.9.4');
    expect(
      officialKokoroSourceRevision,
      'dfb907a02bba8152ca444717ca5d78747ccb4bec',
    );
    expect(officialMisakiVersion, '0.9.4');
    expect(
      officialMisakiSourceRevision,
      'fba1236595f2d2bf21d414ba6e57d25256afada3',
    );
    expect(officialKokoroSampleRate, speechTargetHz);
    expect(officialKokoroStyleDim, 256);
    expect(officialKokoroConfigStyleDim, 128);
    expect(officialKokoroContextLength, 512);
    expect(officialKokoroMaxPhonemeChars, 510);
    expect(officialKokoroDefaultVoice, 'af_heart');
    expect(officialEspeakNgLicense, 'GPL-3');
    expect(phonemeUnsupported, 'PHONEME_UNSUPPORTED');
  });

  test('missing official pack is MODEL_NOT_INSTALLED; manual edit stays allowed; cloud is not opened', () {
    final root = Directory.systemTemp.createTempSync('kokoro-missing-');
    addTearDown(() => root.deleteSync(recursive: true));
    final runtime = KokoroLinuxRuntime(
      modelInstall: installerAt(root),
      runnerPath: '/tmp/studio-kokoro-run-does-not-exist',
      allowRedownload: false,
    );
    expect(runtime.paidCloudAutoPromoted, isFalse);
    expect(runtime.ttsIsSinging, isFalse);
    runtime.modelInstall.assertManualEditAllowed();
    expect(
      () => runtime.resolveOfficialModelPath(),
      throwsA(
        isA<StudioException>().having((e) => e.code, 'code', modelNotInstalled),
      ),
    );
  });

  test('missing official runner is MODEL_ABI_UNVERIFIED after a digest-valid pack is planted', () async {
    final root = Directory.systemTemp.createTempSync('kokoro-runner-');
    addTearDown(() => root.deleteSync(recursive: true));
    final official = File(
      '/workspace/studio-model-packs/kokoro-82m@1.0.0/versions/1.0.0/kokoro-v1_0.pth',
    );
    if (!official.existsSync()) {
      return;
    }
    final version = Directory('${root.path}/kokoro-82m@1.0.0/versions/1.0.0')
      ..createSync(recursive: true);
    official.copySync('${version.path}/kokoro-v1_0.pth');
    File('${version.path}/manifest.json').writeAsStringSync(
      '{"packId":"kokoro-82m@1.0.0","version":"1.0.0",'
      '"digestSha256":"${officialKokoro82mPin.digestSha256}",'
      '"sizeBytes":${officialKokoro82mPin.sizeBytes},'
      '"filename":"kokoro-v1_0.pth",'
      '"verifyKind":"upstreamDigest","licenseStatus":"unknown"}',
    );
    File('${root.path}/kokoro-82m@1.0.0/current').writeAsStringSync('1.0.0');
    File('${root.path}/kokoro-82m@1.0.0/versions.json')
        .writeAsStringSync('["1.0.0"]');
    final runtime = KokoroLinuxRuntime(
      modelInstall: installerAt(root),
      runnerPath: '/tmp/studio-kokoro-run-does-not-exist',
      allowRedownload: false,
    );
    expect(
      () => runtime.synthesize(text: 'Hello.', loadOnly: true),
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
    'corrupt digest without redownload is rejected; pack is not fetched',
    () {
      final root = Directory.systemTemp.createTempSync('kokoro-corrupt-');
      addTearDown(() => root.deleteSync(recursive: true));
      plantCorruptKokoro(root);
      final runtime = KokoroLinuxRuntime(
        modelInstall: installerAt(root),
        allowRedownload: false,
      );
      expect(
        () => runtime.resolveOfficialModelPath(),
        throwsA(
          isA<StudioException>().having(
            (e) => e.code,
            'code',
            modelPackBadSignature,
          ),
        ),
      );
    },
  );

  test('V-014 is not auto-accepted when remainingAcceptance is unmet', () {
    final runtime = KokoroLinuxRuntime(
      modelInstall: installerAt(
        Directory.systemTemp.createTempSync('kokoro-gate-'),
      ),
    );
    expect(
      () => runtime.autoAccept(v014Met: false),
      throwsA(
        isA<StudioException>().having((e) => e.code, 'code', 'V014_GATE_UNMET'),
      ),
    );
  });

  test('installed official pack load-only uses the shared module and does not sing or open a cloud job', () async {
    final officialRoot = Directory('/workspace/studio-model-packs');
    final runner = File(
      '/workspace/toolchains/kokoro-runtime/bin/studio-kokoro-run',
    );
    if (!runner.existsSync()) {
      return;
    }
    final runtime = KokoroLinuxRuntime(
      modelInstall: installerAt(officialRoot),
      runnerPath: runner.path,
      allowRedownload: false,
    );
    final result = await runtime.synthesize(loadOnly: true);
    expect(result.checkpointSha256, officialKokoro82mPin.digestSha256);
    expect(result.version, officialKokoroVersion);
    expect(result.sourceRevision, officialKokoroSourceRevision);
    expect(result.misakiSourceRevision, officialMisakiSourceRevision);
    expect(result.espeakNgDataCopiedIntoPack, isFalse);
    expect(result.espeakRelicensedAsApache, isFalse);
    expect(result.sherpaMultiLangTarballUsed, isFalse);
    expect(result.v019Used, isFalse);
    expect(result.unofficialQuantizationUsed, isFalse);
    expect(result.ttsIsSinging, isFalse);
    expect(result.cloudJobStarted, isFalse);
    expect(result.originalOverwritten, isFalse);
    expect(runtime.paidCloudAutoPromoted, isFalse);
  });

  test(
    'unknown phonemes raise PHONEME_UNSUPPORTED and are not skipped',
    () async {
      final officialRoot = Directory('/workspace/studio-model-packs');
      final runner = File(
        '/workspace/toolchains/kokoro-runtime/bin/studio-kokoro-run',
      );
      if (!runner.existsSync()) {
        return;
      }
      final runtime = KokoroLinuxRuntime(
        modelInstall: installerAt(officialRoot),
        runnerPath: runner.path,
        allowRedownload: false,
      );
      expect(
        () => runtime.synthesize(phonemes: 'hɛˈlo \$'),
        throwsA(
          isA<StudioException>().having(
            (e) => e.code,
            'code',
            phonemeUnsupported,
          ),
        ),
      );
    },
  );
}
