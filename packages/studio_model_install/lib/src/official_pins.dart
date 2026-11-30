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
    evidenceUrl:
        'https://raw.githubusercontent.com/facebookresearch/demucs/v4.0.1/LICENSE',
  ),
);

/// Official pins known in this increment: whisper-base@1.0.0 (4.45) and
/// demucs-htdemucs@1.0.0 (4.48).
final officialStudioPackPins = Map<String, OfficialModelPackPin>.unmodifiable({
  packWhisperBase: officialWhisperBasePin,
  packDemucsHtdemucs: officialDemucsHtdemucsPin,
});
