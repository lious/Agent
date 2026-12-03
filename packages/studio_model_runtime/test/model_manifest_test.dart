import 'dart:convert';

import 'package:studio_model_runtime/studio_model_runtime.dart';
import 'package:test/test.dart';

import 'fixtures.dart';

void main() {
  group('ModelManifest validation', () {
    test('accepts a well-formed variant list', () {
      final manifest = ModelManifest(
        variants: [
          testVariant(id: 'a', sha256: shaA),
          testVariant(id: 'b', sha256: shaB, license: 'Apache-2.0'),
        ],
      );
      expect(manifest.validate(), isEmpty);
      expect(manifest.isValid, isTrue);
    });

    test('rejects a missing SHA-256 digest', () {
      final issues = ModelManifest(
        variants: [testVariant(sha256: '')],
      ).validate();
      expect(issues.map((issue) => issue.code), contains('MISSING_SHA256'));
      expect(issues.single.path, '/variants/0/sha256');
      expect(issues.single.messageZh, contains('SHA-256'));
      expect(issues.single.messageEn, contains('SHA-256'));
    });

    test('rejects an uppercase or short SHA-256 digest', () {
      final uppercase = ModelManifest(
        variants: [
          testVariant(
            sha256:
                'AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA',
          ),
        ],
      ).validate();
      expect(uppercase.map((issue) => issue.code), contains('INVALID_SHA256'));

      final short = ModelManifest(
        variants: [testVariant(sha256: 'abcd')],
      ).validate();
      expect(short.map((issue) => issue.code), contains('INVALID_SHA256'));
    });

    test('rejects a missing or blank license', () {
      final missing = ModelManifest(
        variants: [testVariant(license: '')],
      ).validate();
      expect(missing.map((issue) => issue.code), contains('MISSING_LICENSE'));

      final blank = ModelManifest(
        variants: [testVariant(license: '   ')],
      ).validate();
      expect(blank.map((issue) => issue.code), contains('MISSING_LICENSE'));
    });

    test('rejects an unknown license instead of laundering it', () {
      final issues = ModelManifest(
        variants: [testVariant(license: 'Proprietary-Internal')],
      ).validate();
      expect(issues.map((issue) => issue.code), contains('UNKNOWN_LICENSE'));
      expect(issues.single.messageZh, contains('Proprietary-Internal'));
    });

    test('rejects a non-positive size', () {
      final issues = ModelManifest(
        variants: [testVariant(sizeBytes: 0)],
      ).validate();
      expect(issues.map((issue) => issue.code), contains('INVALID_SIZE'));
    });

    test('rejects non-positive memory and disk thresholds', () {
      final memory = ModelManifest(
        variants: [testVariant(minMemoryMb: 0)],
      ).validate();
      expect(memory.map((issue) => issue.code), contains('INVALID_MEMORY'));

      final disk = ModelManifest(
        variants: [testVariant(minDiskMb: -4)],
      ).validate();
      expect(disk.map((issue) => issue.code), contains('INVALID_DISK'));
    });

    test('rejects duplicate model ids', () {
      final issues = ModelManifest(
        variants: [
          testVariant(id: 'same', sha256: shaA),
          testVariant(id: 'same', sha256: shaB, displayName: 'Other'),
        ],
      ).validate();
      expect(issues.map((issue) => issue.code), contains('DUPLICATE_MODEL_ID'));
      expect(issues.single.path, '/variants/1/id');
    });

    test('rejects empty platform or backend lists', () {
      final platforms = ModelManifest(
        variants: [testVariant(platforms: const [])],
      ).validate();
      expect(platforms.map((issue) => issue.code), contains('EMPTY_PLATFORMS'));

      final backends = ModelManifest(
        variants: [testVariant(backends: const [])],
      ).validate();
      expect(backends.map((issue) => issue.code), contains('EMPTY_BACKENDS'));
    });

    test('rejects a manifest that claims to include weights', () {
      final issues = ModelManifest(
        variants: [testVariant()],
        includesWeights: true,
      ).validate();
      expect(issues.map((issue) => issue.code), contains('WEIGHTS_FORBIDDEN'));
    });

    test('validateOrThrow raises a structured exception', () {
      final manifest = ModelManifest(variants: [testVariant(sha256: '')]);
      expect(
        manifest.validateOrThrow,
        throwsA(
          isA<ManifestValidationException>().having(
            (error) => error.issues.first.code,
            'code',
            'MISSING_SHA256',
          ),
        ),
      );
    });
  });

  group('canonical JSON round-trip', () {
    test('is deterministic and lossless', () {
      final manifest = ModelManifest(
        schemaVersion: 1,
        generatedAt: '2026-12-03T16:00:00+08:00',
        notes: 'round-trip fixture',
        variants: [
          testVariant(
            id: 'zeta',
            sha256: shaA,
            platforms: const [StudioPlatform.web, StudioPlatform.linux],
            backends: const [ModelBackend.wasm, ModelBackend.cpuInt8],
          ),
          testVariant(
            id: 'alpha',
            sha256: shaB,
            license: 'Apache-2.0',
            qualityTier: ModelQualityTier.small,
            quantization: ModelQuantization.fp16,
          ),
        ],
      );
      final first = manifest.toCanonicalJson();
      final second = ModelManifest.parse(first).toCanonicalJson();
      expect(second, first);
      expect(ModelManifest.parse(first), manifest);

      // Key insertion order must not change the canonical bytes.
      final decoded = jsonDecode(first) as Map<String, Object?>;
      final shuffled = {
        'variants': decoded['variants'],
        'notes': decoded['notes'],
        'schemaVersion': decoded['schemaVersion'],
        'includesWeights': decoded['includesWeights'],
        'generatedAt': decoded['generatedAt'],
      };
      expect(canonicalJson(shuffled), first);
    });

    test('sorts variants and enum lists for stability', () {
      final manifest = ModelManifest(
        variants: [
          testVariant(
            id: 'm-b',
            sha256: shaB,
            platforms: const [StudioPlatform.web, StudioPlatform.android],
            backends: const [ModelBackend.wasm, ModelBackend.nnapi],
          ),
          testVariant(id: 'm-a', sha256: shaA),
        ],
      );
      expect(manifest.variants.map((variant) => variant.id), ['m-a', 'm-b']);
      expect(
        manifest.variants[1].supportedPlatforms,
        [StudioPlatform.android, StudioPlatform.web],
      );
      final json = manifest.toCanonicalJson();
      expect(json, contains('"id": "m-a"'));
      expect(json.indexOf('"id": "m-a"'), lessThan(json.indexOf('"id": "m-b"')));
    });
  });
}
