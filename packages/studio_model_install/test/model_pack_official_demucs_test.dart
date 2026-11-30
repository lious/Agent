import 'package:studio_model_install/studio_model_install.dart';
import 'package:test/test.dart';

void main() {
  test('official demucs-htdemucs pin matches the recorded upstream artifact', () {
    final pin = officialDemucsHtdemucsPin;
    expect(pin.packId, packDemucsHtdemucs);
    expect(pin.packId, 'demucs-htdemucs@1.0.0');
    expect(pin.version, '1.0.0');
    expect(
      pin.payloadUrl.toString(),
      'https://dl.fbaipublicfiles.com/demucs/hybrid_transformer/955717e8-8726e21a.th',
    );
    expect(pin.filename, '955717e8-8726e21a.th');
    expect(pin.sizeBytes, 84141911);
    expect(
      pin.digestSha256,
      '8726e21a993978c7ba086d3872e7608d7d5bfca646ca4aca459ffda844faa8b4',
    );
    expect(pin.digestSha256.substring(0, 8), '8726e21a');
    expect(pin.payloadKind, 'torch-th');
    expect(pin.licenseEvidence.status, 'unknown');
    expect(pin.licenseEvidence.licenseId, 'mit');
    expect(pin.licenseEvidence.grantRef, isNull);
    expect(
      pin.licenseEvidence.termsSha256,
      'cf9b17822d1fcd4ff32ccbe14183386fb3adf6f2ff92dc184130823f7fc28173',
    );
    expect(
      pin.licenseEvidence.evidenceUrl,
      'https://raw.githubusercontent.com/facebookresearch/demucs/v4.0.1/LICENSE',
    );
    expect(pin.sourceRevisionNote, contains('v4.0.1'));
    expect(
      pin.sourceRevisionNote,
      contains('ef66d254cd6d558e207eeff2c4b8d053db2e77dd'),
    );
    expect(pin.sourceRevisionNote, contains('not htdemucs_ft'));
    expect(officialStudioPackPins[packDemucsHtdemucs], same(pin));
    expect(officialStudioPackPins[packWhisperBase], officialWhisperBasePin);
    expect(officialStudioPackPins.containsKey(packDemucsHtdemucs), isTrue);
    expect(pin.toManifest().verifyKind, ModelPackVerifyKind.upstreamDigest);
    expect(pin.toManifest().payloadKind, 'torch-th');
  });

  test('official demucs pin does not invent rnnoise or a Studio grant', () {
    expect(officialStudioPackPins.containsKey('rnnoise@1.0.0'), isFalse);
    expect(officialDemucsHtdemucsPin.licenseEvidence.grantRef, isNull);
    expect(officialDemucsHtdemucsPin.licenseEvidence.status, 'unknown');
    expect(
      officialDemucsHtdemucsPin.payloadKind,
      isNot(anyOf('pickle', 'yaml-new', 'eval-script')),
    );
  });
}
