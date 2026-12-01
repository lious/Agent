/// Official production pack pins. Production verify is a pinned official
/// upstream digest plus recorded license evidence. This is not a Studio
/// production publisher root and does not provision signing keys.
library;

import 'dart:convert';

import 'package:studio_contracts/studio_contracts.dart';

import 'manifest.dart';
import 'pack_ids.dart';

/// One official upstream file in a pinned snapshot pack.
final class OfficialModelPackArtifact {
  OfficialModelPackArtifact({
    required this.payloadUrl,
    required this.relativePath,
    required this.sizeBytes,
    required this.digestSha256,
    this.payloadKind = 'opaque',
  }) {
    requirePackRelativePath(relativePath);
    requireSha256Hex(digestSha256);
    if (sizeBytes <= 0) {
      throw const StudioException('INVALID_ID', 'sizeBytes');
    }
    requireId(payloadKind);
  }

  final Uri payloadUrl;
  final String relativePath;
  final int sizeBytes;
  final String digestSha256;
  final String payloadKind;
}

/// Catalog digest of official file digests. This is a pin identity for
/// a multi-file official snapshot, derived only from official upstream
/// path / size / sha256 lines. It is not a Studio publisher signature.
String officialSnapshotCatalogDigest(
  Iterable<OfficialModelPackArtifact> files,
) {
  final items = files.toList()
    ..sort((a, b) => a.relativePath.compareTo(b.relativePath));
  final catalog = items
      .map(
        (file) =>
            '${file.relativePath} ${file.sizeBytes} ${file.digestSha256}\n',
      )
      .join();
  return sha256Hex(utf8.encode(catalog));
}

int officialSnapshotSize(Iterable<OfficialModelPackArtifact> files) =>
    files.fold(0, (sum, file) => sum + file.sizeBytes);

/// Closed official pin for one Studio pack id.
final class OfficialModelPackPin {
  OfficialModelPackPin({
    required this.packId,
    required this.version,
    required this.payloadUrl,
    required this.filename,
    required this.sizeBytes,
    required this.digestSha256,
    required this.licenseEvidence,
    this.payloadKind = 'ggml',
    this.sourceRevisionNote = '',
    this.snapshotArtifacts,
  });

  final String packId;
  final String version;
  final Uri payloadUrl;
  final String filename;
  final int sizeBytes;
  final String digestSha256;
  final ModelLicenseEvidence licenseEvidence;
  final String payloadKind;
  final String sourceRevisionNote;
  final List<OfficialModelPackArtifact>? snapshotArtifacts;

  /// Official files in this pin. A single-payload pin is one artifact.
  List<OfficialModelPackArtifact> get artifacts => List.unmodifiable(
    snapshotArtifacts ??
        [
          OfficialModelPackArtifact(
            payloadUrl: payloadUrl,
            relativePath: filename,
            sizeBytes: sizeBytes,
            digestSha256: digestSha256,
            payloadKind: payloadKind,
          ),
        ],
  );

  bool get isSnapshot => (snapshotArtifacts?.length ?? 0) > 1;

  ModelInstallManifest toManifest() => ModelInstallManifest(
    packId: packId,
    version: version,
    digestSha256: digestSha256,
    sizeBytes: sizeBytes,
    verifyKind: ModelPackVerifyKind.upstreamDigest,
    licenseEvidence: licenseEvidence,
    payloadKind: payloadKind,
  );
}

/// Official whisper.cpp multilingual Whisper base ggml, as used by
/// `models/download-ggml-model.sh base` (not `base.en`).
///
/// URL, filename, size, and sha256 were taken from the official
/// huggingface.co/ggerganov/whisper.cpp LFS pointer / `X-Linked-ETag`
/// and independently confirmed with a HEAD of the resolve URL on
/// 2026-11-30 (Asia/Shanghai). The whisper.cpp models/README table SHA
/// for `base` is the historical SHA-1 `465707469ff3a37a2b9b8d8f89f2f99de7299dac`;
/// production verify uses the SHA-256 digest below.
final officialWhisperBasePin = OfficialModelPackPin(
  packId: packWhisperBase,
  version: '1.0.0',
  payloadUrl: Uri.parse(
    'https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-base.bin',
  ),
  filename: 'ggml-base.bin',
  sizeBytes: 147951465,
  digestSha256:
      '60ed5bc3dd14eea856493d334349b405782ddcaf0028d4b5df4088345fba2efe',
  payloadKind: 'ggml',
  sourceRevisionNote:
      'whisper.cpp official pre-converted ggml of OpenAI Whisper base '
      'multilingual; download script src=https://huggingface.co/ggerganov/whisper.cpp '
      'pfx=resolve/main/ggml. HF LFS oid and X-Linked-ETag match this sha256. '
      'Size 147951465. Code MIT and weights MIT evidence are recorded separately. '
      'No Studio commercial grant is recorded.',
  licenseEvidence: ModelLicenseEvidence(
    status: 'unknown',
    licenseId: 'mit',
    termsSha256:
        'b5d65a59060e68c4ff940e1eddfa6f94b2d68fdf58ed7f4dd57721c997e35e9d',
    evidenceUrl:
        'https://raw.githubusercontent.com/openai/whisper/main/LICENSE',
  ),
);

/// Official facebookresearch/demucs v4 Hybrid Transformer model `htdemucs`
/// (single model, not the `htdemucs_ft` four-model bag).
///
/// URL, filename, and size were taken from the official remote mapping
/// `demucs/remote/files.txt` / `demucs/remote/htdemucs.yaml` (`models:
/// ['955717e8']`) as released in v4.0.1 and still present at main, and
/// independently confirmed with a HEAD of the official
/// `dl.fbaipublicfiles.com` object on 2026-11-30 (Asia/Shanghai)
/// (`Content-Length: 84141911`). The official LocalRepo checksum is the
/// first eight hex digits of the sha256, which is the `8726e21a` suffix
/// of the filename; production verify uses the full SHA-256 digest
/// below, independently re-measured after install through
/// `ModelPackInstaller`.
final officialDemucsHtdemucsPin = OfficialModelPackPin(
  packId: packDemucsHtdemucs,
  version: '1.0.0',
  payloadUrl: Uri.parse(
    'https://dl.fbaipublicfiles.com/demucs/hybrid_transformer/955717e8-8726e21a.th',
  ),
  filename: '955717e8-8726e21a.th',
  sizeBytes: 84141911,
  digestSha256:
      '8726e21a993978c7ba086d3872e7608d7d5bfca646ca4aca459ffda844faa8b4',
  payloadKind: 'torch-th',
  sourceRevisionNote:
      'facebookresearch/demucs v4 official htdemucs checkpoint '
      '(DEFAULT_MODEL=htdemucs, signature 955717e8); sourceRevision '
      'v4.0.1 ef66d254cd6d558e207eeff2c4b8d053db2e77dd. The same '
      'files.txt entry is unchanged at main '
      'e976d93ecc3865e5757426930257e200846a520a. Official URL root '
      'https://dl.fbaipublicfiles.com/demucs/hybrid_transformer/. '
      'Single model, not htdemucs_ft. Size 84141911. MIT project '
      'evidence is recorded; no Studio commercial grant is recorded. '
      'Install verifies the pinned upstream digest and does not unpickle. '
      'Untrusted payloadKind pickle remains refused.',
  licenseEvidence: ModelLicenseEvidence(
    status: 'unknown',
    licenseId: 'mit',
    termsSha256:
        'cf9b17822d1fcd4ff32ccbe14183386fb3adf6f2ff92dc184130823f7fc28173',
    evidenceUrl: 'https://raw.githubusercontent.com/facebookresearch/demucs/v4.0.1/LICENSE',
  ),
);

/// Official xinntao/Real-ESRGAN `RealESRGAN_x4plus` checkpoint, as still
/// named by the official v0.3.0 / master README (`wget` /
/// "Download pre-trained models") and published on the official v0.1.0
/// GitHub release. This is the official color x4 RRDB model, not
/// `RealESRGAN_x4plus_anime_6B`, not `realesr-general-x4v3`, not an
/// unofficial or third-party quantization, and not an old portable
/// ncnn-vulkan executable zip (s6b: those portable builds are not the
/// Studio app maintenance policy).
///
/// URL, filename, and size were taken from the official v0.1.0 release
/// asset list and independently confirmed with a HEAD of the official
/// GitHub release URL on 2026-11-30 (Asia/Shanghai)
/// (`Content-Length: 67040989`) plus the GitHub releases API
/// (`size: 67040989`). Production verify uses the full SHA-256 digest
/// below, independently re-measured after install through
/// `ModelPackInstaller`.
final officialRealesrganX4plusPin = OfficialModelPackPin(
  packId: packRealesrganX4plus,
  version: '1.0.0',
  payloadUrl: Uri.parse(
    'https://github.com/xinntao/Real-ESRGAN/releases/download/v0.1.0/RealESRGAN_x4plus.pth',
  ),
  filename: 'RealESRGAN_x4plus.pth',
  sizeBytes: 67040989,
  digestSha256:
      '4fa0d38905f75ac06eb49a7951b426670021be3018265fd191d2125df9d682f1',
  payloadKind: 'torch-pth',
  sourceRevisionNote:
      'xinntao/Real-ESRGAN official RealESRGAN_x4plus.pth from the v0.1.0 '
      'release; sourceRevision v0.1.0 '
      '4c05b20cb30aded73ed3731848a9fbbf70c7c0ac. The official v0.3.0 README '
      '(fa4c8a03ae3dbc9ea6ed471a6ab5da94ac15c2ea) still names this same '
      'URL. Size 67040989. BSD-3-Clause project evidence is recorded; '
      'no Studio commercial grant is recorded. s8o names the official '
      'Real-ESRGAN-ncnn-vulkan conversion route for the image SR ncnn '
      'CPU/Vulkan target; this pack pin is the official upstream .pth, '
      'not a converted ncnn archive and not a portable executable. '
      'Install verifies the pinned upstream digest and does not unpickle. '
      'Untrusted payloadKind pickle remains refused.',
  licenseEvidence: ModelLicenseEvidence(
    status: 'unknown',
    licenseId: 'bsd-3-clause',
    termsSha256:
        '4a699ec4863d96a91fc265948a0c90033f7e8735d515524dcf3444736406e0c2',
    evidenceUrl:
        'https://raw.githubusercontent.com/xinntao/Real-ESRGAN/v0.3.0/LICENSE',
  ),
);

/// Official hexgrad/Kokoro-82M v1.0 checkpoint `kokoro-v1_0.pth`, as
/// named by s8o / s8s / s6b / s8u and published on the official
/// Hugging Face card https://huggingface.co/hexgrad/Kokoro-82M. This
/// is the official Apache-2.0 82M v1.0 weight, not `kokoro-v0_19.pth`,
/// not an unofficial or third-party ONNX/GGUF quantization, and not
/// the sherpa-onnx `kokoro-multi-lang-v1_0` example tarball (s8s: that
/// official example packs espeak-ng-data; eSpeak GPL is not covered by
/// Kokoro Apache, and a closed-source mobile build must not copy that
/// pack as-is).
///
/// URL, filename, and size were taken from the official Hugging Face
/// LFS pointer (`oid sha256` / `size`) and independently confirmed
/// with a HEAD of the official resolve URL on 2026-11-30
/// (Asia/Shanghai) (`X-Linked-Size: 327212226`, `X-Linked-ETag:
/// "496dba118d1a58f5f3db2efc88dbdc216e0483fc89fe6e47ee1f2c53f18ad1e4"`,
/// final `Content-Length: 327212226`). The official model card
/// publishes the same full SHA-256 for v1.0. Production verify uses
/// that digest, independently re-measured after install through
/// `ModelPackInstaller`.
final officialKokoro82mPin = OfficialModelPackPin(
  packId: packKokoro82m,
  version: '1.0.0',
  payloadUrl: Uri.parse(
    'https://huggingface.co/hexgrad/Kokoro-82M/resolve/main/kokoro-v1_0.pth',
  ),
  filename: 'kokoro-v1_0.pth',
  sizeBytes: 327212226,
  digestSha256:
      '496dba118d1a58f5f3db2efc88dbdc216e0483fc89fe6e47ee1f2c53f18ad1e4',
  payloadKind: 'torch-pth',
  sourceRevisionNote:
      'hexgrad/Kokoro-82M official kokoro-v1_0.pth; sourceRevision is '
      'the Hugging Face commit that first published this v1.0 weight, '
      '41e5892b9d8b43e56fc560f892312a328a410973. Current main '
      'f3ff3571791e39611d31c381e3a41a3af07b4987 still has the same LFS '
      'oid and size 327212226. Official card SHA-256 for v1.0 is this '
      'digest. Apache-2.0 project evidence is recorded from '
      'hexgrad/kokoro; no Studio commercial grant is recorded. s8s '
      'requires model/voices.bin/tokens/lexicon to be pinned for a '
      'runtime; this pack pin is the official upstream .pth, not a '
      'sherpa-onnx archive and not a G2P/eSpeak frontend. Official '
      'pretrained voice tensors live in the same HF repo under '
      'voices/*.pt and are not a second Studio pack id. Install '
      'verifies the pinned upstream digest and does not unpickle. '
      'Untrusted payloadKind pickle remains refused. 24k mono output '
      'and pretrained-voice selection (not zero-shot cloning) remain '
      'runtime facts, not this install slice.',
  licenseEvidence: ModelLicenseEvidence(
    status: 'unknown',
    licenseId: 'apache-2.0',
    termsSha256:
        'c71d239df91726fc519c6eb72d318ec65820627232b2f796219e87dcf35d0ab4',
    evidenceUrl:
        'https://raw.githubusercontent.com/hexgrad/kokoro/'
        'dfb907a02bba8152ca444717ca5d78747ccb4bec/LICENSE',
  ),
);

/// Official FunAudioLLM/CosyVoice2-0.5B snapshot, as named by s8o / s8s /
/// s8u and published on the official Hugging Face card
/// https://huggingface.co/FunAudioLLM/CosyVoice2-0.5B. Official install
/// is `huggingface_hub.snapshot_download('FunAudioLLM/CosyVoice2-0.5B')`
/// of that repository, not a single weight and not an unofficial or
/// third-party quantization. CosyVoice-ttsfrd is a separate optional
/// official resource (wetext is the official default when it is absent)
/// and is not this Studio pack. CosyVoice3 and OpenVoiceV2 remain
/// separate already-official pack ids and are not this pin.
///
/// File sizes and sha256 digests were taken from the official Hugging
/// Face tree / LFS pointers at sourceRevision
/// `eec1ae6c79877dbd9379285cf8789c9e0879293d` (current main on
/// 2026-11-30, Asia/Shanghai) and independently confirmed: small files
/// by downloading the official resolve URL, LFS payloads by official
/// `oid sha256` plus `Content-Length` from a HEAD of each official
/// resolve URL. Hugging Face Xet CDN ETags are xet hashes, not the
/// payload sha256; production verify uses the official LFS / content
/// sha256 of each file, independently re-measured after install.
/// The pack-level digest is the catalog sha256 of official
/// `path size sha256` lines, derived only from those official file
/// digests. It is not a Studio publisher signature.
final officialCosyvoice20p5bPin = OfficialModelPackPin(
  packId: packCosyvoice20p5b,
  version: '1.0.0',
  payloadUrl: Uri.parse('https://huggingface.co/FunAudioLLM/CosyVoice2-0.5B'),
  filename: 'CosyVoice2-0.5B',
  sizeBytes: 4856505002,
  digestSha256:
      'd82d9ed7aa77ad8735da7c06b7a28a98d679078b415c43496cf8954fb69353b5',
  payloadKind: 'official-snapshot',
  sourceRevisionNote:
      'FunAudioLLM/CosyVoice2-0.5B official snapshot at Hugging Face '
      'commit eec1ae6c79877dbd9379285cf8789c9e0879293d, which was current main on 2026-11-30 '
      '(Asia/Shanghai). Official yaml sample_rate is 24000. Apache-2.0 '
      'project evidence is recorded from FunAudioLLM/CosyVoice; no Studio '
      'commercial grant is recorded. Internal tokenizer / embedding / '
      'codec / normalizer files in this official card, including '
      'CosyVoice-BlankEN (Qwen2 tokenizer / backbone files on the official '
      'card, not a separate Studio pack id and not qwen3-1.7b@1.0.0), '
      'are part of this pack and are not a license grant. CosyVoice-ttsfrd '
      'is not included; it is a separate optional official resource and is '
      'not covered by inventing a new Studio pack id. Official yaml is '
      'stored and not evaluated. Install verifies each official upstream '
      'file digest and does not unpickle. Untrusted payloadKind pickle / '
      'yaml-new / eval-script remain refused. This is not a CosyVoice '
      'inference runtime and does not claim TTS is singing.',
  licenseEvidence: ModelLicenseEvidence(
    status: 'unknown',
    licenseId: 'apache-2.0',
    termsSha256:
        'c71d239df91726fc519c6eb72d318ec65820627232b2f796219e87dcf35d0ab4',
    evidenceUrl:
        'https://raw.githubusercontent.com/FunAudioLLM/CosyVoice/'
        '074ca6dc9e80a2f424f1f74b48bdd7d3fea531cc/LICENSE',
  ),
  snapshotArtifacts: [
    OfficialModelPackArtifact(
      payloadUrl: Uri.parse(
        'https://huggingface.co/FunAudioLLM/CosyVoice2-0.5B/resolve/eec1ae6c79877dbd9379285cf8789c9e0879293d/.gitattributes',
      ),
      relativePath: '.gitattributes',
      sizeBytes: 1914,
      digestSha256:
          '73138813a47c81e47a6ab599a0d179d0c4362ff3474941f7aad5c7a7b0d14aa7',
      payloadKind: 'opaque',
    ),
    OfficialModelPackArtifact(
      payloadUrl: Uri.parse(
        'https://huggingface.co/FunAudioLLM/CosyVoice2-0.5B/resolve/eec1ae6c79877dbd9379285cf8789c9e0879293d/CosyVoice-BlankEN/config.json',
      ),
      relativePath: 'CosyVoice-BlankEN/config.json',
      sizeBytes: 659,
      digestSha256:
          '168aa1bd401abc3bc262ba15ba4e499627a8b4e006e9d050b47c22de20660185',
      payloadKind: 'opaque',
    ),
    OfficialModelPackArtifact(
      payloadUrl: Uri.parse(
        'https://huggingface.co/FunAudioLLM/CosyVoice2-0.5B/resolve/eec1ae6c79877dbd9379285cf8789c9e0879293d/CosyVoice-BlankEN/generation_config.json',
      ),
      relativePath: 'CosyVoice-BlankEN/generation_config.json',
      sizeBytes: 242,
      digestSha256:
          'e558847a8b4402616f1273797b015104dc266fe4b520056fca88823ba8f8ebe6',
      payloadKind: 'opaque',
    ),
    OfficialModelPackArtifact(
      payloadUrl: Uri.parse(
        'https://huggingface.co/FunAudioLLM/CosyVoice2-0.5B/resolve/eec1ae6c79877dbd9379285cf8789c9e0879293d/CosyVoice-BlankEN/merges.txt',
      ),
      relativePath: 'CosyVoice-BlankEN/merges.txt',
      sizeBytes: 1402109,
      digestSha256:
          'ac8ff86a72bee70828fbc1119bc4398c6f3a9a6e490d7b0dbe917be025478bd0',
      payloadKind: 'opaque',
    ),
    OfficialModelPackArtifact(
      payloadUrl: Uri.parse(
        'https://huggingface.co/FunAudioLLM/CosyVoice2-0.5B/resolve/eec1ae6c79877dbd9379285cf8789c9e0879293d/CosyVoice-BlankEN/model.safetensors',
      ),
      relativePath: 'CosyVoice-BlankEN/model.safetensors',
      sizeBytes: 988097824,
      digestSha256:
          '130282af0dfa9fe5840737cc49a0d339d06075f83c5a315c3372c9a0740d0b96',
      payloadKind: 'safetensors',
    ),
    OfficialModelPackArtifact(
      payloadUrl: Uri.parse(
        'https://huggingface.co/FunAudioLLM/CosyVoice2-0.5B/resolve/eec1ae6c79877dbd9379285cf8789c9e0879293d/CosyVoice-BlankEN/tokenizer_config.json',
      ),
      relativePath: 'CosyVoice-BlankEN/tokenizer_config.json',
      sizeBytes: 1287,
      digestSha256:
          '482bd979881423375ca5414e4e0d94cd7c5349dbb17fffd46b4d36d71e62a1bc',
      payloadKind: 'opaque',
    ),
    OfficialModelPackArtifact(
      payloadUrl: Uri.parse(
        'https://huggingface.co/FunAudioLLM/CosyVoice2-0.5B/resolve/eec1ae6c79877dbd9379285cf8789c9e0879293d/CosyVoice-BlankEN/vocab.json',
      ),
      relativePath: 'CosyVoice-BlankEN/vocab.json',
      sizeBytes: 2776833,
      digestSha256:
          'ca10d7e9fb3ed18575dd1e277a2579c16d108e32f27439684afa0e10b1440910',
      payloadKind: 'opaque',
    ),
    OfficialModelPackArtifact(
      payloadUrl: Uri.parse(
        'https://huggingface.co/FunAudioLLM/CosyVoice2-0.5B/resolve/eec1ae6c79877dbd9379285cf8789c9e0879293d/README.md',
      ),
      relativePath: 'README.md',
      sizeBytes: 12073,
      digestSha256:
          '7b00725016d3fe143fc13cef1df27615df6ba9cd98c6716c5b98bbc54aefd525',
      payloadKind: 'opaque',
    ),
    OfficialModelPackArtifact(
      payloadUrl: Uri.parse(
        'https://huggingface.co/FunAudioLLM/CosyVoice2-0.5B/resolve/eec1ae6c79877dbd9379285cf8789c9e0879293d/asset/dingding.png',
      ),
      relativePath: 'asset/dingding.png',
      sizeBytes: 122824,
      digestSha256:
          '7f04815e2e676d31b089af6fa270135f3214f2193d5e0ad98b491d007d48f1c6',
      payloadKind: 'opaque',
    ),
    OfficialModelPackArtifact(
      payloadUrl: Uri.parse(
        'https://huggingface.co/FunAudioLLM/CosyVoice2-0.5B/resolve/eec1ae6c79877dbd9379285cf8789c9e0879293d/campplus.onnx',
      ),
      relativePath: 'campplus.onnx',
      sizeBytes: 28303423,
      digestSha256:
          'a6ac6a63997761ae2997373e2ee1c47040854b4b759ea41ec48e4e42df0f4d73',
      payloadKind: 'onnx',
    ),
    OfficialModelPackArtifact(
      payloadUrl: Uri.parse(
        'https://huggingface.co/FunAudioLLM/CosyVoice2-0.5B/resolve/eec1ae6c79877dbd9379285cf8789c9e0879293d/config.json',
      ),
      relativePath: 'config.json',
      sizeBytes: 2,
      digestSha256:
          '44136fa355b3678a1146ad16f7e8649e94fb4fc21fe77e8310c060f61caaff8a',
      payloadKind: 'opaque',
    ),
    OfficialModelPackArtifact(
      payloadUrl: Uri.parse(
        'https://huggingface.co/FunAudioLLM/CosyVoice2-0.5B/resolve/eec1ae6c79877dbd9379285cf8789c9e0879293d/configuration.json',
      ),
      relativePath: 'configuration.json',
      sizeBytes: 47,
      digestSha256:
          'c502b6328c67638b401df8dd05de89e9e8d1cff9cd0ada10dfbdbe13556c20de',
      payloadKind: 'opaque',
    ),
    OfficialModelPackArtifact(
      payloadUrl: Uri.parse(
        'https://huggingface.co/FunAudioLLM/CosyVoice2-0.5B/resolve/eec1ae6c79877dbd9379285cf8789c9e0879293d/cosyvoice2.yaml',
      ),
      relativePath: 'cosyvoice2.yaml',
      sizeBytes: 7330,
      digestSha256:
          '0af2c0d010c477187c39f3e8fd5f1ae2e4e6f90ad03ba37c10ed6c6a87b05959',
      payloadKind: 'opaque',
    ),
    OfficialModelPackArtifact(
      payloadUrl: Uri.parse(
        'https://huggingface.co/FunAudioLLM/CosyVoice2-0.5B/resolve/eec1ae6c79877dbd9379285cf8789c9e0879293d/flow.decoder.estimator.fp32.onnx',
      ),
      relativePath: 'flow.decoder.estimator.fp32.onnx',
      sizeBytes: 286317026,
      digestSha256:
          'cd54e4281701e6630730da64502d77b7e8b6e5c057cca65128bffb50f85cbf98',
      payloadKind: 'onnx',
    ),
    OfficialModelPackArtifact(
      payloadUrl: Uri.parse(
        'https://huggingface.co/FunAudioLLM/CosyVoice2-0.5B/resolve/eec1ae6c79877dbd9379285cf8789c9e0879293d/flow.pt',
      ),
      relativePath: 'flow.pt',
      sizeBytes: 450575567,
      digestSha256:
          'ff4c2f867674411e0a08cee702996df13fa67c1cd864c06108da88d16d088541',
      payloadKind: 'torch-pth',
    ),
    OfficialModelPackArtifact(
      payloadUrl: Uri.parse(
        'https://huggingface.co/FunAudioLLM/CosyVoice2-0.5B/resolve/eec1ae6c79877dbd9379285cf8789c9e0879293d/hift.pt',
      ),
      relativePath: 'hift.pt',
      sizeBytes: 83390254,
      digestSha256:
          '3386cc880324d4e98e05987b99107f49e40ed925b8ecc87c1f4939432d429879',
      payloadKind: 'torch-pth',
    ),
    OfficialModelPackArtifact(
      payloadUrl: Uri.parse(
        'https://huggingface.co/FunAudioLLM/CosyVoice2-0.5B/resolve/eec1ae6c79877dbd9379285cf8789c9e0879293d/llm.pt',
      ),
      relativePath: 'llm.pt',
      sizeBytes: 2023316821,
      digestSha256:
          'b144ef55b51ce8cfb79a73c90dbba0bdaba4e451c0ebcfab20f769264f84a608',
      payloadKind: 'torch-pth',
    ),
    OfficialModelPackArtifact(
      payloadUrl: Uri.parse(
        'https://huggingface.co/FunAudioLLM/CosyVoice2-0.5B/resolve/eec1ae6c79877dbd9379285cf8789c9e0879293d/speech_tokenizer_v2.batch.onnx',
      ),
      relativePath: 'speech_tokenizer_v2.batch.onnx',
      sizeBytes: 496095794,
      digestSha256:
          '5b45a98572ed21e3a3ebf50201f3020567f7db40e9a57509b790b2982f5c07b7',
      payloadKind: 'onnx',
    ),
    OfficialModelPackArtifact(
      payloadUrl: Uri.parse(
        'https://huggingface.co/FunAudioLLM/CosyVoice2-0.5B/resolve/eec1ae6c79877dbd9379285cf8789c9e0879293d/speech_tokenizer_v2.onnx',
      ),
      relativePath: 'speech_tokenizer_v2.onnx',
      sizeBytes: 496082973,
      digestSha256:
          'd43342aa12163a80bf07bffb94c9de2e120a8df2f9917cd2f642e7f4219c6f71',
      payloadKind: 'onnx',
    ),
  ],
);

/// Official ChaoningZhang/MobileSAM `vit_t` checkpoint
/// `weights/mobile_sam.pt`, as named by s8o / s6b / s8u and published
/// in the official GitHub repository
/// https://github.com/ChaoningZhang/MobileSAM. This is the official
/// Apache-2.0 MobileSAM weight used by `sam_model_registry["vit_t"]`,
/// not MobileSAMv2, not EfficientSAM, not SAM 2, not an unofficial or
/// third-party ONNX/CoreML/quantized conversion, and not a LaMa or
/// BiRefNet checkpoint.
///
/// URL, filename, and size were taken from the official repository
/// path `weights/mobile_sam.pt` and independently confirmed with a
/// HEAD of the revision-pinned official raw URL on 2026-11-30
/// (Asia/Shanghai) (`Content-Length: 40728226`). The file last
/// changed at sourceRevision
/// `a509aac54fdd7af59f843135f2f7cee307283c88` and is unchanged at
/// current official master
/// `f706ad9c4eb7f219c00d9050e46328518ffb65d2`. Production verify uses
/// the full SHA-256 digest below, independently re-measured after
/// install through `ModelPackInstaller`.
final officialMobilesamVitTPin = OfficialModelPackPin(
  packId: packMobilesamVitT,
  version: '1.0.0',
  payloadUrl: Uri.parse(
    'https://raw.githubusercontent.com/ChaoningZhang/MobileSAM/a509aac54fdd7af59f843135f2f7cee307283c88/weights/mobile_sam.pt',
  ),
  filename: 'mobile_sam.pt',
  sizeBytes: 40728226,
  digestSha256:
      '6dbb90523a35330fedd7f1d3dfc66f995213d81b29a5ca8108dbcdd4e37d6c2f',
  payloadKind: 'torch-pth',
  sourceRevisionNote:
      'ChaoningZhang/MobileSAM official weights/mobile_sam.pt for '
      'model_type vit_t; sourceRevision '
      'a509aac54fdd7af59f843135f2f7cee307283c88 (the commit that last '
      'changed this file). The same object is unchanged at official '
      'master f706ad9c4eb7f219c00d9050e46328518ffb65d2, observed '
      '2026-11-30 (Asia/Shanghai). Official URL '
      'https://raw.githubusercontent.com/ChaoningZhang/MobileSAM/'
      'a509aac54fdd7af59f843135f2f7cee307283c88/weights/mobile_sam.pt. '
      'Size 40728226. Apache-2.0 project LICENSE evidence is recorded; '
      'the official tree at this revision does not include a separate '
      'TinyViT license file. No Studio commercial grant is recorded. '
      's6b: the official export_onnx_model.py script exports the prompt '
      'encoder + mask decoder with image_embeddings input; the image '
      'encoder is not already exported, and README GPU/Mac demo timings '
      'are not extrapolated to mobile. This pack pin is the official '
      'upstream .pt, not an ONNX or CoreML conversion. Install verifies '
      'the pinned upstream digest and does not unpickle. Untrusted '
      'payloadKind pickle remains refused.',
  licenseEvidence: ModelLicenseEvidence(
    status: 'unknown',
    licenseId: 'apache-2.0',
    termsSha256:
        'c71d239df91726fc519c6eb72d318ec65820627232b2f796219e87dcf35d0ab4',
    evidenceUrl:
        'https://raw.githubusercontent.com/ChaoningZhang/MobileSAM/'
        'f706ad9c4eb7f219c00d9050e46328518ffb65d2/LICENSE',
  ),
);

/// Official facebookresearch/sam2 SAM 2.1 Hiera Tiny checkpoint
/// `sam2.1_hiera_tiny.pt`, as named by s8o / s6b / s10 and published
/// by the official repository
/// https://github.com/facebookresearch/sam2 through
/// `checkpoints/download_ckpts.sh`. This is the official Apache-2.0
/// SAM 2.1 Hiera Tiny weight, not the earlier SAM 2.0
/// `sam2_hiera_tiny.pt` (072824), not SAM 2.1 small / base_plus /
/// large, not SAM 3, not an unofficial or third-party
/// ONNX/CoreML/quantized conversion, and not a BiRefNet or LaMa
/// checkpoint.
///
/// URL, filename, and size were taken from the official
/// `download_ckpts.sh` SAM 2.1 base URL (092824) and independently
/// confirmed with a HEAD of the official public-files URL on
/// 2026-11-30 (Asia/Shanghai) (`Content-Length: 156008466`). The
/// official URL was introduced at sourceRevision
/// `aa9b8722d0585b661ded4b3dff1bd103540554ae` (the SAM 2.1 Developer
/// Suite commit) and is still present, unchanged, at official main
/// `2b90b9f5ceec907a1c18123530e92e794ad901a4`. Production verify uses
/// the full SHA-256 digest below, independently re-measured after
/// install through `ModelPackInstaller`. The official
/// facebook/sam2.1-hiera-tiny card lists the same digest; this pin
/// uses the official public-files URL named by the upstream
/// download script, not a third-party re-upload.
final officialSam21HieraTinyPin = OfficialModelPackPin(
  packId: packSam21HieraTiny,
  version: '1.0.0',
  payloadUrl: Uri.parse(
    'https://dl.fbaipublicfiles.com/segment_anything_2/092824/sam2.1_hiera_tiny.pt',
  ),
  filename: 'sam2.1_hiera_tiny.pt',
  sizeBytes: 156008466,
  digestSha256:
      '7402e0d864fa82708a20fbd15bc84245c2f26dff0eb43a4b5b93452deb34be69',
  payloadKind: 'torch-pth',
  sourceRevisionNote:
      'facebookresearch/sam2 official SAM 2.1 Hiera Tiny checkpoint '
      'sam2.1_hiera_tiny.pt; sourceRevision '
      'aa9b8722d0585b661ded4b3dff1bd103540554ae (the official SAM 2.1 '
      'Developer Suite commit that added the 092824 URLs in '
      'checkpoints/download_ckpts.sh). The same official URL is still '
      'present at official main '
      '2b90b9f5ceec907a1c18123530e92e794ad901a4, observed 2026-11-30 '
      '(Asia/Shanghai). Official URL '
      'https://dl.fbaipublicfiles.com/segment_anything_2/092824/sam2.1_hiera_tiny.pt. '
      'Size 156008466. This is not the SAM 2.0 checkpoint '
      'sam2_hiera_tiny.pt from 072824. Apache-2.0 project LICENSE '
      'evidence is recorded (official README: SAM 2 model checkpoints '
      'are licensed under Apache 2.0). Demo Inter/Noto fonts under '
      'SIL OFL are not part of this pack. SAM 3 uses a separate SAM '
      'License and is not this pack. No Studio commercial grant is '
      'recorded. This pack pin is the official upstream .pt, not an '
      'ONNX or CoreML conversion and not a Linux SAM 2 runtime. '
      'Install verifies the pinned upstream digest and does not '
      'unpickle. Untrusted payloadKind pickle remains refused.',
  licenseEvidence: ModelLicenseEvidence(
    status: 'unknown',
    licenseId: 'apache-2.0',
    termsSha256:
        'c71d239df91726fc519c6eb72d318ec65820627232b2f796219e87dcf35d0ab4',
    evidenceUrl:
        'https://raw.githubusercontent.com/facebookresearch/sam2/'
        '2b90b9f5ceec907a1c18123530e92e794ad901a4/LICENSE',
  ),
);

/// Official ZhengPeng7/BiRefNet general checkpoint
/// `model.safetensors`, as named by s8o / s6b / s10 and published
/// on the official Hugging Face card
/// https://huggingface.co/ZhengPeng7/BiRefNet, which official
/// ZhengPeng7/BiRefNet GitHub README links as the official HF
/// Model. This is the official MIT general-use BiRefNet weight,
/// not BiRefNet_HR, not BiRefNet_lite, not BiRefNet-matting /
/// portrait / HR-matting / dynamic, not a third-party GGUF or
/// RMBG-2.0 re-upload, not an unofficial quantization, and not a
/// LaMa or MobileSAM checkpoint. A binary mask is not matting;
/// matting is not background fill.
///
/// URL, filename, and size were taken from the official HF card
/// path `model.safetensors` and independently confirmed with a
/// HEAD of the revision-pinned official resolve URL on 2026-11-30
/// (Asia/Shanghai) (`X-Linked-Size` / `Content-Length: 444473596`).
/// The file last changed at sourceRevision
/// `6a62b7dcfa18a3829087877fb16c8006831e4220` (the official FP16
/// weight commit) and is unchanged at official main
/// `e2bf8e4460fc8fa32bba5ea4d94b3233d367b0e4`. Production verify
/// uses the full SHA-256 digest below, independently re-measured
/// after install through `ModelPackInstaller`.
final officialBirefnetGeneralPin = OfficialModelPackPin(
  packId: packBirefnetGeneral,
  version: '1.0.0',
  payloadUrl: Uri.parse(
    'https://huggingface.co/ZhengPeng7/BiRefNet/resolve/6a62b7dcfa18a3829087877fb16c8006831e4220/model.safetensors',
  ),
  filename: 'model.safetensors',
  sizeBytes: 444473596,
  digestSha256:
      '9ab37426bf4de0567af6b5d21b16151357149139362e6e8992021b8ce356a154',
  payloadKind: 'safetensors',
  sourceRevisionNote:
      'ZhengPeng7/BiRefNet official general checkpoint '
      'model.safetensors on the official HF card; sourceRevision '
      '6a62b7dcfa18a3829087877fb16c8006831e4220 (the official commit '
      'that last changed this file, turning the weights to FP16). '
      'The same object is unchanged at official main '
      'e2bf8e4460fc8fa32bba5ea4d94b3233d367b0e4, observed 2026-11-30 '
      '(Asia/Shanghai). Official URL '
      'https://huggingface.co/ZhengPeng7/BiRefNet/resolve/6a62b7dcfa18a3829087877fb16c8006831e4220/model.safetensors. '
      'Size 444473596. Official GitHub README names this HF card as '
      'the official model. This is not BiRefNet_HR, BiRefNet_lite, '
      'BiRefNet-matting, a third-party GGUF/RMBG-2.0 re-upload, or '
      'an official ONNX conversion (those need a later independent '
      'pack). MIT project LICENSE evidence is recorded from official '
      'GitHub main 847fd9c325820b8b1649306d9f5afe0daf937f39 (the HF '
      'card has no LICENSE file). No Studio commercial grant is '
      'recorded. A binary mask is not matting; matting is not '
      'background fill. This pack pin is the official upstream '
      'safetensors weight, not an ONNX or CoreML conversion and not '
      'a Linux BiRefNet runtime. Install verifies the pinned '
      'upstream digest and does not unpickle. Untrusted payloadKind '
      'pickle remains refused. trust_remote_code is not this pack '
      'install path.',
  licenseEvidence: ModelLicenseEvidence(
    status: 'unknown',
    licenseId: 'mit',
    termsSha256:
        '92a7089e0915fc32bc40067560b398f1e6a7a5958abd7d04eda393629a5acefb',
    evidenceUrl:
        'https://raw.githubusercontent.com/ZhengPeng7/BiRefNet/'
        '847fd9c325820b8b1649306d9f5afe0daf937f39/LICENSE',
  ),
);

/// Official advimman/lama "best model" (Places2, Places Challenge)
/// download `big-lama.zip`, as named by official README at official
/// main and first named at d4239d84c0e1040aabf7a95e3dc85cf728dfc9f4
/// after official Yandex disk links went bad:
/// `curl -LJO https://huggingface.co/smartywu/big-lama/resolve/main/big-lama.zip`.
/// This is the official-README-named best-model zip, not a third-party
/// quantization, not lama-cleaner / CoreMLaMa, not big-lama-regular,
/// and not a LaMa runtime. s8o names the training checkpoint as
/// big-lama/last.ckpt; the official published zip contains
/// big-lama/models/best.ckpt plus big-lama/config.yaml. This pin does
/// not rename best.ckpt to last.ckpt. LaMa is ROI fill, not matting
/// and not MobileSAM intelligent point/box.
///
/// URL, filename, and size were taken from the official-README-named
/// resolve URL, revision-pinned to the official HF artifact commit,
/// and independently confirmed with a HEAD on 2026-11-30
/// (Asia/Shanghai) (`X-Linked-Size` / Content-Length: 381428720).
/// Production verify uses the full SHA-256 digest of the official
/// zip, independently re-measured after install through
/// `ModelPackInstaller`. Inner official files are recorded in
/// evidence after unzip of that verified zip and are not separate
/// official download URLs.
final officialLamaBigPin = OfficialModelPackPin(
  packId: packLamaBig,
  version: '1.0.0',
  payloadUrl: Uri.parse(
    'https://huggingface.co/smartywu/big-lama/resolve/05cb2be7f8dbe6ca7c6e78f4fc827a4b2baaa4a9/big-lama.zip',
  ),
  filename: 'big-lama.zip',
  sizeBytes: 381428720,
  digestSha256:
      'f1b358ca24093b93a106183b98a3dea6e8ed09f3b43ea7251eb2c81e7b4575f6',
  payloadKind: 'zip',
  sourceRevisionNote:
      'Official advimman/lama README "best model" download big-lama.zip, '
      'named at official main 786f5936b27fb3dacd2b1ad799e4de968ea697e7 '
      '(observed 2026-11-30, Asia/Shanghai) and first named in official '
      'README at d4239d84c0e1040aabf7a95e3dc85cf728dfc9f4 after official '
      'Yandex disk links went bad. Official URL '
      'https://huggingface.co/smartywu/big-lama/resolve/05cb2be7f8dbe6ca7c6e78f4fc827a4b2baaa4a9/big-lama.zip '
      '(artifact revision 05cb2be7f8dbe6ca7c6e78f4fc827a4b2baaa4a9). '
      'Size 381428720. Official unzip yields big-lama/config.yaml and '
      'big-lama/models/best.ckpt; this pin does not rename best.ckpt to '
      'last.ckpt. Official Google Drive folder is the official all-models '
      'path and is not this best-model pin. Official project LICENSE is '
      'Apache-2.0; official README does not separately clarify checkpoint '
      'license scope, so commercial-grant evidence stays unknown with '
      'allow_with_warning. No Studio commercial grant is recorded. LaMa '
      'is ROI fill, not matting and not MobileSAM intelligent point/box. '
      'This pack pin is the official upstream zip, not an ONNX or CoreML '
      'conversion and not a Linux LaMa runtime. Install verifies the '
      'pinned official zip digest and does not unpickle the inner '
      'checkpoint. Untrusted payloadKind pickle remains refused.',
  licenseEvidence: ModelLicenseEvidence(
    status: 'unknown',
    licenseId: 'apache-2.0',
    termsSha256:
        '4ceeeac5a802e86c413c22b16cce8e9a22027b0250c97e6f8ac97c14cf0542c0',
    evidenceUrl:
        'https://raw.githubusercontent.com/advimman/lama/'
        '786f5936b27fb3dacd2b1ad799e4de968ea697e7/LICENSE',
  ),
);

/// Official Qwen/Qwen3-1.7B-GGUF Q8_0 for the already-named
/// qwen3-1.7b@1.0.0 pack (s10 / s12a / Increment 3.79 catalog). Official
/// Hugging Face card Qwen/Qwen3-1.7B-GGUF, observed 2026-12-01
/// (Asia/Shanghai) at official revision
/// 90862c4b9d2787eaed51d12237eafdfe7c5f6077, publishes only
/// Qwen3-1.7B-Q8_0.gguf. s6b R02 already recorded that the official
/// GGUF card confirms Q8_0 and forbids claiming a self-built Q4 as an
/// official release. The product target remains Q4_K_M and Q8 stays the
/// official quality baseline; this pin is the official published Q8_0
/// file, not a third-party Q4_K_M and not a self-built quantization.
final officialQwen317bPin = OfficialModelPackPin(
  packId: packQwen317b,
  version: '1.0.0',
  payloadUrl: Uri.parse(
    'https://huggingface.co/Qwen/Qwen3-1.7B-GGUF/resolve/90862c4b9d2787eaed51d12237eafdfe7c5f6077/Qwen3-1.7B-Q8_0.gguf',
  ),
  filename: 'Qwen3-1.7B-Q8_0.gguf',
  sizeBytes: 1834426016,
  digestSha256:
      '061b54daade076b5d3362dac252678d17da8c68f07560be70818cace6590cb1a',
  payloadKind: 'gguf',
  sourceRevisionNote:
      'Official Qwen/Qwen3-1.7B-GGUF Qwen3-1.7B-Q8_0.gguf at official '
      'revision 90862c4b9d2787eaed51d12237eafdfe7c5f6077 (observed '
      '2026-12-01, Asia/Shanghai). Official card and README name only '
      'q8_0; official llama.cpp quickstart uses Q8_0. Size 1834426016. '
      'This is the official Qwen org GGUF, not a third-party '
      'quantization and not a self-built Q4_K_M. s10 / s12a / V-008 '
      'keep Q4_K_M as the product target and Q8 as the official quality '
      'baseline; this increment does not invent an unofficial Q4 or '
      'claim V-008 passed. Official project LICENSE is Apache-2.0; '
      'commercial-grant evidence stays unknown with allow_with_warning. '
      'No Studio commercial grant is recorded. Pack id remains the '
      'already-official qwen3-1.7b@1.0.0 from Increment 3.79 / 3.80; '
      't170u fills the missing 3.77 pack pin without inventing a new '
      'Qwen pack id and without inventing an RNNoise pack id, a SCUNet '
      'Studio pack id, or CosyVoice3 / OpenVoiceV2 pack ids. This pack '
      'pin is not a llama.cpp Linux runtime and not a V-008 inference '
      'probe. Untrusted payloadKind pickle remains refused.',
  licenseEvidence: ModelLicenseEvidence(
    status: 'unknown',
    licenseId: 'apache-2.0',
    termsSha256:
        '5de36594c10839788a8c589443a8ef9d8b8d17c65a1b5807206ae037fc36c6bd',
    evidenceUrl:
        'https://huggingface.co/Qwen/Qwen3-1.7B-GGUF/resolve/'
        '90862c4b9d2787eaed51d12237eafdfe7c5f6077/LICENSE',
  ),
);

/// Official ACE-Step/Ace-Step1.5 main snapshot for the plan-grounded
/// acestep-1.5@1.0.0 pack (s8d / s6b R12 / V-016). Official Hugging
/// Face card ACE-Step/Ace-Step1.5, observed 2026-12-01 (Asia/Shanghai)
/// at official revision 19671f406d603126926c1b7e2adc169acbcade22, is
/// the official main download in the ACE-Step 1.5 INSTALL guide and
/// bundles acestep-v15-turbo, acestep-5Hz-lm-1.7B, the official VAE,
/// and Qwen3-Embedding-0.6B. This is the planned turbo+LM combination,
/// not the official promotional speed as an SLA, and not ACE-Step 1.5
/// XL / base / sft or the separate 0.6B / 4B LM cards. The live card
/// URL ACE-Step/Ace-Step1.5 currently redirects to the same official
/// snapshot under ACE-Music/Ace-Step1.5; both are ungated. Official
/// file sizes and LFS sha256 oids were taken from the official tree at
/// that revision and independently confirmed: small files by
/// downloading the official resolve URL, LFS payloads by official
/// `oid sha256` plus `Content-Length` from a HEAD of each official
/// resolve URL, then independently re-measured after install.
/// Hugging Face Xet CDN ETags are xet hashes, not the payload sha256;
/// production verify uses the official LFS / content sha256 of each
/// file. The pack-level digest is the catalog sha256 of official
/// `path size sha256` lines, derived only from those official file
/// digests. It is not a Studio publisher signature. Official project
/// LICENSE on ACE-Music/ACE-Step-1.5 is MIT; the official weights
/// snapshot itself has no LICENSE file (HTTP 404). Commercial-grant
/// evidence stays unknown with allow_with_warning. No Studio
/// commercial grant is recorded. Qwen3-Embedding-0.6B files on this
/// official card are part of this pack and are not a separate Studio
/// pack id and not qwen3-1.7b@1.0.0. Official Python modeling files
/// are stored and not executed. silence_latent.pt is digest-verified
/// and is not unpickled. Untrusted payloadKind pickle / yaml-new /
/// eval-script remain refused. This increment does not invent an
/// RNNoise pack id, a SCUNet Studio pack id, or CosyVoice3 /
/// OpenVoiceV2 pack ids. This pack pin is not an ACE-Step Linux
/// runtime and not a V-016 inference probe.
final officialAcestep15Pin = OfficialModelPackPin(
  packId: packAcestep15,
  version: '1.0.0',
  payloadUrl: Uri.parse('https://huggingface.co/ACE-Step/Ace-Step1.5'),
  filename: 'Ace-Step1.5',
  sizeBytes: 10092102593,
  digestSha256:
      '9be55a72fba19f6d1e9287aaf3ca8f2efa14da0a14a7ebab3c7dc9ea396f2d7a',
  payloadKind: 'official-snapshot',
  sourceRevisionNote:
      'Official ACE-Step/Ace-Step1.5 main snapshot at Hugging Face '
      'commit 19671f406d603126926c1b7e2adc169acbcade22, which was current '
      'main on 2026-12-01 (Asia/Shanghai) and last modified 2026-02-03. '
      'The official INSTALL main download is this card: vae, '
      'Qwen3-Embedding-0.6B, acestep-v15-turbo, and acestep-5Hz-lm-1.7B. '
      'This is the planned V-016 turbo+LM combination. Official ACE-Step '
      '1.5 base, sft, XL, and the separate 0.6B / 4B LM cards are not '
      'this pack and do not get new invented Studio pack ids here. The '
      's6b URL ACE-Step/Ace-Step1.5 redirects to the same official '
      'ACE-Music/Ace-Step1.5 snapshot and is ungated. Size 10092102593. '
      'Official project LICENSE on ACE-Music/ACE-Step-1.5 is MIT; the '
      'weights snapshot has no LICENSE file. Commercial-grant evidence '
      'stays unknown with allow_with_warning. No Studio commercial grant '
      'is recorded. Install verifies each official upstream file digest '
      'and does not unpickle or execute official modeling Python. This '
      'is not an ACE-Step inference runtime and does not invent listening '
      'scores, official promotional speed as an SLA, or a V-016 pass. This increment does not invent an RNNoise pack id, a SCUNet Studio pack id, or CosyVoice3 / OpenVoiceV2 pack ids.',
  licenseEvidence: ModelLicenseEvidence(
    status: 'unknown',
    licenseId: 'mit',
    termsSha256:
        '05a6bce42a62636d2cfb24139cc008b6b899754e244175814bb5dd2f4a485357',
    evidenceUrl:
        'https://raw.githubusercontent.com/ACE-Music/ACE-Step-1.5/'
        '910a4dd82aa663925451d0b161a32d21d92ac297/LICENSE',
  ),
  snapshotArtifacts: [
    OfficialModelPackArtifact(
      payloadUrl: Uri.parse(
        'https://huggingface.co/ACE-Step/Ace-Step1.5/resolve/19671f406d603126926c1b7e2adc169acbcade22/.gitattributes',
      ),
      relativePath: '.gitattributes',
      sizeBytes: 1740,
      digestSha256:
          '0a013ab5b4ca453b13b3a7b68978a2d5364eb956d2bac03d4e63225f274a6d68',
      payloadKind: 'opaque',
    ),
    OfficialModelPackArtifact(
      payloadUrl: Uri.parse(
        'https://huggingface.co/ACE-Step/Ace-Step1.5/resolve/19671f406d603126926c1b7e2adc169acbcade22/Qwen3-Embedding-0.6B/added_tokens.json',
      ),
      relativePath: 'Qwen3-Embedding-0.6B/added_tokens.json',
      sizeBytes: 707,
      digestSha256:
          'c0284b582e14987fbd3d5a2cb2bd139084371ed9acbae488829a1c900833c680',
      payloadKind: 'opaque',
    ),
    OfficialModelPackArtifact(
      payloadUrl: Uri.parse(
        'https://huggingface.co/ACE-Step/Ace-Step1.5/resolve/19671f406d603126926c1b7e2adc169acbcade22/Qwen3-Embedding-0.6B/chat_template.jinja',
      ),
      relativePath: 'Qwen3-Embedding-0.6B/chat_template.jinja',
      sizeBytes: 4116,
      digestSha256:
          '87a2728cb8dc9fe424d624542f6060ec05a1d285ebbec578bb078900e33396b5',
      payloadKind: 'opaque',
    ),
    OfficialModelPackArtifact(
      payloadUrl: Uri.parse(
        'https://huggingface.co/ACE-Step/Ace-Step1.5/resolve/19671f406d603126926c1b7e2adc169acbcade22/Qwen3-Embedding-0.6B/config.json',
      ),
      relativePath: 'Qwen3-Embedding-0.6B/config.json',
      sizeBytes: 1359,
      digestSha256:
          'bb23c1607cfe059a58d8f0196cf1cebb52082b1056b8e358a579da80a5759420',
      payloadKind: 'opaque',
    ),
    OfficialModelPackArtifact(
      payloadUrl: Uri.parse(
        'https://huggingface.co/ACE-Step/Ace-Step1.5/resolve/19671f406d603126926c1b7e2adc169acbcade22/Qwen3-Embedding-0.6B/merges.txt',
      ),
      relativePath: 'Qwen3-Embedding-0.6B/merges.txt',
      sizeBytes: 1671853,
      digestSha256:
          '8831e4f1a044471340f7c0a83d7bd71306a5b867e95fd870f74d0c5308a904d5',
      payloadKind: 'opaque',
    ),
    OfficialModelPackArtifact(
      payloadUrl: Uri.parse(
        'https://huggingface.co/ACE-Step/Ace-Step1.5/resolve/19671f406d603126926c1b7e2adc169acbcade22/Qwen3-Embedding-0.6B/model.safetensors',
      ),
      relativePath: 'Qwen3-Embedding-0.6B/model.safetensors',
      sizeBytes: 1191586416,
      digestSha256:
          '0437e45c94563b09e13cb7a64478fc406947a93cb34a7e05870fc8dcd48e23fd',
      payloadKind: 'safetensors',
    ),
    OfficialModelPackArtifact(
      payloadUrl: Uri.parse(
        'https://huggingface.co/ACE-Step/Ace-Step1.5/resolve/19671f406d603126926c1b7e2adc169acbcade22/Qwen3-Embedding-0.6B/special_tokens_map.json',
      ),
      relativePath: 'Qwen3-Embedding-0.6B/special_tokens_map.json',
      sizeBytes: 613,
      digestSha256:
          '76862e765266b85aa9459767e33cbaf13970f327a0e88d1c65846c2ddd3a1ecd',
      payloadKind: 'opaque',
    ),
    OfficialModelPackArtifact(
      payloadUrl: Uri.parse(
        'https://huggingface.co/ACE-Step/Ace-Step1.5/resolve/19671f406d603126926c1b7e2adc169acbcade22/Qwen3-Embedding-0.6B/tokenizer.json',
      ),
      relativePath: 'Qwen3-Embedding-0.6B/tokenizer.json',
      sizeBytes: 11423705,
      digestSha256:
          'def76fb086971c7867b829c23a26261e38d9d74e02139253b38aeb9df8b4b50a',
      payloadKind: 'opaque',
    ),
    OfficialModelPackArtifact(
      payloadUrl: Uri.parse(
        'https://huggingface.co/ACE-Step/Ace-Step1.5/resolve/19671f406d603126926c1b7e2adc169acbcade22/Qwen3-Embedding-0.6B/tokenizer_config.json',
      ),
      relativePath: 'Qwen3-Embedding-0.6B/tokenizer_config.json',
      sizeBytes: 5404,
      digestSha256:
          '443bfa629eb16387a12edbf92a76f6a6f10b2af3b53d87ba1550adfcf45f7fa0',
      payloadKind: 'opaque',
    ),
    OfficialModelPackArtifact(
      payloadUrl: Uri.parse(
        'https://huggingface.co/ACE-Step/Ace-Step1.5/resolve/19671f406d603126926c1b7e2adc169acbcade22/Qwen3-Embedding-0.6B/vocab.json',
      ),
      relativePath: 'Qwen3-Embedding-0.6B/vocab.json',
      sizeBytes: 2776833,
      digestSha256:
          'ca10d7e9fb3ed18575dd1e277a2579c16d108e32f27439684afa0e10b1440910',
      payloadKind: 'opaque',
    ),
    OfficialModelPackArtifact(
      payloadUrl: Uri.parse(
        'https://huggingface.co/ACE-Step/Ace-Step1.5/resolve/19671f406d603126926c1b7e2adc169acbcade22/README.md',
      ),
      relativePath: 'README.md',
      sizeBytes: 5496,
      digestSha256:
          '69d69b89e313706b93b420b13aa6232259b207a1cd19b0b70358d166e8e451a0',
      payloadKind: 'opaque',
    ),
    OfficialModelPackArtifact(
      payloadUrl: Uri.parse(
        'https://huggingface.co/ACE-Step/Ace-Step1.5/resolve/19671f406d603126926c1b7e2adc169acbcade22/acestep-5Hz-lm-1.7B/added_tokens.json',
      ),
      relativePath: 'acestep-5Hz-lm-1.7B/added_tokens.json',
      sizeBytes: 2217787,
      digestSha256:
          'db08b66a515fb5d6acca0b3492d25bb44e0deda6241fc1113ac0679d40558c48',
      payloadKind: 'opaque',
    ),
    OfficialModelPackArtifact(
      payloadUrl: Uri.parse(
        'https://huggingface.co/ACE-Step/Ace-Step1.5/resolve/19671f406d603126926c1b7e2adc169acbcade22/acestep-5Hz-lm-1.7B/chat_template.jinja',
      ),
      relativePath: 'acestep-5Hz-lm-1.7B/chat_template.jinja',
      sizeBytes: 4168,
      digestSha256:
          'a55ee1b1660128b7098723e0abcd92caa0788061051c62d51cbe87d9cf1974d8',
      payloadKind: 'opaque',
    ),
    OfficialModelPackArtifact(
      payloadUrl: Uri.parse(
        'https://huggingface.co/ACE-Step/Ace-Step1.5/resolve/19671f406d603126926c1b7e2adc169acbcade22/acestep-5Hz-lm-1.7B/config.json',
      ),
      relativePath: 'acestep-5Hz-lm-1.7B/config.json',
      sizeBytes: 1385,
      digestSha256:
          '73515ca4bfd86a5b56f28bf680311d1911e159c85d7f7ceb2188e310007c9010',
      payloadKind: 'opaque',
    ),
    OfficialModelPackArtifact(
      payloadUrl: Uri.parse(
        'https://huggingface.co/ACE-Step/Ace-Step1.5/resolve/19671f406d603126926c1b7e2adc169acbcade22/acestep-5Hz-lm-1.7B/merges.txt',
      ),
      relativePath: 'acestep-5Hz-lm-1.7B/merges.txt',
      sizeBytes: 1671853,
      digestSha256:
          '8831e4f1a044471340f7c0a83d7bd71306a5b867e95fd870f74d0c5308a904d5',
      payloadKind: 'opaque',
    ),
    OfficialModelPackArtifact(
      payloadUrl: Uri.parse(
        'https://huggingface.co/ACE-Step/Ace-Step1.5/resolve/19671f406d603126926c1b7e2adc169acbcade22/acestep-5Hz-lm-1.7B/model.safetensors',
      ),
      relativePath: 'acestep-5Hz-lm-1.7B/model.safetensors',
      sizeBytes: 3708521528,
      digestSha256:
          'f161689da73e5ecefa28ff780d51c2d92a00f056d021d7933c779ed5c6cd7db8',
      payloadKind: 'safetensors',
    ),
    OfficialModelPackArtifact(
      payloadUrl: Uri.parse(
        'https://huggingface.co/ACE-Step/Ace-Step1.5/resolve/19671f406d603126926c1b7e2adc169acbcade22/acestep-5Hz-lm-1.7B/special_tokens_map.json',
      ),
      relativePath: 'acestep-5Hz-lm-1.7B/special_tokens_map.json',
      sizeBytes: 1824199,
      digestSha256:
          '76e233bfc357b0b03d7b6e6ba8e799244f358552575a7cdadb78d3d19106b298',
      payloadKind: 'opaque',
    ),
    OfficialModelPackArtifact(
      payloadUrl: Uri.parse(
        'https://huggingface.co/ACE-Step/Ace-Step1.5/resolve/19671f406d603126926c1b7e2adc169acbcade22/acestep-5Hz-lm-1.7B/tokenizer.json',
      ),
      relativePath: 'acestep-5Hz-lm-1.7B/tokenizer.json',
      sizeBytes: 24321939,
      digestSha256:
          '35af56c3f5cb3ea2cc578aa28a8937770981d504f183ac5c8c38baf4bbd4af4d',
      payloadKind: 'opaque',
    ),
    OfficialModelPackArtifact(
      payloadUrl: Uri.parse(
        'https://huggingface.co/ACE-Step/Ace-Step1.5/resolve/19671f406d603126926c1b7e2adc169acbcade22/acestep-5Hz-lm-1.7B/tokenizer_config.json',
      ),
      relativePath: 'acestep-5Hz-lm-1.7B/tokenizer_config.json',
      sizeBytes: 14072925,
      digestSha256:
          '6cd70cdd89425971794f5235562edcc608b0629a6c4686ae51a8b8c8b8ba5e95',
      payloadKind: 'opaque',
    ),
    OfficialModelPackArtifact(
      payloadUrl: Uri.parse(
        'https://huggingface.co/ACE-Step/Ace-Step1.5/resolve/19671f406d603126926c1b7e2adc169acbcade22/acestep-5Hz-lm-1.7B/vocab.json',
      ),
      relativePath: 'acestep-5Hz-lm-1.7B/vocab.json',
      sizeBytes: 2776833,
      digestSha256:
          'ca10d7e9fb3ed18575dd1e277a2579c16d108e32f27439684afa0e10b1440910',
      payloadKind: 'opaque',
    ),
    OfficialModelPackArtifact(
      payloadUrl: Uri.parse(
        'https://huggingface.co/ACE-Step/Ace-Step1.5/resolve/19671f406d603126926c1b7e2adc169acbcade22/acestep-v15-turbo/config.json',
      ),
      relativePath: 'acestep-v15-turbo/config.json',
      sizeBytes: 1968,
      digestSha256:
          '74745ff704ea49164c3d2d1c99fc0670f3fc635a869f0aec2d1311e6a52d400a',
      payloadKind: 'opaque',
    ),
    OfficialModelPackArtifact(
      payloadUrl: Uri.parse(
        'https://huggingface.co/ACE-Step/Ace-Step1.5/resolve/19671f406d603126926c1b7e2adc169acbcade22/acestep-v15-turbo/configuration_acestep_v15.py',
      ),
      relativePath: 'acestep-v15-turbo/configuration_acestep_v15.py',
      sizeBytes: 13130,
      digestSha256:
          'b89870c5c7a7ce060eb0bcdbb5ffc86b0b1a324ca325a26be552ea1b42496dc5',
      payloadKind: 'opaque',
    ),
    OfficialModelPackArtifact(
      payloadUrl: Uri.parse(
        'https://huggingface.co/ACE-Step/Ace-Step1.5/resolve/19671f406d603126926c1b7e2adc169acbcade22/acestep-v15-turbo/model.safetensors',
      ),
      relativePath: 'acestep-v15-turbo/model.safetensors',
      sizeBytes: 4787825604,
      digestSha256:
          '3f6e0797fad420a39bd33979eb6e840e30989e34a3794e843d23b60ec6e422d7',
      payloadKind: 'safetensors',
    ),
    OfficialModelPackArtifact(
      payloadUrl: Uri.parse(
        'https://huggingface.co/ACE-Step/Ace-Step1.5/resolve/19671f406d603126926c1b7e2adc169acbcade22/acestep-v15-turbo/modeling_acestep_v15_turbo.py',
      ),
      relativePath: 'acestep-v15-turbo/modeling_acestep_v15_turbo.py',
      sizeBytes: 96036,
      digestSha256:
          'c1ab0dd547124fee7ada449b2b86eae8201dc7d15889932643bbb67e3c982444',
      payloadKind: 'opaque',
    ),
    OfficialModelPackArtifact(
      payloadUrl: Uri.parse(
        'https://huggingface.co/ACE-Step/Ace-Step1.5/resolve/19671f406d603126926c1b7e2adc169acbcade22/acestep-v15-turbo/silence_latent.pt',
      ),
      relativePath: 'acestep-v15-turbo/silence_latent.pt',
      sizeBytes: 3841215,
      digestSha256:
          'a778e9dd942f5e8b2c09c55370782d318834432b03dabbcdf70e6ed49ad6358b',
      payloadKind: 'torch-pth',
    ),
    OfficialModelPackArtifact(
      payloadUrl: Uri.parse(
        'https://huggingface.co/ACE-Step/Ace-Step1.5/resolve/19671f406d603126926c1b7e2adc169acbcade22/config.json',
      ),
      relativePath: 'config.json',
      sizeBytes: 1968,
      digestSha256:
          '74745ff704ea49164c3d2d1c99fc0670f3fc635a869f0aec2d1311e6a52d400a',
      payloadKind: 'opaque',
    ),
    OfficialModelPackArtifact(
      payloadUrl: Uri.parse(
        'https://huggingface.co/ACE-Step/Ace-Step1.5/resolve/19671f406d603126926c1b7e2adc169acbcade22/vae/config.json',
      ),
      relativePath: 'vae/config.json',
      sizeBytes: 425,
      digestSha256:
          '14e019904df567f26df750317a70e2bd08f9f8f3c40ff4a24c97d1cd3f20ccd2',
      payloadKind: 'opaque',
    ),
    OfficialModelPackArtifact(
      payloadUrl: Uri.parse(
        'https://huggingface.co/ACE-Step/Ace-Step1.5/resolve/19671f406d603126926c1b7e2adc169acbcade22/vae/diffusion_pytorch_model.safetensors',
      ),
      relativePath: 'vae/diffusion_pytorch_model.safetensors',
      sizeBytes: 337431388,
      digestSha256:
          'da17edb604c40deaf09e9b24974e590d1ca83a374070e5d0884cfa4bed9a99b0',
      payloadKind: 'safetensors',
    ),
  ],
);


final officialYue23bPin = OfficialModelPackPin(
  packId: packYue23b,
  version: '1.0.0',
  payloadUrl: Uri.parse('https://huggingface.co/m-a-p/YuE2-3B'),
  filename: 'YuE2-3B',
  sizeBytes: 7827121998,
  digestSha256:
      '4c1cca66e69fdfc3869607fab55644ab38b642f91e7e273eac65b6e5361918c0',
  payloadKind: 'official-snapshot',
  sourceRevisionNote:
      "Official m-a-p/YuE2-3B snapshot at Hugging Face commit 8f24312f187763b9854adeec87e437e2b03bbff1 plus the official companion m-a-p/YuE2-Vae snapshot at 152733a19ad43aa67e367f9b5503ef8075bb5126, which were current official main on 2026-12-01 (Asia/Shanghai). This is the planned s8d / s6b V-018 combination (YuE2-3B + YuE2-Vae). Official YuE2-Vae-legacy, SheetSage2, and MERT2 cards are not this pack and do not get new invented Studio pack ids here. Increment 4.68 first checked official V-017 stabilityai/stable-audio-open-small: the model card and API are HTTP 200 but gated=auto, and anonymous LICENSE/weight resolve returns HTTP 401 with x-error-code GatedRepo; no unofficial mirror was used. Official YuE2 weights and LICENSE files are public and ungated (gated=false, HTTP 200). Size 7827121998. officialSnapshotCatalogDigest is 4c1cca66e69fdfc3869607fab55644ab38b642f91e7e273eac65b6e5361918c0. Official weight LICENSE on both cards is CC BY-NC 4.0 (identical file, terms sha256 recorded); official GitHub multimodal-art-projection/YuE code is Apache-2.0, and MODEL_LICENSE records the 2026-09-16 personal-creator addendum. Commercial-grant evidence stays unknown with allow_with_warning. No Studio commercial grant is recorded. Install verifies each official upstream file digest and does not unpickle or execute official modeling Python. This is not a YuE2 inference runtime and does not invent listening scores or a V-018 pass. This increment does not invent an RNNoise pack id, a SCUNet Studio pack id, or CosyVoice3 / OpenVoiceV2 pack ids.",
  licenseEvidence: ModelLicenseEvidence(
    status: 'unknown',
    licenseId: 'cc-by-nc-4.0',
    termsSha256:
        '060985741d20e70613b4c189c7de106cabd3fb2109fbbfb6d705c9d619417dd0',
    evidenceUrl:
        'https://huggingface.co/m-a-p/YuE2-3B/resolve/'
        '8f24312f187763b9854adeec87e437e2b03bbff1/LICENSE',
  ),
  snapshotArtifacts: [
    OfficialModelPackArtifact(
      payloadUrl: Uri.parse(
        'https://huggingface.co/m-a-p/YuE2-3B/resolve/8f24312f187763b9854adeec87e437e2b03bbff1/.gitattributes',
      ),
      relativePath: 'YuE2-3B/.gitattributes',
      sizeBytes: 2134,
      digestSha256:
          '12ed2bedb5bdcaec199eeee105d8f37af6ecb6d1eabcde581268fda26c09c3ec',
      payloadKind: 'opaque',
    ),
    OfficialModelPackArtifact(
      payloadUrl: Uri.parse(
        'https://huggingface.co/m-a-p/YuE2-3B/resolve/8f24312f187763b9854adeec87e437e2b03bbff1/LICENSE',
      ),
      relativePath: 'YuE2-3B/LICENSE',
      sizeBytes: 20309,
      digestSha256:
          '060985741d20e70613b4c189c7de106cabd3fb2109fbbfb6d705c9d619417dd0',
      payloadKind: 'opaque',
    ),
    OfficialModelPackArtifact(
      payloadUrl: Uri.parse(
        'https://huggingface.co/m-a-p/YuE2-3B/resolve/8f24312f187763b9854adeec87e437e2b03bbff1/README.md',
      ),
      relativePath: 'YuE2-3B/README.md',
      sizeBytes: 21898,
      digestSha256:
          '469ac88a01ef1be99a60ece8fdf1f3b81221e7c6943048782ed7487e06d159f0',
      payloadKind: 'opaque',
    ),
    OfficialModelPackArtifact(
      payloadUrl: Uri.parse(
        'https://huggingface.co/m-a-p/YuE2-3B/resolve/8f24312f187763b9854adeec87e437e2b03bbff1/THIRD_PARTY_NOTICES.md',
      ),
      relativePath: 'YuE2-3B/THIRD_PARTY_NOTICES.md',
      sizeBytes: 793,
      digestSha256:
          '14d3fd9f6fee86b4260b69b0979735b99ffec8c6b4db254567047a4215cd9af3',
      payloadKind: 'opaque',
    ),
    OfficialModelPackArtifact(
      payloadUrl: Uri.parse(
        'https://huggingface.co/m-a-p/YuE2-3B/resolve/8f24312f187763b9854adeec87e437e2b03bbff1/assets/architecture.png',
      ),
      relativePath: 'YuE2-3B/assets/architecture.png',
      sizeBytes: 407643,
      digestSha256:
          '53345d556ec1762dc7071b76ab0d79518c8cdf52bbf48ad434c3c34926ff74a3',
      payloadKind: 'opaque',
    ),
    OfficialModelPackArtifact(
      payloadUrl: Uri.parse(
        'https://huggingface.co/m-a-p/YuE2-3B/resolve/8f24312f187763b9854adeec87e437e2b03bbff1/assets/audio/auld-lang-syne-jazz-funk-cover.mp3',
      ),
      relativePath: 'YuE2-3B/assets/audio/auld-lang-syne-jazz-funk-cover.mp3',
      sizeBytes: 4559660,
      digestSha256:
          '2920e32d6723181da2b26b766b11b34c78f162417229f7394a90a06d2db50141',
      payloadKind: 'opaque',
    ),
    OfficialModelPackArtifact(
      payloadUrl: Uri.parse(
        'https://huggingface.co/m-a-p/YuE2-3B/resolve/8f24312f187763b9854adeec87e437e2b03bbff1/assets/audio/cyber-metal.mp3',
      ),
      relativePath: 'YuE2-3B/assets/audio/cyber-metal.mp3',
      sizeBytes: 7215020,
      digestSha256:
          '997171848c1fbabeece4885877dd4aa62374576042392e0583ba64b038c4af48',
      payloadKind: 'opaque',
    ),
    OfficialModelPackArtifact(
      payloadUrl: Uri.parse(
        'https://huggingface.co/m-a-p/YuE2-3B/resolve/8f24312f187763b9854adeec87e437e2b03bbff1/assets/audio/examples.json',
      ),
      relativePath: 'YuE2-3B/assets/audio/examples.json',
      sizeBytes: 4432,
      digestSha256:
          'c64d8f79f57781f72b593efd7dbb01cb9b1cebe72ee1fe7fb49d1d6a4dc9e858',
      payloadKind: 'opaque',
    ),
    OfficialModelPackArtifact(
      payloadUrl: Uri.parse(
        'https://huggingface.co/m-a-p/YuE2-3B/resolve/8f24312f187763b9854adeec87e437e2b03bbff1/assets/audio/jingle-bells-heavy-metal-cover.mp3',
      ),
      relativePath: 'YuE2-3B/assets/audio/jingle-bells-heavy-metal-cover.mp3',
      sizeBytes: 1657196,
      digestSha256:
          '44d15f0e04949207f44bbaf07c392012fbae84a1e4d89f44e4b055a0c21fa845',
      payloadKind: 'opaque',
    ),
    OfficialModelPackArtifact(
      payloadUrl: Uri.parse(
        'https://huggingface.co/m-a-p/YuE2-3B/resolve/8f24312f187763b9854adeec87e437e2b03bbff1/assets/audio/passion.mp3',
      ),
      relativePath: 'YuE2-3B/assets/audio/passion.mp3',
      sizeBytes: 5633900,
      digestSha256:
          '87fec41a160e430cfde543be76e1da81f7442ff3e0aca09455cf8fea9048cc63',
      payloadKind: 'opaque',
    ),
    OfficialModelPackArtifact(
      payloadUrl: Uri.parse(
        'https://huggingface.co/m-a-p/YuE2-3B/resolve/8f24312f187763b9854adeec87e437e2b03bbff1/assets/audio/tonight-awake.mp3',
      ),
      relativePath: 'YuE2-3B/assets/audio/tonight-awake.mp3',
      sizeBytes: 4885100,
      digestSha256:
          '54f642933f796e4244f0a308d3d0603c09b4d87f04e0bc42fbcbb9df0bffbcf9',
      payloadKind: 'opaque',
    ),
    OfficialModelPackArtifact(
      payloadUrl: Uri.parse(
        'https://huggingface.co/m-a-p/YuE2-3B/resolve/8f24312f187763b9854adeec87e437e2b03bbff1/assets/audio/zuixuan-ballad-cover.mp3',
      ),
      relativePath: 'YuE2-3B/assets/audio/zuixuan-ballad-cover.mp3',
      sizeBytes: 6838316,
      digestSha256:
          'fbd0cc2131924fee15c8f5e7519c577f8cd53005302508cc9d959461d31b935f',
      payloadKind: 'opaque',
    ),
    OfficialModelPackArtifact(
      payloadUrl: Uri.parse(
        'https://huggingface.co/m-a-p/YuE2-3B/resolve/8f24312f187763b9854adeec87e437e2b03bbff1/assets/figure1.pdf',
      ),
      relativePath: 'YuE2-3B/assets/figure1.pdf',
      sizeBytes: 31395,
      digestSha256:
          '58d5f5ce6195e63561bc3fc051e233845581056cf2cebfbdee05bba7cd935cd6',
      payloadKind: 'opaque',
    ),
    OfficialModelPackArtifact(
      payloadUrl: Uri.parse(
        'https://huggingface.co/m-a-p/YuE2-3B/resolve/8f24312f187763b9854adeec87e437e2b03bbff1/assets/figure1.png',
      ),
      relativePath: 'YuE2-3B/assets/figure1.png',
      sizeBytes: 172053,
      digestSha256:
          '0f7e859bfee94eb456a1c38650eb6474568721356349ef490ac4a7e8bc49c68f',
      payloadKind: 'opaque',
    ),
    OfficialModelPackArtifact(
      payloadUrl: Uri.parse(
        'https://huggingface.co/m-a-p/YuE2-3B/resolve/8f24312f187763b9854adeec87e437e2b03bbff1/assets/figure1.svg',
      ),
      relativePath: 'YuE2-3B/assets/figure1.svg',
      sizeBytes: 144767,
      digestSha256:
          'bf4f12a2e8178e42461046a6b6294ca52303b55d487b3d07db91bc2e3585d036',
      payloadKind: 'opaque',
    ),
    OfficialModelPackArtifact(
      payloadUrl: Uri.parse(
        'https://huggingface.co/m-a-p/YuE2-3B/resolve/8f24312f187763b9854adeec87e437e2b03bbff1/assets/logo.png',
      ),
      relativePath: 'YuE2-3B/assets/logo.png',
      sizeBytes: 14085,
      digestSha256:
          'd57837783827061e6e4c6c817468c3e904cce06015a51a95fbd46add27f7af48',
      payloadKind: 'opaque',
    ),
    OfficialModelPackArtifact(
      payloadUrl: Uri.parse(
        'https://huggingface.co/m-a-p/YuE2-3B/resolve/8f24312f187763b9854adeec87e437e2b03bbff1/config.json',
      ),
      relativePath: 'YuE2-3B/config.json',
      sizeBytes: 959,
      digestSha256:
          'ad3477bbef890bf98ae196c1e4b44779494a6231c4ab66f32708eabadf265329',
      payloadKind: 'opaque',
    ),
    OfficialModelPackArtifact(
      payloadUrl: Uri.parse(
        'https://huggingface.co/m-a-p/YuE2-3B/resolve/8f24312f187763b9854adeec87e437e2b03bbff1/examples/tonight-awake.json',
      ),
      relativePath: 'YuE2-3B/examples/tonight-awake.json',
      sizeBytes: 1734,
      digestSha256:
          '96087e19caa63beda8a0509afe2f2fe9f8779d300c31bd8947d6504733bd54cf',
      payloadKind: 'opaque',
    ),
    OfficialModelPackArtifact(
      payloadUrl: Uri.parse(
        'https://huggingface.co/m-a-p/YuE2-3B/resolve/8f24312f187763b9854adeec87e437e2b03bbff1/generation_config.json',
      ),
      relativePath: 'YuE2-3B/generation_config.json',
      sizeBytes: 204,
      digestSha256:
          'ccc842772f029049fadf9b288393bcdd9f79271b361c0f1875ec1218e4ba5170',
      payloadKind: 'opaque',
    ),
    OfficialModelPackArtifact(
      payloadUrl: Uri.parse(
        'https://huggingface.co/m-a-p/YuE2-3B/resolve/8f24312f187763b9854adeec87e437e2b03bbff1/licenses/SnakeBeta-NVIDIA-MIT.txt',
      ),
      relativePath: 'YuE2-3B/licenses/SnakeBeta-NVIDIA-MIT.txt',
      sizeBytes: 1076,
      digestSha256:
          'da9858d516047d82096d01c112a61bd67f26d289039464d668a1d45f91738ecc',
      payloadKind: 'opaque',
    ),
    OfficialModelPackArtifact(
      payloadUrl: Uri.parse(
        'https://huggingface.co/m-a-p/YuE2-3B/resolve/8f24312f187763b9854adeec87e437e2b03bbff1/licenses/stable-audio-tools-MIT.txt',
      ),
      relativePath: 'YuE2-3B/licenses/stable-audio-tools-MIT.txt',
      sizeBytes: 1069,
      digestSha256:
          'a1fac33b7bcd791b74fb33aeb439f825e7277e239fc119fb7d2ab6f084a0c101',
      payloadKind: 'opaque',
    ),
    OfficialModelPackArtifact(
      payloadUrl: Uri.parse(
        'https://huggingface.co/m-a-p/YuE2-3B/resolve/8f24312f187763b9854adeec87e437e2b03bbff1/model.safetensors',
      ),
      relativePath: 'YuE2-3B/model.safetensors',
      sizeBytes: 7261441640,
      digestSha256:
          '1d55c42c1a9875c34f5d736e15078449992b044e807ce2a138e6cf289a1e59e9',
      payloadKind: 'safetensors',
    ),
    OfficialModelPackArtifact(
      payloadUrl: Uri.parse(
        'https://huggingface.co/m-a-p/YuE2-3B/resolve/8f24312f187763b9854adeec87e437e2b03bbff1/modeling_yue2.py',
      ),
      relativePath: 'YuE2-3B/modeling_yue2.py',
      sizeBytes: 32983,
      digestSha256:
          '62d2bd758c8fff1a0d64584a699343076fca9a7880db5d8e19263bc30ae79d7c',
      payloadKind: 'opaque',
    ),
    OfficialModelPackArtifact(
      payloadUrl: Uri.parse(
        'https://huggingface.co/m-a-p/YuE2-3B/resolve/8f24312f187763b9854adeec87e437e2b03bbff1/qwen.tiktoken',
      ),
      relativePath: 'YuE2-3B/qwen.tiktoken',
      sizeBytes: 2561218,
      digestSha256:
          'b2b1b8dfb5cc5f024bafc373121c6aba3f66f9a5a0269e243470a1de16a33186',
      payloadKind: 'opaque',
    ),
    OfficialModelPackArtifact(
      payloadUrl: Uri.parse(
        'https://huggingface.co/m-a-p/YuE2-3B/resolve/8f24312f187763b9854adeec87e437e2b03bbff1/weights_manifest.json',
      ),
      relativePath: 'YuE2-3B/weights_manifest.json',
      sizeBytes: 179,
      digestSha256:
          '2296f82c29dcb11aeefde07e216403a32fc86c8f6da2ec15a70102abfd936a93',
      payloadKind: 'opaque',
    ),
    OfficialModelPackArtifact(
      payloadUrl: Uri.parse(
        'https://huggingface.co/m-a-p/YuE2-3B/resolve/8f24312f187763b9854adeec87e437e2b03bbff1/yue2_generation_config.json',
      ),
      relativePath: 'YuE2-3B/yue2_generation_config.json',
      sizeBytes: 466,
      digestSha256:
          '203830cebde6e3644eb291925362990d198e66c3b6006cd11f1aaa21904bcc61',
      payloadKind: 'opaque',
    ),
    OfficialModelPackArtifact(
      payloadUrl: Uri.parse(
        'https://huggingface.co/m-a-p/YuE2-3B/resolve/8f24312f187763b9854adeec87e437e2b03bbff1/yue2_infer-0.1.3-py3-none-any.whl',
      ),
      relativePath: 'YuE2-3B/yue2_infer-0.1.3-py3-none-any.whl',
      sizeBytes: 60853,
      digestSha256:
          '156d6b8b7e46c3bd23cf22a50d3c20c403e5dc7f4a315582a224a840b01f4f07',
      payloadKind: 'opaque',
    ),
    OfficialModelPackArtifact(
      payloadUrl: Uri.parse(
        'https://huggingface.co/m-a-p/YuE2-3B/resolve/8f24312f187763b9854adeec87e437e2b03bbff1/yue2_infer-0.1.5-py3-none-any.whl',
      ),
      relativePath: 'YuE2-3B/yue2_infer-0.1.5-py3-none-any.whl',
      sizeBytes: 66117,
      digestSha256:
          '8801e2c0d969db02df78d2994150b4ccd86077d87c24fdb8509b1f6f31462641',
      payloadKind: 'opaque',
    ),
    OfficialModelPackArtifact(
      payloadUrl: Uri.parse(
        'https://huggingface.co/m-a-p/YuE2-Vae/resolve/152733a19ad43aa67e367f9b5503ef8075bb5126/.gitattributes',
      ),
      relativePath: 'YuE2-Vae/.gitattributes',
      sizeBytes: 1634,
      digestSha256:
          '2344624b5ce0c6809fc513e84f41a93ba7f9bd82cd80dc916dd404f19edc9a3d',
      payloadKind: 'opaque',
    ),
    OfficialModelPackArtifact(
      payloadUrl: Uri.parse(
        'https://huggingface.co/m-a-p/YuE2-Vae/resolve/152733a19ad43aa67e367f9b5503ef8075bb5126/LICENSE',
      ),
      relativePath: 'YuE2-Vae/LICENSE',
      sizeBytes: 20309,
      digestSha256:
          '060985741d20e70613b4c189c7de106cabd3fb2109fbbfb6d705c9d619417dd0',
      payloadKind: 'opaque',
    ),
    OfficialModelPackArtifact(
      payloadUrl: Uri.parse(
        'https://huggingface.co/m-a-p/YuE2-Vae/resolve/152733a19ad43aa67e367f9b5503ef8075bb5126/README.md',
      ),
      relativePath: 'YuE2-Vae/README.md',
      sizeBytes: 10434,
      digestSha256:
          '7c4359464599b946cbcb979a6143c81ea8f047023638b18d709702b8f97d52b2',
      payloadKind: 'opaque',
    ),
    OfficialModelPackArtifact(
      payloadUrl: Uri.parse(
        'https://huggingface.co/m-a-p/YuE2-Vae/resolve/152733a19ad43aa67e367f9b5503ef8075bb5126/THIRD_PARTY_NOTICES.md',
      ),
      relativePath: 'YuE2-Vae/THIRD_PARTY_NOTICES.md',
      sizeBytes: 793,
      digestSha256:
          '14d3fd9f6fee86b4260b69b0979735b99ffec8c6b4db254567047a4215cd9af3',
      payloadKind: 'opaque',
    ),
    OfficialModelPackArtifact(
      payloadUrl: Uri.parse(
        'https://huggingface.co/m-a-p/YuE2-Vae/resolve/152733a19ad43aa67e367f9b5503ef8075bb5126/assets/architecture.png',
      ),
      relativePath: 'YuE2-Vae/assets/architecture.png',
      sizeBytes: 407643,
      digestSha256:
          '53345d556ec1762dc7071b76ab0d79518c8cdf52bbf48ad434c3c34926ff74a3',
      payloadKind: 'opaque',
    ),
    OfficialModelPackArtifact(
      payloadUrl: Uri.parse(
        'https://huggingface.co/m-a-p/YuE2-Vae/resolve/152733a19ad43aa67e367f9b5503ef8075bb5126/assets/figure1.pdf',
      ),
      relativePath: 'YuE2-Vae/assets/figure1.pdf',
      sizeBytes: 31395,
      digestSha256:
          '58d5f5ce6195e63561bc3fc051e233845581056cf2cebfbdee05bba7cd935cd6',
      payloadKind: 'opaque',
    ),
    OfficialModelPackArtifact(
      payloadUrl: Uri.parse(
        'https://huggingface.co/m-a-p/YuE2-Vae/resolve/152733a19ad43aa67e367f9b5503ef8075bb5126/assets/figure1.png',
      ),
      relativePath: 'YuE2-Vae/assets/figure1.png',
      sizeBytes: 172053,
      digestSha256:
          '0f7e859bfee94eb456a1c38650eb6474568721356349ef490ac4a7e8bc49c68f',
      payloadKind: 'opaque',
    ),
    OfficialModelPackArtifact(
      payloadUrl: Uri.parse(
        'https://huggingface.co/m-a-p/YuE2-Vae/resolve/152733a19ad43aa67e367f9b5503ef8075bb5126/assets/figure1.svg',
      ),
      relativePath: 'YuE2-Vae/assets/figure1.svg',
      sizeBytes: 144767,
      digestSha256:
          'bf4f12a2e8178e42461046a6b6294ca52303b55d487b3d07db91bc2e3585d036',
      payloadKind: 'opaque',
    ),
    OfficialModelPackArtifact(
      payloadUrl: Uri.parse(
        'https://huggingface.co/m-a-p/YuE2-Vae/resolve/152733a19ad43aa67e367f9b5503ef8075bb5126/assets/logo.png',
      ),
      relativePath: 'YuE2-Vae/assets/logo.png',
      sizeBytes: 14085,
      digestSha256:
          'd57837783827061e6e4c6c817468c3e904cce06015a51a95fbd46add27f7af48',
      payloadKind: 'opaque',
    ),
    OfficialModelPackArtifact(
      payloadUrl: Uri.parse(
        'https://huggingface.co/m-a-p/YuE2-Vae/resolve/152733a19ad43aa67e367f9b5503ef8075bb5126/config.json',
      ),
      relativePath: 'YuE2-Vae/config.json',
      sizeBytes: 1378,
      digestSha256:
          'f0191bb9694009956de44e0c361a6f1334760be4c8f848e599bde242a54a0970',
      payloadKind: 'opaque',
    ),
    OfficialModelPackArtifact(
      payloadUrl: Uri.parse(
        'https://huggingface.co/m-a-p/YuE2-Vae/resolve/152733a19ad43aa67e367f9b5503ef8075bb5126/licenses/SnakeBeta-NVIDIA-MIT.txt',
      ),
      relativePath: 'YuE2-Vae/licenses/SnakeBeta-NVIDIA-MIT.txt',
      sizeBytes: 1076,
      digestSha256:
          'da9858d516047d82096d01c112a61bd67f26d289039464d668a1d45f91738ecc',
      payloadKind: 'opaque',
    ),
    OfficialModelPackArtifact(
      payloadUrl: Uri.parse(
        'https://huggingface.co/m-a-p/YuE2-Vae/resolve/152733a19ad43aa67e367f9b5503ef8075bb5126/licenses/stable-audio-tools-MIT.txt',
      ),
      relativePath: 'YuE2-Vae/licenses/stable-audio-tools-MIT.txt',
      sizeBytes: 1069,
      digestSha256:
          'a1fac33b7bcd791b74fb33aeb439f825e7277e239fc119fb7d2ab6f084a0c101',
      payloadKind: 'opaque',
    ),
    OfficialModelPackArtifact(
      payloadUrl: Uri.parse(
        'https://huggingface.co/m-a-p/YuE2-Vae/resolve/152733a19ad43aa67e367f9b5503ef8075bb5126/model.safetensors',
      ),
      relativePath: 'YuE2-Vae/model.safetensors',
      sizeBytes: 530512720,
      digestSha256:
          '807ce9d5149fa27c5ad3e6582058469852e908f6c5acc8c8aa338e7ab7751346',
      payloadKind: 'safetensors',
    ),
    OfficialModelPackArtifact(
      payloadUrl: Uri.parse(
        'https://huggingface.co/m-a-p/YuE2-Vae/resolve/152733a19ad43aa67e367f9b5503ef8075bb5126/modeling_vae.py',
      ),
      relativePath: 'YuE2-Vae/modeling_vae.py',
      sizeBytes: 25265,
      digestSha256:
          'b6578ff461e6be9fd079ca5ddf12893940f3b3338ff3435fceae89c466486f5a',
      payloadKind: 'opaque',
    ),
    OfficialModelPackArtifact(
      payloadUrl: Uri.parse(
        'https://huggingface.co/m-a-p/YuE2-Vae/resolve/152733a19ad43aa67e367f9b5503ef8075bb5126/weights_manifest.json',
      ),
      relativePath: 'YuE2-Vae/weights_manifest.json',
      sizeBytes: 178,
      digestSha256:
          '017d64a4d288217a43fcac3866a0e1d55f796fa891d4dfb6de0bd170ab750026',
      payloadKind: 'opaque',
    ),
  ],
);

/// Official pins known in this increment: whisper-base@1.0.0 (4.45),
/// demucs-htdemucs@1.0.0 (4.48), realesrgan-x4plus@1.0.0 (4.50),
/// kokoro-82m@1.0.0 (4.52), cosyvoice2-0.5b@1.0.0 (4.54),
/// mobilesam-vit-t@1.0.0 (4.56), sam2.1-hiera-tiny@1.0.0 (4.58),
/// birefnet-general@1.0.0 (4.60), lama-big@1.0.0 (4.62),
/// qwen3-1.7b@1.0.0 (4.64), acestep-1.5@1.0.0 (4.66), and
/// yue2-3b@1.0.0 (4.68).
final officialStudioPackPins = Map<String, OfficialModelPackPin>.unmodifiable({
  packWhisperBase: officialWhisperBasePin,
  packDemucsHtdemucs: officialDemucsHtdemucsPin,
  packRealesrganX4plus: officialRealesrganX4plusPin,
  packKokoro82m: officialKokoro82mPin,
  packCosyvoice20p5b: officialCosyvoice20p5bPin,
  packMobilesamVitT: officialMobilesamVitTPin,
  packSam21HieraTiny: officialSam21HieraTinyPin,
  packBirefnetGeneral: officialBirefnetGeneralPin,
  packLamaBig: officialLamaBigPin,
  packQwen317b: officialQwen317bPin,
  packAcestep15: officialAcestep15Pin,
  packYue23b: officialYue23bPin,
});


/// Official V-017 `stabilityai/stable-audio-open-small` is not in
/// [officialStudioPackPins]. Increment 4.68 live-checked the official
/// card as gated (`gated=auto`; anonymous LICENSE and weight resolve
/// return HTTP 401, `x-error-code: GatedRepo`). Official file digests,
/// sizes, and snapshot commits are not fabricated here and no unofficial
/// mirror is used. The client channel that can attach a user-supplied
/// Hugging Face token is `GatedDownloadAuthChannel` together with
/// `officialV017StableAudioOpenSmallRepo`.
