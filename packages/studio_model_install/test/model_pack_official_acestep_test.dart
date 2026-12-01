import 'package:studio_model_install/studio_model_install.dart';
import 'package:test/test.dart';

const _rev = '19671f406d603126926c1b7e2adc169acbcade22';
const _catalog =
    '9be55a72fba19f6d1e9287aaf3ca8f2efa14da0a14a7ebab3c7dc9ea396f2d7a';
const _turboSha =
    '3f6e0797fad420a39bd33979eb6e840e30989e34a3794e843d23b60ec6e422d7';
const _lmSha =
    'f161689da73e5ecefa28ff780d51c2d92a00f056d021d7933c779ed5c6cd7db8';
const _licenseSha =
    '05a6bce42a62636d2cfb24139cc008b6b899754e244175814bb5dd2f4a485357';

void main() {
  test('official acestep-1.5 pin matches the recorded official snapshot', () {
    final pin = officialAcestep15Pin;
    expect(pin.packId, packAcestep15);
    expect(pin.packId, 'acestep-1.5@1.0.0');
    expect(pin.version, '1.0.0');
    expect(
      pin.payloadUrl.toString(),
      'https://huggingface.co/ACE-Step/Ace-Step1.5',
    );
    expect(pin.filename, 'Ace-Step1.5');
    expect(pin.sizeBytes, 10092102593);
    expect(pin.digestSha256, _catalog);
    expect(pin.payloadKind, 'official-snapshot');
    expect(pin.isSnapshot, isTrue);
    expect(pin.artifacts, hasLength(28));
    expect(officialSnapshotCatalogDigest(pin.artifacts), _catalog);
    expect(officialSnapshotSize(pin.artifacts), 10092102593);
    final turbo = pin.artifacts.firstWhere(
      (file) => file.relativePath == 'acestep-v15-turbo/model.safetensors',
    );
    expect(
      turbo.payloadUrl.toString(),
      'https://huggingface.co/ACE-Step/Ace-Step1.5/resolve/$_rev/'
      'acestep-v15-turbo/model.safetensors',
    );
    expect(turbo.sizeBytes, 4787825604);
    expect(turbo.digestSha256, _turboSha);
    expect(turbo.payloadKind, 'safetensors');
    final lm = pin.artifacts.firstWhere(
      (file) => file.relativePath == 'acestep-5Hz-lm-1.7B/model.safetensors',
    );
    expect(lm.sizeBytes, 3708521528);
    expect(lm.digestSha256, _lmSha);
    expect(lm.payloadKind, 'safetensors');
    expect(
      pin.artifacts.any(
        (file) =>
            file.relativePath == 'vae/diffusion_pytorch_model.safetensors',
      ),
      isTrue,
    );
    expect(
      pin.artifacts.any(
        (file) => file.relativePath == 'Qwen3-Embedding-0.6B/model.safetensors',
      ),
      isTrue,
    );
    expect(
      pin.artifacts.any(
        (file) => file.relativePath == 'acestep-v15-turbo/silence_latent.pt',
      ),
      isTrue,
    );
    expect(
      pin.artifacts.any((file) => file.relativePath.contains('xl-')),
      isFalse,
    );
    expect(
      pin.artifacts.any((file) => file.relativePath.contains('lm-0.6B')),
      isFalse,
    );
    expect(
      pin.artifacts.any((file) => file.relativePath.contains('lm-4B')),
      isFalse,
    );
    expect(pin.licenseEvidence.status, 'unknown');
    expect(pin.licenseEvidence.licenseId, 'mit');
    expect(pin.licenseEvidence.grantRef, isNull);
    expect(pin.licenseEvidence.termsSha256, _licenseSha);
    expect(
      pin.licenseEvidence.evidenceUrl,
      'https://raw.githubusercontent.com/ACE-Music/ACE-Step-1.5/'
      '910a4dd82aa663925451d0b161a32d21d92ac297/LICENSE',
    );
    expect(pin.sourceRevisionNote, contains(_rev));
    expect(pin.sourceRevisionNote, contains('turbo+LM'));
    expect(officialStudioPackPins[packAcestep15], same(pin));
    expect(officialStudioPackPins[packQwen317b], officialQwen317bPin);
    expect(
      officialStudioPackPins[packCosyvoice20p5b],
      officialCosyvoice20p5bPin,
    );
    expect(pin.toManifest().verifyKind, ModelPackVerifyKind.upstreamDigest);
    expect(pin.toManifest().payloadKind, 'official-snapshot');
  });

  test('official acestep pin does not invent an RNNoise pack id, a new SCUNet id, CosyVoice3, OpenVoiceV2, or a Studio grant', () {
    expect(officialStudioPackPins.containsKey('rnnoise@1.0.0'), isFalse);
    expect(
      officialStudioPackPins.containsKey(packScunetColorRealPsnr),
      isFalse,
    );
    expect(officialStudioPackPins.containsKey(packCosyvoice30p5b2512), isFalse);
    expect(officialStudioPackPins.containsKey(packOpenvoiceV2), isFalse);
    expect(officialAcestep15Pin.licenseEvidence.grantRef, isNull);
    expect(officialAcestep15Pin.licenseEvidence.status, 'unknown');
    expect(
      officialAcestep15Pin.payloadKind,
      isNot(anyOf('pickle', 'yaml-new', 'eval-script')),
    );
    for (final artifact in officialAcestep15Pin.artifacts) {
      expect(
        artifact.payloadKind,
        isNot(anyOf('pickle', 'yaml-new', 'eval-script')),
      );
    }
    expect(
      officialAcestep15Pin.sourceRevisionNote,
      isNot(contains('rnnoise@')),
    );
    expect(
      officialAcestep15Pin.sourceRevisionNote,
      contains('an RNNoise pack id'),
    );
  });
}
