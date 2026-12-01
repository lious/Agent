import 'package:studio_model_install/studio_model_install.dart';
import 'package:test/test.dart';

void main() {
  test('official qwen3-1.7b pin matches the recorded official artifact', () {
    final pin = officialQwen317bPin;
    expect(pin.packId, packQwen317b);
    expect(pin.packId, 'qwen3-1.7b@1.0.0');
    expect(pin.version, '1.0.0');
    expect(
      pin.payloadUrl.toString(),
      'https://huggingface.co/Qwen/Qwen3-1.7B-GGUF/resolve/90862c4b9d2787eaed51d12237eafdfe7c5f6077/Qwen3-1.7B-Q8_0.gguf',
    );
    expect(pin.filename, 'Qwen3-1.7B-Q8_0.gguf');
    expect(pin.sizeBytes, 1834426016);
    expect(
      pin.digestSha256,
      '061b54daade076b5d3362dac252678d17da8c68f07560be70818cace6590cb1a',
    );
    expect(pin.payloadKind, 'gguf');
    expect(pin.isSnapshot, isFalse);
    expect(pin.licenseEvidence.status, 'unknown');
    expect(pin.licenseEvidence.licenseId, 'apache-2.0');
    expect(pin.licenseEvidence.grantRef, isNull);
    expect(
      pin.licenseEvidence.termsSha256,
      '5de36594c10839788a8c589443a8ef9d8b8d17c65a1b5807206ae037fc36c6bd',
    );
    expect(
      pin.licenseEvidence.evidenceUrl,
      'https://huggingface.co/Qwen/Qwen3-1.7B-GGUF/resolve/'
      '90862c4b9d2787eaed51d12237eafdfe7c5f6077/LICENSE',
    );
    expect(
      pin.sourceRevisionNote,
      contains('90862c4b9d2787eaed51d12237eafdfe7c5f6077'),
    );
    expect(pin.sourceRevisionNote, contains('Q8_0'));
    expect(pin.sourceRevisionNote, contains('not a third-party'));
    expect(officialStudioPackPins.containsKey(packQwen317b), isTrue);
    expect(officialStudioPackPins[packQwen317b], same(pin));
  });

  test('official qwen pin keeps earlier packs and does not invent rnnoise, a new SCUNet id, or a Studio grant', () {
    expect(officialStudioPackPins.containsKey(packWhisperBase), isTrue);
    expect(officialStudioPackPins.containsKey(packDemucsHtdemucs), isTrue);
    expect(officialStudioPackPins.containsKey(packRealesrganX4plus), isTrue);
    expect(officialStudioPackPins.containsKey(packKokoro82m), isTrue);
    expect(officialStudioPackPins.containsKey(packCosyvoice20p5b), isTrue);
    expect(officialStudioPackPins.containsKey(packMobilesamVitT), isTrue);
    expect(officialStudioPackPins.containsKey(packSam21HieraTiny), isTrue);
    expect(officialStudioPackPins.containsKey(packBirefnetGeneral), isTrue);
    expect(officialStudioPackPins.containsKey(packLamaBig), isTrue);
    expect(officialStudioPackPins.containsKey('rnnoise@1.0.0'), isFalse);
    expect(
      officialStudioPackPins.containsKey(packScunetColorRealPsnr),
      isFalse,
    );
    expect(officialStudioPackPins.containsKey(packCosyvoice30p5b2512), isFalse);
    expect(officialStudioPackPins.containsKey(packOpenvoiceV2), isFalse);
    expect(
      officialStudioPackPins.containsKey('qwen2.5-3b-instruct-q4km@1.0.0'),
      isFalse,
    );
    expect(
      officialStudioPackPins.containsKey('qwen3-4b-instruct-q4km@1.0.0'),
      isFalse,
    );
    expect(officialQwen317bPin.licenseEvidence.grantRef, isNull);
    expect(
      officialQwen317bPin.payloadKind,
      isNot(anyOf('pickle', 'eval-script')),
    );
    expect(officialQwen317bPin.filename, isNot(contains('Q4_K_M')));
    expect(
      officialQwen317bPin.payloadUrl.toString(),
      isNot(contains('bartowski')),
    );
  });
}
