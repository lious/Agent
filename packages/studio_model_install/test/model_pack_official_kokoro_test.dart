import 'package:studio_model_install/studio_model_install.dart';
import 'package:test/test.dart';

void main() {
  test('official kokoro-82m pin matches the recorded upstream artifact', () {
    final pin = officialKokoro82mPin;
    expect(pin.packId, packKokoro82m);
    expect(pin.packId, 'kokoro-82m@1.0.0');
    expect(pin.version, '1.0.0');
    expect(
      pin.payloadUrl.toString(),
      'https://huggingface.co/hexgrad/Kokoro-82M/resolve/main/kokoro-v1_0.pth',
    );
    expect(pin.filename, 'kokoro-v1_0.pth');
    expect(pin.sizeBytes, 327212226);
    expect(
      pin.digestSha256,
      '496dba118d1a58f5f3db2efc88dbdc216e0483fc89fe6e47ee1f2c53f18ad1e4',
    );
    expect(pin.payloadKind, 'torch-pth');
    expect(pin.licenseEvidence.status, 'unknown');
    expect(pin.licenseEvidence.licenseId, 'apache-2.0');
    expect(pin.licenseEvidence.grantRef, isNull);
    expect(
      pin.licenseEvidence.termsSha256,
      'c71d239df91726fc519c6eb72d318ec65820627232b2f796219e87dcf35d0ab4',
    );
    expect(
      pin.licenseEvidence.evidenceUrl,
      'https://raw.githubusercontent.com/hexgrad/kokoro/'
      'dfb907a02bba8152ca444717ca5d78747ccb4bec/LICENSE',
    );
    expect(pin.sourceRevisionNote, contains('v1.0'));
    expect(
      pin.sourceRevisionNote,
      contains('41e5892b9d8b43e56fc560f892312a328a410973'),
    );
    expect(pin.sourceRevisionNote, contains('not a sherpa-onnx archive'));
    expect(officialStudioPackPins[packKokoro82m], same(pin));
    expect(officialStudioPackPins[packWhisperBase], officialWhisperBasePin);
    expect(
      officialStudioPackPins[packDemucsHtdemucs],
      officialDemucsHtdemucsPin,
    );
    expect(
      officialStudioPackPins[packRealesrganX4plus],
      officialRealesrganX4plusPin,
    );
    expect(officialStudioPackPins.containsKey(packKokoro82m), isTrue);
    expect(pin.toManifest().verifyKind, ModelPackVerifyKind.upstreamDigest);
    expect(pin.toManifest().payloadKind, 'torch-pth');
  });

  test('official kokoro pin does not invent rnnoise, a new SCUNet id, sherpa, or a Studio grant', () {
    expect(officialStudioPackPins.containsKey('rnnoise@1.0.0'), isFalse);
    expect(
      officialStudioPackPins.containsKey(packScunetColorRealPsnr),
      isFalse,
    );
    expect(officialKokoro82mPin.licenseEvidence.grantRef, isNull);
    expect(officialKokoro82mPin.licenseEvidence.status, 'unknown');
    expect(
      officialKokoro82mPin.payloadKind,
      isNot(anyOf('pickle', 'yaml-new', 'eval-script')),
    );
    expect(officialKokoro82mPin.filename, isNot(contains('v0_19')));
    expect(officialKokoro82mPin.filename, isNot(contains('multi-lang')));
    expect(
      officialKokoro82mPin.payloadUrl.toString(),
      isNot(contains('sherpa')),
    );
  });
}
