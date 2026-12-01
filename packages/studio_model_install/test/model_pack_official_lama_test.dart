import 'package:studio_model_install/studio_model_install.dart';
import 'package:test/test.dart';

void main() {
  test('official lama-big pin matches the recorded official artifact', () {
    final pin = officialLamaBigPin;
    expect(pin.packId, packLamaBig);
    expect(pin.packId, 'lama-big@1.0.0');
    expect(pin.version, '1.0.0');
    expect(
      pin.payloadUrl.toString(),
      'https://huggingface.co/smartywu/big-lama/resolve/05cb2be7f8dbe6ca7c6e78f4fc827a4b2baaa4a9/big-lama.zip',
    );
    expect(pin.filename, 'big-lama.zip');
    expect(pin.sizeBytes, 381428720);
    expect(
      pin.digestSha256,
      'f1b358ca24093b93a106183b98a3dea6e8ed09f3b43ea7251eb2c81e7b4575f6',
    );
    expect(pin.payloadKind, 'zip');
    expect(pin.isSnapshot, isFalse);
    expect(pin.licenseEvidence.status, 'unknown');
    expect(pin.licenseEvidence.licenseId, 'apache-2.0');
    expect(pin.licenseEvidence.grantRef, isNull);
    expect(
      pin.licenseEvidence.termsSha256,
      '4ceeeac5a802e86c413c22b16cce8e9a22027b0250c97e6f8ac97c14cf0542c0',
    );
    expect(
      pin.licenseEvidence.evidenceUrl,
      'https://raw.githubusercontent.com/advimman/lama/'
      '786f5936b27fb3dacd2b1ad799e4de968ea697e7/LICENSE',
    );
    expect(
      pin.sourceRevisionNote,
      contains('786f5936b27fb3dacd2b1ad799e4de968ea697e7'),
    );
    expect(
      pin.sourceRevisionNote,
      contains('05cb2be7f8dbe6ca7c6e78f4fc827a4b2baaa4a9'),
    );
    expect(
      pin.sourceRevisionNote,
      contains('d4239d84c0e1040aabf7a95e3dc85cf728dfc9f4'),
    );
    expect(pin.sourceRevisionNote, contains('best.ckpt'));
    expect(
      pin.sourceRevisionNote,
      contains('does not rename best.ckpt to last.ckpt'),
    );
    expect(officialStudioPackPins[packLamaBig], same(pin));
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
    expect(officialStudioPackPins[packMobilesamVitT], officialMobilesamVitTPin);
    expect(
      officialStudioPackPins[packSam21HieraTiny],
      officialSam21HieraTinyPin,
    );
    expect(
      officialStudioPackPins[packBirefnetGeneral],
      officialBirefnetGeneralPin,
    );
    expect(officialStudioPackPins.containsKey(packLamaBig), isTrue);
    expect(officialStudioPackPins.containsKey(packBirefnetGeneral), isTrue);
    expect(pin.toManifest().verifyKind, ModelPackVerifyKind.upstreamDigest);
    expect(pin.toManifest().payloadKind, 'zip');
  });

  test('official lama pin does not invent rnnoise, a new SCUNet id, or a Studio grant', () {
    expect(officialStudioPackPins.containsKey('rnnoise@1.0.0'), isFalse);
    expect(
      officialStudioPackPins.containsKey(packScunetColorRealPsnr),
      isFalse,
    );
    expect(officialStudioPackPins.containsKey(packCosyvoice30p5b2512), isFalse);
    expect(officialStudioPackPins.containsKey(packOpenvoiceV2), isFalse);
    expect(officialLamaBigPin.licenseEvidence.grantRef, isNull);
    expect(officialLamaBigPin.licenseEvidence.status, 'unknown');
    expect(
      officialLamaBigPin.payloadKind,
      isNot(anyOf('pickle', 'yaml-new', 'eval-script')),
    );
    expect(officialLamaBigPin.filename, isNot(contains('regular')));
    expect(
      officialLamaBigPin.payloadUrl.toString(),
      isNot(contains('lama-cleaner')),
    );
    expect(
      officialLamaBigPin.payloadUrl.toString(),
      isNot(contains('CoreMLaMa')),
    );
    expect(officialLamaBigPin.packId, 'lama-big@1.0.0');
  });
}
