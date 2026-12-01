import 'package:studio_model_install/studio_model_install.dart';
import 'package:test/test.dart';

const _rev3b = '8f24312f187763b9854adeec87e437e2b03bbff1';
const _revVae = '152733a19ad43aa67e367f9b5503ef8075bb5126';
const _catalog =
    '4c1cca66e69fdfc3869607fab55644ab38b642f91e7e273eac65b6e5361918c0';
const _modelSha =
    '1d55c42c1a9875c34f5d736e15078449992b044e807ce2a138e6cf289a1e59e9';
const _vaeSha =
    '807ce9d5149fa27c5ad3e6582058469852e908f6c5acc8c8aa338e7ab7751346';
const _licenseSha =
    '060985741d20e70613b4c189c7de106cabd3fb2109fbbfb6d705c9d619417dd0';

void main() {
  test('official yue2-3b pin matches the recorded official snapshot', () {
    final pin = officialYue23bPin;
    expect(pin.packId, packYue23b);
    expect(pin.packId, 'yue2-3b@1.0.0');
    expect(pin.version, '1.0.0');
    expect(pin.payloadUrl.toString(), 'https://huggingface.co/m-a-p/YuE2-3B');
    expect(pin.filename, 'YuE2-3B');
    expect(pin.sizeBytes, 7827121998);
    expect(pin.digestSha256, _catalog);
    expect(pin.payloadKind, 'official-snapshot');
    expect(pin.isSnapshot, isTrue);
    expect(pin.artifacts, hasLength(43));
    expect(officialSnapshotCatalogDigest(pin.artifacts), _catalog);
    expect(officialSnapshotSize(pin.artifacts), 7827121998);
    final model = pin.artifacts.firstWhere(
      (file) => file.relativePath == 'YuE2-3B/model.safetensors',
    );
    expect(
      model.payloadUrl.toString(),
      'https://huggingface.co/m-a-p/YuE2-3B/resolve/$_rev3b/model.safetensors',
    );
    expect(model.sizeBytes, 7261441640);
    expect(model.digestSha256, _modelSha);
    expect(model.payloadKind, 'safetensors');
    final vae = pin.artifacts.firstWhere(
      (file) => file.relativePath == 'YuE2-Vae/model.safetensors',
    );
    expect(
      vae.payloadUrl.toString(),
      'https://huggingface.co/m-a-p/YuE2-Vae/resolve/$_revVae/model.safetensors',
    );
    expect(vae.sizeBytes, 530512720);
    expect(vae.digestSha256, _vaeSha);
    expect(vae.payloadKind, 'safetensors');
    expect(
      pin.artifacts.any((file) => file.relativePath == 'YuE2-3B/LICENSE'),
      isTrue,
    );
    expect(
      pin.artifacts.any((file) => file.relativePath == 'YuE2-Vae/LICENSE'),
      isTrue,
    );
    expect(
      pin.artifacts.any((file) => file.relativePath == 'YuE2-3B/qwen.tiktoken'),
      isTrue,
    );
    expect(
      pin.artifacts.any(
        (file) => file.relativePath.contains('YuE2-Vae-legacy'),
      ),
      isFalse,
    );
    expect(
      pin.artifacts.any((file) => file.relativePath.contains('SheetSage')),
      isFalse,
    );
    expect(
      pin.artifacts.any((file) => file.relativePath.contains('MERT')),
      isFalse,
    );
    expect(pin.licenseEvidence.status, 'unknown');
    expect(pin.licenseEvidence.licenseId, 'cc-by-nc-4.0');
    expect(pin.licenseEvidence.grantRef, isNull);
    expect(pin.licenseEvidence.termsSha256, _licenseSha);
    expect(
      pin.licenseEvidence.evidenceUrl,
      'https://huggingface.co/m-a-p/YuE2-3B/resolve/$_rev3b/LICENSE',
    );
    expect(pin.sourceRevisionNote, contains(_rev3b));
    expect(pin.sourceRevisionNote, contains(_revVae));
    expect(pin.sourceRevisionNote, contains(_catalog));
    expect(pin.sourceRevisionNote, contains('GatedRepo'));
    expect(officialStudioPackPins[packYue23b], same(pin));
    expect(officialStudioPackPins[packAcestep15], officialAcestep15Pin);
    expect(pin.toManifest().verifyKind, ModelPackVerifyKind.upstreamDigest);
    expect(pin.toManifest().payloadKind, 'official-snapshot');
  });

  test('official yue2 pin does not invent an RNNoise pack id, a new SCUNet id, CosyVoice3, OpenVoiceV2, or a Studio grant', () {
    expect(officialStudioPackPins.containsKey('rnnoise@1.0.0'), isFalse);
    expect(
      officialStudioPackPins.containsKey(packScunetColorRealPsnr),
      isFalse,
    );
    expect(officialStudioPackPins.containsKey(packCosyvoice30p5b2512), isFalse);
    expect(officialStudioPackPins.containsKey(packOpenvoiceV2), isFalse);
    expect(officialYue23bPin.licenseEvidence.grantRef, isNull);
    expect(officialYue23bPin.licenseEvidence.status, 'unknown');
    expect(
      officialYue23bPin.payloadKind,
      isNot(anyOf('pickle', 'yaml-new', 'eval-script')),
    );
    for (final artifact in officialYue23bPin.artifacts) {
      expect(
        artifact.payloadKind,
        isNot(anyOf('pickle', 'yaml-new', 'eval-script')),
      );
    }
    expect(
      officialYue23bPin.sourceRevisionNote,
      isNot(contains('rnnoise@')),
    );
    expect(
      officialYue23bPin.sourceRevisionNote,
      contains('an RNNoise pack id'),
    );
  });
}
