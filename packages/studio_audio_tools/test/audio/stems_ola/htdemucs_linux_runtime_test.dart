import 'dart:io';
import 'dart:typed_data';

import 'package:studio_audio_tools/studio_audio_tools.dart';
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

void plantCorruptDemucs(Directory root) {
  final version = Directory('${root.path}/demucs-htdemucs@1.0.0/versions/1.0.0')
    ..createSync(recursive: true);
  File('${version.path}/955717e8-8726e21a.th').writeAsBytesSync([1, 2, 3, 4]);
  File('${version.path}/manifest.json').writeAsStringSync(
    '{"packId":"demucs-htdemucs@1.0.0","version":"1.0.0",'
    '"digestSha256":"${officialDemucsHtdemucsPin.digestSha256}",'
    '"sizeBytes":4,"filename":"955717e8-8726e21a.th",'
    '"verifyKind":"upstreamDigest","licenseStatus":"unknown"}',
  );
  File('${root.path}/demucs-htdemucs@1.0.0/current').writeAsStringSync('1.0.0');
  File('${root.path}/demucs-htdemucs@1.0.0/versions.json')
      .writeAsStringSync('["1.0.0"]');
}

void writeSilenceWav44100(File file, {int seconds = 1}) {
  final count = officialStemSampleRate * seconds * 2;
  final payload = Uint8List(count * 4);
  final header = ByteData(44);
  header.setUint32(0, 0x46464952, Endian.little);
  header.setUint32(4, 36 + payload.length, Endian.little);
  header.setUint32(8, 0x45564157, Endian.little);
  header.setUint32(12, 0x20746d66, Endian.little);
  header.setUint32(16, 16, Endian.little);
  header.setUint16(20, 3, Endian.little); // IEEE float
  header.setUint16(22, 2, Endian.little);
  header.setUint32(24, officialStemSampleRate, Endian.little);
  header.setUint32(28, officialStemSampleRate * 8, Endian.little);
  header.setUint16(32, 8, Endian.little);
  header.setUint16(34, 32, Endian.little);
  header.setUint32(36, 0x61746164, Endian.little);
  header.setUint32(40, payload.length, Endian.little);
  file.writeAsBytesSync([...header.buffer.asUint8List(), ...payload]);
}

void main() {
  test('s8r product policy constants stay official', () {
    expect(officialStemLabels, ['drums', 'bass', 'other', 'vocals']);
    expect(officialStemSampleRate, 44100);
    expect(officialHtdemucsSegmentCapSeconds, 7.8);
    expect(officialHtdemucsProductSegmentSeconds, 6.0);
    expect(officialHtdemucsOverlap, 0.25);
    expect(officialHtdemucsShifts, 0);
    expect(officialDemucsVersion, '4.0.1');
    expect(
      officialDemucsSourceRevision,
      'ef66d254cd6d558e207eeff2c4b8d053db2e77dd',
    );
  });

  test('missing official pack is MODEL_NOT_INSTALLED; manual edit stays allowed; cloud is not opened', () {
    final root = Directory.systemTemp.createTempSync('demucs-missing-');
    addTearDown(() => root.deleteSync(recursive: true));
    final runtime = HtdemucsLinuxRuntime(
      modelInstall: installerAt(root),
      runnerPath: '/tmp/studio-demucs-run-does-not-exist',
      allowRedownload: false,
    );
    expect(runtime.paidCloudAutoPromoted, isFalse);
    runtime.modelInstall.assertManualEditAllowed();
    expect(
      () => runtime.resolveOfficialModelPath(),
      throwsA(
        isA<StudioException>()
            .having((e) => e.code, 'code', modelNotInstalled)
            .having((e) => e.path, 'path', packDemucsHtdemucs),
      ),
    );
    expect(
      () => runtime.autoAccept(v010Met: false),
      throwsA(
        isA<StudioException>().having((e) => e.code, 'code', 'V010_GATE_UNMET'),
      ),
    );
  });

  test('missing Linux htdemucs runner is MODEL_ABI_UNVERIFIED when the pack is present', () async {
    final runtime = HtdemucsLinuxRuntime(
      runnerPath: '/tmp/studio-demucs-run-does-not-exist',
      allowRedownload: false,
    );
    if (runtime.modelInstall.installedPath(packDemucsHtdemucs) == null) {
      return;
    }
    final wav = File('${Directory.systemTemp.path}/studio-demucs-silence.wav');
    writeSilenceWav44100(wav);
    await expectLater(
      runtime.separateWav(wav.path),
      throwsA(
        isA<StudioException>().having(
          (e) => e.code,
          'code',
          'MODEL_ABI_UNVERIFIED',
        ),
      ),
    );
    runtime.modelInstall.assertManualEditAllowed();
  });

  test(
    'digest mismatch without redownload is MODEL_PACK_BAD_SIGNATURE',
    () async {
      final root = Directory.systemTemp.createTempSync('demucs-bad-digest-');
      addTearDown(() => root.deleteSync(recursive: true));
      plantCorruptDemucs(root);
      final runtime = HtdemucsLinuxRuntime(
        modelInstall: installerAt(root),
        runnerPath: '/tmp/studio-demucs-run-does-not-exist',
        allowRedownload: false,
      );
      await expectLater(
        runtime.resolveOfficialModelPath(),
        throwsA(
          isA<StudioException>()
              .having((e) => e.code, 'code', modelPackBadSignature)
              .having((e) => e.path, 'path', 'digest'),
        ),
      );
    },
  );

  test('Linux runner loads the installed official pack and does not overwrite or auto-accept', () async {
    final runtime = HtdemucsLinuxRuntime(allowRedownload: false);
    if (runtime.resolveRunnerPath() == null) {
      markTestSkipped(
        'official Linux studio-demucs-run is not built on this host',
      );
      return;
    }
    if (runtime.modelInstall.installedPath(packDemucsHtdemucs) == null) {
      markTestSkipped('demucs-htdemucs@1.0.0 is not installed on this host');
      return;
    }
    final loaded = await runtime.separateWav('/tmp/unused.wav', loadOnly: true);
    expect(loaded.version, officialDemucsVersion);
    expect(loaded.sourceRevision, officialDemucsSourceRevision);
    expect(loaded.checkpointSha256, officialDemucsHtdemucsPin.digestSha256);
    expect(loaded.sources, officialStemLabels);
    expect(loaded.bagOfModels, isFalse);
    expect(loaded.htdemucsFt, isFalse);
    expect(loaded.crossBackendBitExactClaimed, isFalse);
    expect(loaded.cloudJobStarted, isFalse);
    expect(loaded.segmentCapSeconds, officialHtdemucsSegmentCapSeconds);
    expect(loaded.shifts, 0);

    final silence = File(
      '${Directory.systemTemp.path}/studio-demucs-runtime-silence.wav',
    );
    writeSilenceWav44100(silence, seconds: 1);
    final originalBytes = silence.readAsBytesSync();
    final separated = await runtime.separateWav(silence.path);
    expect(separated.realInferenceClaimed, isTrue);
    expect(separated.sources, officialStemLabels);
    expect(separated.inputSampleCount, officialStemSampleRate);
    expect(separated.outputSampleCount, officialStemSampleRate);
    expect(separated.hasNan, isFalse);
    expect(separated.hasClip, isFalse);
    expect(separated.residualIsZeroClaimed, isFalse);
    expect(separated.originalOverwritten, isFalse);
    expect(separated.cloudJobStarted, isFalse);
    expect(separated.pureModelAccompanimentClaimed, isFalse);
    expect(separated.accompanimentContainsResidual, isTrue);
    expect(separated.accompanimentDefinition, 'original-minus-vocals');
    expect(
      separated.reconstructionWithResidualRelativeRms,
      lessThanOrEqualTo(1e-5),
    );
    expect(silence.readAsBytesSync(), originalBytes);
    expect(
      () => runtime.autoAccept(v010Met: false),
      throwsA(
        isA<StudioException>().having((e) => e.code, 'code', 'V010_GATE_UNMET'),
      ),
    );
  }, timeout: Timeout(Duration(minutes: 5)));
}
