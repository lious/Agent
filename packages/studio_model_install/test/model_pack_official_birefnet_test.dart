import 'package:studio_model_install/studio_model_install.dart';
import 'package:test/test.dart';

void main() {
  test(
    'official birefnet-general pin matches the recorded official artifact',
    () {
      final pin = officialBirefnetGeneralPin;
      expect(pin.packId, packBirefnetGeneral);
      expect(pin.packId, 'birefnet-general@1.0.0');
      expect(pin.version, '1.0.0');
      expect(
        pin.payloadUrl.toString(),
        'https://huggingface.co/ZhengPeng7/BiRefNet/resolve/6a62b7dcfa18a3829087877fb16c8006831e4220/model.safetensors',
      );
      expect(pin.filename, 'model.safetensors');
      expect(pin.sizeBytes, 444473596);
      expect(
        pin.digestSha256,
        '9ab37426bf4de0567af6b5d21b16151357149139362e6e8992021b8ce356a154',
      );
      expect(pin.payloadKind, 'safetensors');
      expect(pin.isSnapshot, isFalse);
      expect(pin.licenseEvidence.status, 'unknown');
      expect(pin.licenseEvidence.licenseId, 'mit');
      expect(pin.licenseEvidence.grantRef, isNull);
      expect(
        pin.licenseEvidence.termsSha256,
        '92a7089e0915fc32bc40067560b398f1e6a7a5958abd7d04eda393629a5acefb',
      );
      expect(
        pin.licenseEvidence.evidenceUrl,
        'https://raw.githubusercontent.com/ZhengPeng7/BiRefNet/'
        '847fd9c325820b8b1649306d9f5afe0daf937f39/LICENSE',
      );
      expect(
        pin.sourceRevisionNote,
        contains('6a62b7dcfa18a3829087877fb16c8006831e4220'),
      );
      expect(
        pin.sourceRevisionNote,
        contains('e2bf8e4460fc8fa32bba5ea4d94b3233d367b0e4'),
      );
      expect(
        pin.sourceRevisionNote,
        contains('847fd9c325820b8b1649306d9f5afe0daf937f39'),
      );
      expect(pin.sourceRevisionNote, contains('model.safetensors'));
      expect(pin.sourceRevisionNote, contains('not BiRefNet_HR'));
      expect(
        pin.sourceRevisionNote,
        contains('trust_remote_code is not this pack'),
      );
      expect(officialStudioPackPins[packBirefnetGeneral], same(pin));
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
      expect(
        officialStudioPackPins[packSam21HieraTiny],
        officialSam21HieraTinyPin,
      );
      expect(officialStudioPackPins.containsKey(packBirefnetGeneral), isTrue);
      expect(officialStudioPackPins.containsKey(packSam21HieraTiny), isTrue);
      expect(pin.toManifest().verifyKind, ModelPackVerifyKind.upstreamDigest);
      expect(pin.toManifest().payloadKind, 'safetensors');
    },
  );

  test('official birefnet pin does not invent rnnoise, a new SCUNet id, LaMa pins, or a Studio grant', () {
    expect(officialStudioPackPins.containsKey('rnnoise@1.0.0'), isFalse);
    expect(
      officialStudioPackPins.containsKey(packScunetColorRealPsnr),
      isFalse,
    );
    expect(officialStudioPackPins.containsKey(packLamaBig), isFalse);
    expect(officialStudioPackPins.containsKey(packCosyvoice30p5b2512), isFalse);
    expect(officialStudioPackPins.containsKey(packOpenvoiceV2), isFalse);
    expect(officialBirefnetGeneralPin.licenseEvidence.grantRef, isNull);
    expect(officialBirefnetGeneralPin.licenseEvidence.status, 'unknown');
    expect(
      officialBirefnetGeneralPin.payloadKind,
      isNot(anyOf('pickle', 'yaml-new', 'eval-script')),
    );
    expect(officialBirefnetGeneralPin.filename, isNot(contains('lite')));
    expect(officialBirefnetGeneralPin.filename, isNot(contains('HR')));
    expect(
      officialBirefnetGeneralPin.payloadUrl.toString(),
      isNot(contains('BiRefNet_lite')),
    );
    expect(
      officialBirefnetGeneralPin.payloadUrl.toString(),
      isNot(contains('BiRefNet_HR')),
    );
    expect(
      officialBirefnetGeneralPin.payloadUrl.toString(),
      isNot(contains('RMBG')),
    );
    expect(
      officialBirefnetGeneralPin.payloadUrl.toString(),
      isNot(contains('Acly')),
    );
    expect(officialBirefnetGeneralPin.packId, 'birefnet-general@1.0.0');
  });
}
