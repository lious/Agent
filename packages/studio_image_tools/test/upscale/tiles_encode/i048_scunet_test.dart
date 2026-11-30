import 'package:studio_contracts/studio_contracts.dart';
import 'package:studio_image_tools/studio_image_tools.dart';
import 'package:studio_model_install/studio_model_install.dart';
import 'package:test/test.dart';

/// Increment 3.80 official DEV SCUNet preview on I-048 RestoreImageJob.
/// Does not replace RealESRGAN preview and is not V-013 qualification.

Matcher code(String value) =>
    throwsA(isA<StudioException>().having((e) => e.code, 'code', value));

void main() {
  test('previewScunet without install reports MODEL_NOT_INSTALLED', () {
    final job = RestoreImageJob(sourceHash: 'img-1');
    expect(job.previewScunet, code(modelNotInstalled));
    expect(job.paidApiCalled, isFalse);
  });

  test(
    'previewScunet installed but not ready reports MODEL_PACK_NOT_READY',
    () async {
      final installer = await SyntheticModelPacks.install([
        packScunetColorRealPsnr,
      ]);
      final job = RestoreImageJob(sourceHash: 'img-1', modelInstall: installer);
      expect(job.previewScunet, code(modelPackNotReady));
    },
  );

  test('previewScunet after ready does not replace RealESRGAN and does not claim generated detail', () async {
    final packs = await SyntheticModelPacks.installAndReady([
      packScunetColorRealPsnr,
    ]);
    final job = RestoreImageJob(
      sourceHash: 'img-1',
      modelInstall: packs.installer,
      modelLifecycle: packs.lifecycle,
    );
    final receipt = job.previewScunet();
    expect(receipt.packId, packScunetColorRealPsnr);
    expect(receipt.replacesRealesrganPreview, isFalse);
    expect(receipt.generatedDetailIsFact, isFalse);
    expect(receipt.realInferenceClaimed, isFalse);
    expect(receipt.autoAccepted, isFalse);
    expect(job.srEngineInvented, isFalse);
    expect(job.denoiseEngineInvented, isFalse);
    expect(job.paidApiCalled, isFalse);
    expect(job.preview, code(modelNotInstalled));
  });
}
