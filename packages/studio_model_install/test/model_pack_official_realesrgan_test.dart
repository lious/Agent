import 'package:studio_model_install/studio_model_install.dart';
import 'package:test/test.dart';

void main() {
  test('official realesrgan-x4plus pin matches the recorded upstream artifact', () {
    final pin = officialRealesrganX4plusPin;
    expect(pin.packId, packRealesrganX4plus);
    expect(pin.packId, 'realesrgan-x4plus@1.0.0');
    expect(pin.version, '1.0.0');
    expect(
      pin.payloadUrl.toString(),
      'https://github.com/xinntao/Real-ESRGAN/releases/download/v0.1.0/RealESRGAN_x4plus.pth',
    );
    expect(pin.filename, 'RealESRGAN_x4plus.pth');
    expect(pin.sizeBytes, 67040989);
    expect(
      pin.digestSha256,
      '4fa0d38905f75ac06eb49a7951b426670021be3018265fd191d2125df9d682f1',
    );
    expect(pin.payloadKind, 'torch-pth');
    expect(pin.licenseEvidence.status, 'unknown');
    expect(pin.licenseEvidence.licenseId, 'bsd-3-clause');
    expect(pin.licenseEvidence.grantRef, isNull);
    expect(
      pin.licenseEvidence.termsSha256,
      '4a699ec4863d96a91fc265948a0c90033f7e8735d515524dcf3444736406e0c2',
    );
    expect(
      pin.licenseEvidence.evidenceUrl,
      'https://raw.githubusercontent.com/xinntao/Real-ESRGAN/v0.3.0/LICENSE',
    );
    expect(pin.sourceRevisionNote, contains('v0.1.0'));
    expect(
      pin.sourceRevisionNote,
      contains('4c05b20cb30aded73ed3731848a9fbbf70c7c0ac'),
    );
    expect(pin.sourceRevisionNote, contains('not a converted ncnn archive'));
    expect(officialStudioPackPins[packRealesrganX4plus], same(pin));
    expect(officialStudioPackPins[packWhisperBase], officialWhisperBasePin);
    expect(officialStudioPackPins[packDemucsHtdemucs], officialDemucsHtdemucsPin);
    expect(officialStudioPackPins.containsKey(packRealesrganX4plus), isTrue);
    expect(officialStudioPackPins.length, 3);
    expect(pin.toManifest().verifyKind, ModelPackVerifyKind.upstreamDigest);
    expect(pin.toManifest().payloadKind, 'torch-pth');
  });

  test('official realesrgan pin does not invent rnnoise, a new SCUNet id, or a Studio grant', () {
    expect(officialStudioPackPins.containsKey('rnnoise@1.0.0'), isFalse);
    expect(
      officialStudioPackPins.containsKey(packScunetColorRealPsnr),
      isFalse,
    );
    expect(officialRealesrganX4plusPin.licenseEvidence.grantRef, isNull);
    expect(officialRealesrganX4plusPin.licenseEvidence.status, 'unknown');
    expect(
      officialRealesrganX4plusPin.payloadKind,
      isNot(anyOf('pickle', 'yaml-new', 'eval-script')),
    );
    expect(officialRealesrganX4plusPin.filename, isNot(contains('anime')));
    expect(officialRealesrganX4plusPin.filename, isNot(contains('x4v3')));
  });
}
