import 'package:studio_model_runtime/studio_model_runtime.dart';
import 'package:test/test.dart';

import 'fixtures.dart';

void main() {
  final catalog = ModelCatalog.official();

  test('official catalog is valid metadata and bundles no weights', () {
    expect(officialModelManifest.includesWeights, isFalse);
    expect(officialModelManifest.validate(), isEmpty);
    expect(catalog.variants, hasLength(8));
    expect(
      catalog.variants.map((variant) => variant.id).toList(),
      [
        'birefnet-portrait',
        'sam2.1-hiera-tiny',
        'whisper-base-fp16',
        'whisper-base-int8',
        'whisper-small-fp16',
        'whisper-small-int8',
        'whisper-tiny.en-fp16',
        'whisper-tiny.en-int8',
      ],
    );
  });

  test('official ASR catalog covers tiny.en, base and small at int8 and fp16', () {
    final asr = catalog.byTask(ModelTaskKind.asr);
    expect(asr, hasLength(6));
    expect(
      {
        for (final variant in asr) '${variant.qualityTier.name}:${variant.quantization.name}',
      },
      {
        'tiny:fp16',
        'tiny:int8',
        'base:fp16',
        'base:int8',
        'small:fp16',
        'small:int8',
      },
    );
    for (final variant in asr) {
      expect(variant.family, 'whisper');
      expect(variant.license, 'MIT');
      expect(sha256LowerHex.hasMatch(variant.sha256), isTrue);
      expect(variant.notes, contains('Catalog metadata only'));
    }

    expect(
      catalog.byId('whisper-tiny.en-fp16')!.sha256,
      '921e4cf8686fdd993dcd081a5da5b6c365bfde1162e72b08d75ac75289920b1f',
    );
    expect(catalog.byId('whisper-tiny.en-fp16')!.sizeBytes, 77704715);
    expect(
      catalog.byId('whisper-base-fp16')!.sha256,
      '60ed5bc3dd14eea856493d334349b405782ddcaf0028d4b5df4088345fba2efe',
    );
    expect(catalog.byId('whisper-base-fp16')!.sizeBytes, 147951465);
    expect(
      catalog.byId('whisper-small-fp16')!.sha256,
      '1be3a9b2063867b937e64e2ec7483364a79917e157fa98c5d94b5c1fffea987b',
    );
    expect(catalog.byId('whisper-small-fp16')!.sizeBytes, 487601967);
  });

  test('official vision tracking and portrait matting variants are present', () {
    final tracking = catalog.byId('sam2.1-hiera-tiny')!;
    expect(tracking.taskKind, ModelTaskKind.visionTracking);
    expect(tracking.license, 'Apache-2.0');
    expect(
      tracking.sha256,
      '7402e0d864fa82708a20fbd15bc84245c2f26dff0eb43a4b5b93452deb34be69',
    );
    expect(tracking.sizeBytes, 156008466);

    final matting = catalog.byId('birefnet-portrait')!;
    expect(matting.taskKind, ModelTaskKind.portraitMatting);
    expect(matting.license, 'MIT');
    expect(
      matting.sha256,
      '4a4eb3a5469b75f0cccaec6772c22fc30e6c12ed429c2c0ba71b43e3d8d97182',
    );
    expect(matting.sizeBytes, 884878856);
    expect(matting.notes, contains('not the general BiRefNet'));
  });

  test('looks up variants by platform and task', () {
    final webAsr = catalog.forPlatform(
      StudioPlatform.web,
      taskKind: ModelTaskKind.asr,
    );
    expect(webAsr, hasLength(6));
    expect(catalog.byId('missing'), isNull);
  });

  test('official canonical JSON round-trips losslessly', () {
    final json = officialModelManifest.toCanonicalJson();
    final parsed = ModelManifest.parseStrict(json);
    expect(parsed, officialModelManifest);
    expect(parsed.toCanonicalJson(), json);
  });

  test('mergeFromJson accepts a new valid variant and identical repeats', () {
    final extra = ModelManifest(
      variants: [
        testVariant(id: 'extra-asr', sha256: shaC),
        catalog.byId('whisper-base-fp16')!,
      ],
    );
    final merged = catalog.mergeFromJson(extra.toCanonicalJson());
    expect(merged.isValid, isTrue);
    expect(merged.manifest!.byId('extra-asr'), isNotNull);
    expect(merged.manifest!.byId('whisper-base-fp16'), isNotNull);
    expect(catalog.byId('extra-asr'), isNull, reason: 'source catalog is unchanged');
  });

  test('mergeFromJson rejects a conflicting id and an invalid document', () {
    final conflict = ModelManifest(
      variants: [
        testVariant(
          id: 'whisper-base-fp16',
          sha256: shaD,
          displayName: 'Impostor',
        ),
      ],
    );
    final conflicted = catalog.mergeFromJson(conflict.toCanonicalJson());
    expect(conflicted.isValid, isFalse);
    expect(
      conflicted.issues.map((issue) => issue.code),
      contains('CONFLICTING_MODEL_ID'),
    );

    final invalid = catalog.mergeFromJson(
      ModelManifest(variants: [testVariant(sha256: '')]).toCanonicalJson(),
    );
    expect(invalid.issues.map((issue) => issue.code), contains('MISSING_SHA256'));
  });
}
