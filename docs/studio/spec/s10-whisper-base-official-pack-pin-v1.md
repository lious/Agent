# s10 official whisper-base@1.0.0 pack pin, filesystem store, and HTTP Range transport v1 (Increment 4.45)

Status: official PLAN plus an implementation slice.
Base `50f2eddc462d716a42f693d8deea96ff17cda058` was clean and matched
origin/feat/studio-foundation-20261125 before editing. Owner grant t189u /
t190u authorizes downloading official model weights, one model and one
feature at a time, and uninstalling an earlier pack if cloud disk is
insufficient. This increment does only the first pack:
`whisper-base@1.0.0` for I-046 / V-009. It is not V-009 qualification,
not a whisper.cpp inference runtime, and not a Studio production
publisher root.

## P1 — scope and non-claims

This increment officializes the already-named s8o / s8r / s10 pack
`whisper-base@1.0.0` as a pinned official upstream artifact, extends the
shared generic module `packages/studio_model_install` with a durable
filesystem store, an HTTP Range transport, uninstall, and a production
verify path that uses the pinned upstream digest plus recorded license
evidence, and installs that one pack under `/workspace/studio-model-packs`
(outside the git work tree). Feature code must not invent a second
downloader.

It does not invent a different model family, an `rnnoise@1.0.0` pack id,
or a Studio production publisher root or signing keys (Increment 3.74:
the DEV trusted-signature map is not a production publisher root). It
does not start Demucs, SAM, LaMa, Qwen, Kokoro, CosyVoice, ACE-Step,
Stable Audio, YuE, RealESRGAN, or any video provider pack. It does not
open paid APIs or paid cloud jobs. I-046 `requestCloudAsr` stays
`TOOL_NOT_ALLOWED` and is not opened. A missing local model is not
auto-promoted to a paid cloud job (s8u). Manual editing stays possible
when a pack is missing (ADR 0237). It does not merge to main, does not
change `user_version` (stays 9), does not touch `LICENSE.core`, and
does not commit weight files.

V-009 remainingAcceptance is unmet. No official Linux whisper.cpp /
`whisper-cli` runtime, `tools/spikes/asr/run_probe.py`, or
`tests/audio/asr_gold/` fixtures exist in this checkout, so this
increment does not invent a run-Whisper product surface or a fake
runtime success, and does not mark V-009 or I-046 complete.

## P2 — official pinned artifact

s8o: “Whisper base多语权重＋whisper.cpp，代码/权重MIT证据分列”.
s8r: Whisper base is 16k mono f32[-1,1] → whisper.cpp's own PCM-to-mel;
base is 80 mel bands; 30s window / 29s step. The official whisper.cpp
`models/download-ggml-model.sh base` script (not `base.en`) downloads
the pre-converted multilingual ggml from:

- URL: `https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-base.bin`
- filename: `ggml-base.bin`
- size: `147951465` bytes
- sha256: `60ed5bc3dd14eea856493d334349b405782ddcaf0028d4b5df4088345fba2efe`

The URL, filename, size, and sha256 were taken from the official
Hugging Face LFS pointer / `X-Linked-ETag` for
`ggerganov/whisper.cpp` `ggml-base.bin` and independently confirmed
with a HEAD of the resolve URL on 2026-11-30 (Asia/Shanghai). After
install through `ModelPackInstaller`, the on-disk sha256 matched this
pin. The whisper.cpp `models/README.md` table SHA for `base` is the
historical SHA-1 `465707469ff3a37a2b9b8d8f89f2f99de7299dac`; production
verify uses the SHA-256 digest above, not that SHA-1.

## P3 — production verify and license evidence

Production verify is the pinned official upstream digest and size, plus
recorded license evidence. It is not a Studio signature. A DEV
`trustedSignatures` map must not be used as a production publisher root
and must not be filled with a forged Studio signature for this pack.

License evidence is recorded separately for code and weights, as s8o
requires:

- Weights MIT: `https://raw.githubusercontent.com/openai/whisper/main/LICENSE`
  (sha256 `b5d65a59060e68c4ff940e1eddfa6f94b2d68fdf58ed7f4dd57721c997e35e9d`)
- Code MIT: `https://raw.githubusercontent.com/ggml-org/whisper.cpp/master/LICENSE`
  (sha256 `94f29bbed6a22c35b992c5c6ebf0e7c92f13b836b90f36f461c9cf2f0f1d010d`)
- Hugging Face card for the ggml conversion declares `license: mit`.

Commercial-grant evidence is not recorded. Manifest license status stays
`unknown` / missing commercial grant, with `allow_with_warning` per s1c /
s8o (`LICENSE_EVIDENCE_MISSING`). `grantRef` stays null. The pack is not
marked “already licensed/granted”.

Untrusted pickle / YAML `!new` / `trust_remote_code` remain a hard
security gate. The official payload kind is `ggml`.

## P4 — shared module additions

All of the following live in `packages/studio_model_install` and are
reused by the generic installer. Feature code must not invent a second
downloader.

- `FilesystemModelPackStore` — durable staging / installed / isolated
  layout under a pack root outside the git work tree. Recommended root:
  `/workspace/studio-model-packs`.
- `HttpRangeModelPackTransport` — sliced HTTP Range requests, preserving
  the Range header across redirects.
- `ModelPackInstaller.uninstall` — removes an installed pack or one
  version, for the later disk policy. This increment does not uninstall
  the installed whisper pack.
- `ModelPackVerifyKind.upstreamDigest` — official production verify
  against `officialStudioPackPins`. DEV installs keep
  `devTrustedSignature`.
- `installOfficialPack` and
  `packages/studio_model_install/bin/install_official_pack.dart` —
  install one pinned official pack through the shared module.

Disk-insufficient still isolates the pack and keeps any previous
version (`MODEL_PACK_DISK_INSUFFICIENT`). A safe reserve is left on the
filesystem store. This increment downloaded only `whisper-base@1.0.0`.

## P5 — deferred

A real whisper.cpp / `whisper-cli` runtime, V-009 CER/WER, word-timestamp
median error, silence/music 20-segment hallucination review, noise
grouping, human listening scores, I-016–I-019 hardware ports,
physical-device qualification, typography, cross-device v1.7/v1.8,
I-013 leftover re-wrapping, schema v10, I-004 attach, and every
later model pack remain out of this slice. I-046 stays partial. V-009
stays blocked. Counts stay 0/62/12/13. T-4 and the overall program stay
unfinished.
