import 'dart:io';
import 'dart:typed_data';

import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_image_tools/studio_image_tools.dart';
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

void plantCorruptRealesrgan(Directory root) {
  final version = Directory(
    '${root.path}/realesrgan-x4plus@1.0.0/versions/1.0.0',
  )..createSync(recursive: true);
  File('${version.path}/RealESRGAN_x4plus.pth').writeAsBytesSync([1, 2, 3, 4]);
  File('${version.path}/manifest.json').writeAsStringSync(
    '{"packId":"realesrgan-x4plus@1.0.0","version":"1.0.0",'
    '"digestSha256":"${officialRealesrganX4plusPin.digestSha256}",'
    '"sizeBytes":4,"filename":"RealESRGAN_x4plus.pth",'
    '"verifyKind":"upstreamDigest","licenseStatus":"unknown"}',
  );
  File('${root.path}/realesrgan-x4plus@1.0.0/current')
      .writeAsStringSync('1.0.0');
  File('${root.path}/realesrgan-x4plus@1.0.0/versions.json')
      .writeAsStringSync('["1.0.0"]');
}

void writeGradientPpm(File file, {int width = 16, int height = 16}) {
  final payload = Uint8List(width * height * 3);
  var i = 0;
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      payload[i++] = (x * 16) & 0xff;
      payload[i++] = (y * 16) & 0xff;
      payload[i++] = 128;
    }
  }
  file.writeAsBytesSync([
    ...('P6\n$width $height\n255\n').codeUnits,
    ...payload,
  ]);
}

void main() {
  test('s8t product policy constants stay official', () {
    expect(officialRealesrganNativeScale, 4);
    expect(officialRealesrganInitialHalo, 32);
    expect(officialRealesrganHalo, 96);
    expect(officialRealesrganCoreTile, 32);
    expect(officialRealesrganPadding, 'reflect101');
    expect(officialRealesrganChannelOrder, 'RGB');
    expect(officialRealesrganInputBlob, 'data');
    expect(officialRealesrganOutputBlob, 'output');
    expect(officialRealesrganBackend, 'cpu');
    expect(officialRealesrganVersion, '0.3.0');
    expect(
      officialRealesrganSourceRevision,
      'fa4c8a03ae3dbc9ea6ed471a6ab5da94ac15c2ea',
    );
    expect(
      officialNcnnSourceRevision,
      '7e36d25cb153092ba87a60530455c7376fedf452',
    );
    expect(officialNcnnTag, '20261020');
    expect(
      officialRealesrganX4plusPin.digestSha256,
      '4fa0d38905f75ac06eb49a7951b426670021be3018265fd191d2125df9d682f1',
    );
  });

  test('missing official pack is MODEL_NOT_INSTALLED; manual edit stays allowed; cloud is not opened', () {
    final root = Directory.systemTemp.createTempSync('realesrgan-missing-');
    addTearDown(() => root.deleteSync(recursive: true));
    final runtime = RealesrganLinuxRuntime(
      modelInstall: installerAt(root),
      runnerPath: '/tmp/studio-realesrgan-run-does-not-exist',
      allowRedownload: false,
    );
    expect(runtime.paidCloudAutoPromoted, isFalse);
    expect(runtime.vulkanPassInvented, isFalse);
    expect(runtime.ncnnDirectMetalZeroCopyClaimed, isFalse);
    expect(runtime.videoFlickerFreeClaimed, isFalse);
    expect(runtime.magnificationIsNewRealDetail, isFalse);
    runtime.modelInstall.assertManualEditAllowed();
    expect(
      () => runtime.resolveOfficialModelPath(),
      throwsA(
        isA<StudioException>()
            .having((e) => e.code, 'code', modelNotInstalled)
            .having((e) => e.path, 'path', packRealesrganX4plus),
      ),
    );
    expect(
      () => runtime.autoAccept(v013Met: false),
      throwsA(
        isA<StudioException>().having((e) => e.code, 'code', 'V013_GATE_UNMET'),
      ),
    );
    expect(
      () => runtime.dropWatermarkWarning(),
      throwsA(
        isA<StudioException>().having(
          (e) => e.code,
          'code',
          'WATERMARK_WARNING_REQUIRED',
        ),
      ),
    );
    expect(
      () => runtime.autoApplyFailedFrame(),
      throwsA(
        isA<StudioException>().having(
          (e) => e.code,
          'code',
          'FAILED_FRAME_NOT_AUTO_APPLIED',
        ),
      ),
    );
    expect(
      () => runtime.removeCopyrightWatermark(),
      throwsA(
        isA<StudioException>().having(
          (e) => e.code,
          'code',
          'RIGHTS_FORBIDDEN',
        ),
      ),
    );
    expect(
      () => runtime.loadFullFilmIntoRam(),
      throwsA(
        isA<StudioException>().having(
          (e) => e.code,
          'code',
          'FULL_FILM_RESIDENT',
        ),
      ),
    );
    expect(
      () => runtime.releaseVideoByImageQualification(),
      throwsA(
        isA<StudioException>().having(
          (e) => e.code,
          'code',
          'VIDEO_GATE_INDEPENDENT',
        ),
      ),
    );
    expect(
      () => runtime.claimMagnificationIsNewRealDetail(),
      throwsA(
        isA<StudioException>().having(
          (e) => e.code,
          'code',
          'UNSUPPORTED_EDIT_TECHNIQUE',
        ),
      ),
    );
  });

  test('missing Linux realesrgan runner is MODEL_ABI_UNVERIFIED when the pack is present', () async {
    final runtime = RealesrganLinuxRuntime(
      runnerPath: '/tmp/studio-realesrgan-run-does-not-exist',
      allowRedownload: false,
    );
    if (runtime.modelInstall.installedPath(packRealesrganX4plus) == null) {
      return;
    }
    final ppm = File(
      '${Directory.systemTemp.path}/studio-realesrgan-missing-runner.ppm',
    );
    writeGradientPpm(ppm);
    await expectLater(
      runtime.enhance(inputPath: ppm.path, outputPath: '${ppm.path}.out.ppm'),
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
      final root = Directory.systemTemp.createTempSync(
        'realesrgan-bad-digest-',
      );
      addTearDown(() => root.deleteSync(recursive: true));
      plantCorruptRealesrgan(root);
      final runtime = RealesrganLinuxRuntime(
        modelInstall: installerAt(root),
        runnerPath: '/tmp/studio-realesrgan-run-does-not-exist',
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
    final runtime = RealesrganLinuxRuntime(allowRedownload: false);
    if (runtime.resolveRunnerPath() == null) {
      markTestSkipped(
        'official Linux studio-realesrgan-run is not built on this host',
      );
      return;
    }
    if (runtime.modelInstall.installedPath(packRealesrganX4plus) == null) {
      markTestSkipped('realesrgan-x4plus@1.0.0 is not installed on this host');
      return;
    }
    final loaded = await runtime.enhance(loadOnly: true);
    expect(loaded.checkpointSha256, officialRealesrganX4plusPin.digestSha256);
    expect(loaded.paramSha256, officialConvertedParamSha256);
    expect(loaded.binSha256, officialConvertedBinSha256);
    expect(loaded.backend, officialRealesrganBackend);
    expect(loaded.vulkanAvailable, isFalse);
    expect(loaded.vulkanPassInvented, isFalse);
    expect(loaded.ncnnDirectMetalZeroCopyClaimed, isFalse);
    expect(loaded.videoFlickerFreeClaimed, isFalse);
    expect(loaded.magnificationIsNewRealDetail, isFalse);
    expect(loaded.generatedDetailIsFact, isFalse);
    expect(loaded.cloudJobStarted, isFalse);
    expect(loaded.channelOrder, officialRealesrganChannelOrder);
    expect(loaded.inputBlob, officialRealesrganInputBlob);
    expect(loaded.outputBlob, officialRealesrganOutputBlob);
    expect(loaded.nativeScale, officialRealesrganNativeScale);
    expect(loaded.realesrganSourceRevision, officialRealesrganSourceRevision);
    expect(loaded.ncnnSourceRevision, officialNcnnSourceRevision);

    final input = File(
      '${Directory.systemTemp.path}/studio-realesrgan-runtime-in.ppm',
    );
    writeGradientPpm(input, width: 16, height: 16);
    final originalBytes = input.readAsBytesSync();
    final output = File(
      '${Directory.systemTemp.path}/studio-realesrgan-runtime-out.ppm',
    );
    if (output.existsSync()) output.deleteSync();
    final enhanced = await runtime.enhance(
      inputPath: input.path,
      outputPath: output.path,
      fullImage: true,
      halo: 0,
    );
    expect(enhanced.realInferenceClaimed, isTrue);
    expect(enhanced.inputWidth, 16);
    expect(enhanced.inputHeight, 16);
    expect(enhanced.outputWidth, 64);
    expect(enhanced.outputHeight, 64);
    expect(enhanced.hasNan, isFalse);
    expect(enhanced.originalOverwritten, isFalse);
    expect(enhanced.cloudJobStarted, isFalse);
    expect(enhanced.failedFramesAutoApplied, isFalse);
    expect(enhanced.watermarkWarningDropped, isFalse);
    expect(enhanced.generatedDetailIsFact, isFalse);
    expect(enhanced.magnificationIsNewRealDetail, isFalse);
    expect(input.readAsBytesSync(), originalBytes);
    expect(output.existsSync(), isTrue);
    expect(
      () => runtime.autoAccept(v013Met: false),
      throwsA(
        isA<StudioException>().having((e) => e.code, 'code', 'V013_GATE_UNMET'),
      ),
    );
  }, timeout: Timeout(Duration(minutes: 5)));
}
