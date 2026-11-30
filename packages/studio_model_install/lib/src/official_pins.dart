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

/// Official pins known in this increment. Only whisper-base@1.0.0 is pinned.
final officialStudioPackPins = Map<String, OfficialModelPackPin>.unmodifiable({
  packWhisperBase: officialWhisperBasePin,
});
