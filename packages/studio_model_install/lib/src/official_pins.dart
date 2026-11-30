/// Official production pack pins. Production verify is a pinned official
/// upstream digest plus recorded license evidence. This is not a Studio
/// production publisher root and does not provision signing keys.
library;

import 'manifest.dart';
import 'pack_ids.dart';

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

/// Official pins known in this increment: whisper-base@1.0.0 (4.45),
/// demucs-htdemucs@1.0.0 (4.48), realesrgan-x4plus@1.0.0 (4.50), and
/// kokoro-82m@1.0.0 (4.52).
final officialStudioPackPins = Map<String, OfficialModelPackPin>.unmodifiable({
  packWhisperBase: officialWhisperBasePin,
  packDemucsHtdemucs: officialDemucsHtdemucsPin,
  packRealesrganX4plus: officialRealesrganX4plusPin,
  packKokoro82m: officialKokoro82mPin,
});
