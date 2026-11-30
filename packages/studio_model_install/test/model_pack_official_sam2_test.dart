import 'package:studio_model_install/studio_model_install.dart';
import 'package:test/test.dart';

void main() {
  test(
    'official sam2.1-hiera-tiny pin matches the recorded official artifact',
    () {
      final pin = officialSam21HieraTinyPin;
      expect(pin.packId, packSam21HieraTiny);
      expect(pin.packId, 'sam2.1-hiera-tiny@1.0.0');
      expect(pin.version, '1.0.0');
      expect(
        pin.payloadUrl.toString(),
        'https://dl.fbaipublicfiles.com/segment_anything_2/092824/sam2.1_hiera_tiny.pt',
      );
      expect(pin.filename, 'sam2.1_hiera_tiny.pt');
      expect(pin.sizeBytes, 156008466);
      expect(
        pin.digestSha256,
        '7402e0d864fa82708a20fbd15bc84245c2f26dff0eb43a4b5b93452deb34be69',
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
        'https://raw.githubusercontent.com/facebookresearch/sam2/'
        '2b90b9f5ceec907a1c18123530e92e794ad901a4/LICENSE',
      );
      expect(pin.sourceRevisionNote, contains('SAM 2.1'));
      expect(
        pin.sourceRevisionNote,
        contains('aa9b8722d0585b661ded4b3dff1bd103540554ae'),
      );
      expect(
        pin.sourceRevisionNote,
        contains('2b90b9f5ceec907a1c18123530e92e794ad901a4'),
      );
      expect(
        pin.sourceRevisionNote,
        contains('sam2_hiera_tiny.pt from 072824'),
      );
      expect(officialStudioPackPins[packSam21HieraTiny], same(pin));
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
      expect(
        officialStudioPackPins[packCosyvoice20p5b],
        officialCosyvoice20p5bPin,
      );
      expect(
        officialStudioPackPins[packMobilesamVitT],
        officialMobilesamVitTPin,
      );
      expect(officialStudioPackPins.containsKey(packSam21HieraTiny), isTrue);
      expect(officialStudioPackPins.containsKey(packMobilesamVitT), isTrue);
      expect(pin.toManifest().verifyKind, ModelPackVerifyKind.upstreamDigest);
      expect(pin.toManifest().payloadKind, 'torch-pth');
    },
  );

  test('official sam2.1 pin does not invent rnnoise, a new SCUNet id, BiRefNet/LaMa pins, SAM 2.0, or a Studio grant', () {
    expect(officialStudioPackPins.containsKey('rnnoise@1.0.0'), isFalse);
    expect(
      officialStudioPackPins.containsKey(packScunetColorRealPsnr),
      isFalse,
    );
    expect(officialStudioPackPins.containsKey(packBirefnetGeneral), isFalse);
    expect(officialStudioPackPins.containsKey(packLamaBig), isFalse);
    expect(officialStudioPackPins.containsKey(packCosyvoice30p5b2512), isFalse);
    expect(officialStudioPackPins.containsKey(packOpenvoiceV2), isFalse);
    expect(officialSam21HieraTinyPin.licenseEvidence.grantRef, isNull);
    expect(officialSam21HieraTinyPin.licenseEvidence.status, 'unknown');
    expect(
      officialSam21HieraTinyPin.payloadKind,
      isNot(anyOf('pickle', 'yaml-new', 'eval-script', 'onnx')),
    );
    expect(officialSam21HieraTinyPin.filename, isNot('sam2_hiera_tiny.pt'));
    expect(
      officialSam21HieraTinyPin.payloadUrl.toString(),
      isNot(contains('072824')),
    );
    expect(
      officialSam21HieraTinyPin.payloadUrl.toString(),
      isNot(contains('huggingface.co')),
    );
    expect(officialSam21HieraTinyPin.packId, isNot(contains('sam2.0')));
  });
}
