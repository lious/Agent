import 'package:studio_model_install/studio_model_install.dart';
import 'package:test/test.dart';

void main() {
  test('official mobilesam-vit-t pin matches the recorded official artifact', () {
    final pin = officialMobilesamVitTPin;
    expect(pin.packId, packMobilesamVitT);
    expect(pin.packId, 'mobilesam-vit-t@1.0.0');
    expect(pin.version, '1.0.0');
    expect(
      pin.payloadUrl.toString(),
      'https://raw.githubusercontent.com/ChaoningZhang/MobileSAM/'
      'a509aac54fdd7af59f843135f2f7cee307283c88/weights/mobile_sam.pt',
    );
    expect(pin.filename, 'mobile_sam.pt');
    expect(pin.sizeBytes, 40728226);
    expect(
      pin.digestSha256,
      '6dbb90523a35330fedd7f1d3dfc66f995213d81b29a5ca8108dbcdd4e37d6c2f',
    );
    expect(pin.payloadKind, 'torch-pth');
    expect(pin.isSnapshot, isFalse);
    expect(pin.licenseEvidence.status, 'unknown');
    expect(pin.licenseEvidence.licenseId, 'apache-2.0');
    expect(pin.licenseEvidence.grantRef, isNull);
    expect(
      pin.licenseEvidence.termsSha256,
      'c71d239df91726fc519c6eb72d318ec65820627232b2f796219e87dcf35d0ab4',
    );
    expect(
      pin.licenseEvidence.evidenceUrl,
      'https://raw.githubusercontent.com/ChaoningZhang/MobileSAM/'
      'f706ad9c4eb7f219c00d9050e46328518ffb65d2/LICENSE',
    );
    expect(pin.sourceRevisionNote, contains('vit_t'));
    expect(
      pin.sourceRevisionNote,
      contains('a509aac54fdd7af59f843135f2f7cee307283c88'),
    );
    expect(
      pin.sourceRevisionNote,
      contains('image encoder is not already exported'),
    );
    expect(officialStudioPackPins[packMobilesamVitT], same(pin));
    expect(officialStudioPackPins[packWhisperBase], officialWhisperBasePin);
    expect(
      officialStudioPackPins[packDemucsHtdemucs],
      officialDemucsHtdemucsPin,
    );
    expect(
      officialStudioPackPins[packRealesrganX4plus],
      officialRealesrganX4plusPin,
    );
    expect(officialStudioPackPins[packKokoro82m], officialKokoro82mPin);
    expect(officialStudioPackPins[packCosyvoice20p5b], officialCosyvoice20p5bPin);
    expect(officialStudioPackPins.containsKey(packMobilesamVitT), isTrue);
    expect(pin.toManifest().verifyKind, ModelPackVerifyKind.upstreamDigest);
    expect(pin.toManifest().payloadKind, 'torch-pth');
  });

  test('official mobilesam pin does not invent rnnoise, a new SCUNet id, SAM2/BiRefNet/LaMa pins, or a Studio grant', () {
    expect(officialStudioPackPins.containsKey('rnnoise@1.0.0'), isFalse);
    expect(
      officialStudioPackPins.containsKey(packScunetColorRealPsnr),
      isFalse,
    );
    expect(officialStudioPackPins.containsKey(packSam21HieraTiny), isFalse);
    expect(officialStudioPackPins.containsKey(packBirefnetGeneral), isFalse);
    expect(officialStudioPackPins.containsKey(packLamaBig), isFalse);
    expect(officialStudioPackPins.containsKey(packCosyvoice30p5b2512), isFalse);
    expect(officialStudioPackPins.containsKey(packOpenvoiceV2), isFalse);
    expect(officialMobilesamVitTPin.licenseEvidence.grantRef, isNull);
    expect(officialMobilesamVitTPin.licenseEvidence.status, 'unknown');
    expect(
      officialMobilesamVitTPin.payloadKind,
      isNot(anyOf('pickle', 'yaml-new', 'eval-script', 'onnx')),
    );
    expect(officialMobilesamVitTPin.filename, isNot(contains('MobileSAMv2')));
    expect(
      officialMobilesamVitTPin.payloadUrl.toString(),
      isNot(contains('huggingface.co')),
    );
  });
}
