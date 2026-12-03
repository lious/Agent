/// Built-in official variant catalog (metadata only, no weights).
/// Web-safe: this library does not import the dart IO library.
library;

import 'enums.dart';
import 'model_manifest.dart';
import 'model_variant.dart';

/// Timestamp of this catalog snapshot (Asia/Shanghai).
const String officialCatalogGeneratedAt = '2026-12-03T16:00:00+08:00';

const String _catalogNotes =
    'Metadata-only official catalog for Increment 7.03. '
    'No model weight bytes are bundled. SHA-256 digests are official '
    'upstream LFS pointer oids (or already-pinned official Studio pack '
    'digests) and are recorded so a later installer can verify a '
    'separately fetched file. Declared platform/backend matrices are '
    'routing intent, not a claim that a converted runtime or official '
    'weight file is shipped in this package.';

/// Declared routing backends for official catalog variants.
const List<ModelBackend> officialRoutingBackends = [
  ModelBackend.coremlMetal,
  ModelBackend.cpuInt8,
  ModelBackend.cuda,
  ModelBackend.directml,
  ModelBackend.nnapi,
  ModelBackend.vulkan,
  ModelBackend.wasm,
  ModelBackend.webGpu,
];

/// All six Studio client platforms.
const List<StudioPlatform> officialRoutingPlatforms = [
  StudioPlatform.android,
  StudioPlatform.ios,
  StudioPlatform.linux,
  StudioPlatform.macos,
  StudioPlatform.web,
  StudioPlatform.windows,
];

int _ceilMib(int sizeBytes) => (sizeBytes + (1024 * 1024) - 1) ~/ (1024 * 1024);

ModelVariantSpec _whisper({
  required String id,
  required String displayName,
  required String qualityName,
  required ModelQualityTier qualityTier,
  required ModelQuantization quantization,
  required int sizeBytes,
  required String sha256,
  required String filename,
  required int minMemoryMb,
}) {
  return ModelVariantSpec(
    id: id,
    family: 'whisper',
    displayName: displayName,
    taskKind: ModelTaskKind.asr,
    supportedPlatforms: officialRoutingPlatforms,
    supportedBackends: officialRoutingBackends,
    quantization: quantization,
    qualityTier: qualityTier,
    sizeBytes: sizeBytes,
    sha256: sha256,
    license: 'MIT',
    minMemoryMb: minMemoryMb,
    minDiskMb: _ceilMib(sizeBytes),
    sourceUrl:
        'https://huggingface.co/ggerganov/whisper.cpp/resolve/main/$filename',
    notes:
        'Official ggerganov/whisper.cpp pre-converted ggml of OpenAI '
        'Whisper $qualityName. SHA-256 and size come from the official '
        'Hugging Face LFS pointer for $filename, observed 2026-12-03 '
        '(Asia/Shanghai). Code and weights are MIT. Catalog metadata '
        'only; this package does not bundle the weight file. Declared '
        'backends are a routing matrix, not a shipped converted runtime.',
  );
}

/// Official whisper.cpp `ggml-tiny.en.bin` (F16).
final ModelVariantSpec officialWhisperTinyEnFp16 = _whisper(
  id: 'whisper-tiny.en-fp16',
  displayName: 'Whisper tiny.en (fp16)',
  qualityName: 'tiny.en',
  qualityTier: ModelQualityTier.tiny,
  quantization: ModelQuantization.fp16,
  sizeBytes: 77704715,
  sha256: '921e4cf8686fdd993dcd081a5da5b6c365bfde1162e72b08d75ac75289920b1f',
  filename: 'ggml-tiny.en.bin',
  minMemoryMb: 384,
);

/// Official whisper.cpp `ggml-tiny.en-q8_0.bin` (Q8_0, declared as int8).
final ModelVariantSpec officialWhisperTinyEnInt8 = _whisper(
  id: 'whisper-tiny.en-int8',
  displayName: 'Whisper tiny.en (int8 / q8_0)',
  qualityName: 'tiny.en q8_0',
  qualityTier: ModelQualityTier.tiny,
  quantization: ModelQuantization.int8,
  sizeBytes: 43550795,
  sha256: '5bc2b3860aa151a4c6e7bb095e1fcce7cf12c7b020ca08dcec0c6d018bb7dd94',
  filename: 'ggml-tiny.en-q8_0.bin',
  minMemoryMb: 256,
);

/// Official whisper.cpp multilingual `ggml-base.bin` (F16).
/// Digest matches the already-pinned Studio official whisper-base pack.
final ModelVariantSpec officialWhisperBaseFp16 = _whisper(
  id: 'whisper-base-fp16',
  displayName: 'Whisper base (fp16)',
  qualityName: 'base (multilingual, not base.en)',
  qualityTier: ModelQualityTier.base,
  quantization: ModelQuantization.fp16,
  sizeBytes: 147951465,
  sha256: '60ed5bc3dd14eea856493d334349b405782ddcaf0028d4b5df4088345fba2efe',
  filename: 'ggml-base.bin',
  minMemoryMb: 768,
);

/// Official whisper.cpp `ggml-base-q8_0.bin` (Q8_0, declared as int8).
final ModelVariantSpec officialWhisperBaseInt8 = _whisper(
  id: 'whisper-base-int8',
  displayName: 'Whisper base (int8 / q8_0)',
  qualityName: 'base q8_0 (multilingual)',
  qualityTier: ModelQualityTier.base,
  quantization: ModelQuantization.int8,
  sizeBytes: 81768585,
  sha256: 'c577b9a86e7e048a0b7eada054f4dd79a56bbfa911fbdacf900ac5b567cbb7d9',
  filename: 'ggml-base-q8_0.bin',
  minMemoryMb: 512,
);

/// Official whisper.cpp multilingual `ggml-small.bin` (F16).
final ModelVariantSpec officialWhisperSmallFp16 = _whisper(
  id: 'whisper-small-fp16',
  displayName: 'Whisper small (fp16)',
  qualityName: 'small (multilingual, not small.en)',
  qualityTier: ModelQualityTier.small,
  quantization: ModelQuantization.fp16,
  sizeBytes: 487601967,
  sha256: '1be3a9b2063867b937e64e2ec7483364a79917e157fa98c5d94b5c1fffea987b',
  filename: 'ggml-small.bin',
  minMemoryMb: 2048,
);

/// Official whisper.cpp `ggml-small-q8_0.bin` (Q8_0, declared as int8).
final ModelVariantSpec officialWhisperSmallInt8 = _whisper(
  id: 'whisper-small-int8',
  displayName: 'Whisper small (int8 / q8_0)',
  qualityName: 'small q8_0 (multilingual)',
  qualityTier: ModelQualityTier.small,
  quantization: ModelQuantization.int8,
  sizeBytes: 264464607,
  sha256: '49c8fb02b65e6049d5fa6c04f81f53b867b5ec9540406812c643f177317f779f',
  filename: 'ggml-small-q8_0.bin',
  minMemoryMb: 1280,
);

/// Official facebookresearch/sam2 SAM 2.1 Hiera Tiny checkpoint.
/// Digest and size match the already-pinned Studio official pack
/// `sam2.1-hiera-tiny@1.0.0` (observed 2026-11-30, Asia/Shanghai).
final ModelVariantSpec officialSam21HieraTiny = ModelVariantSpec(
  id: 'sam2.1-hiera-tiny',
  family: 'sam2.1',
  displayName: 'SAM 2.1 Hiera Tiny',
  taskKind: ModelTaskKind.visionTracking,
  supportedPlatforms: officialRoutingPlatforms,
  supportedBackends: officialRoutingBackends,
  quantization: ModelQuantization.fp32,
  qualityTier: ModelQualityTier.tiny,
  sizeBytes: 156008466,
  sha256: '7402e0d864fa82708a20fbd15bc84245c2f26dff0eb43a4b5b93452deb34be69',
  license: 'Apache-2.0',
  minMemoryMb: 1536,
  minDiskMb: _ceilMib(156008466),
  sourceUrl:
      'https://dl.fbaipublicfiles.com/segment_anything_2/092824/sam2.1_hiera_tiny.pt',
  notes:
      'Official facebookresearch/sam2 SAM 2.1 Hiera Tiny checkpoint '
      'sam2.1_hiera_tiny.pt (not SAM 2.0 sam2_hiera_tiny.pt, not SAM 3). '
      'SHA-256 and size match the Studio official pack pin independently '
      're-measured on 2026-11-30 (Asia/Shanghai). Official checkpoints '
      'are Apache-2.0. Catalog metadata only; this package does not '
      'bundle the weight file and does not ship an ONNX/CoreML/WebGPU '
      'conversion. Declared backends are a routing matrix only.',
);

/// Official ZhengPeng7/BiRefNet-portrait checkpoint.
/// SHA-256 and size come from the official Hugging Face LFS pointer
/// at revision b6561965a70070d9143fd9e558f6ca3c481510db, observed
/// 2026-12-03 (Asia/Shanghai). This is the portrait card, not the
/// general BiRefNet weight and not a third-party re-upload.
final ModelVariantSpec officialBirefnetPortrait = ModelVariantSpec(
  id: 'birefnet-portrait',
  family: 'birefnet',
  displayName: 'BiRefNet Portrait',
  taskKind: ModelTaskKind.portraitMatting,
  supportedPlatforms: officialRoutingPlatforms,
  supportedBackends: officialRoutingBackends,
  quantization: ModelQuantization.fp32,
  qualityTier: ModelQualityTier.standard,
  sizeBytes: 884878856,
  sha256: '4a4eb3a5469b75f0cccaec6772c22fc30e6c12ed429c2c0ba71b43e3d8d97182',
  license: 'MIT',
  minMemoryMb: 4096,
  minDiskMb: _ceilMib(884878856),
  sourceUrl:
      'https://huggingface.co/ZhengPeng7/BiRefNet-portrait/resolve/'
      'b6561965a70070d9143fd9e558f6ca3c481510db/model.safetensors',
  notes:
      'Official ZhengPeng7/BiRefNet-portrait model.safetensors on the '
      'official Hugging Face card (license: MIT), revision '
      'b6561965a70070d9143fd9e558f6ca3c481510db. SHA-256 and size come '
      'from the official LFS pointer, observed 2026-12-03 (Asia/Shanghai). '
      'This is not the general BiRefNet pack, not BiRefNet-matting, and '
      'not a third-party GGUF/RMBG re-upload. Catalog metadata only; '
      'this package does not bundle the weight file and does not ship '
      'an ONNX/CoreML/WebGPU conversion. Declared backends are a routing '
      'matrix only.',
);

/// Official catalog variants in source order (manifest sorts by id).
List<ModelVariantSpec> officialCatalogVariants() => [
      officialWhisperTinyEnFp16,
      officialWhisperTinyEnInt8,
      officialWhisperBaseFp16,
      officialWhisperBaseInt8,
      officialWhisperSmallFp16,
      officialWhisperSmallInt8,
      officialSam21HieraTiny,
      officialBirefnetPortrait,
    ];

/// Built-in official metadata catalog used by [ModelCatalog.official].
final ModelManifest officialModelManifest = ModelManifest(
  schemaVersion: modelManifestSchemaVersion,
  generatedAt: officialCatalogGeneratedAt,
  notes: _catalogNotes,
  includesWeights: false,
  variants: officialCatalogVariants(),
);
