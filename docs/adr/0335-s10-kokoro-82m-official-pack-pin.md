# ADR 0335 — Official kokoro-82m@1.0.0 pin and upstream-digest verify

## Status

Accepted for Increment 4.52. Owner grant t189u / t190u authorizes
downloading official model weights and advancing one model and one
feature at a time, uninstalling an earlier pack if cloud disk is
insufficient. This uses the shared `studio_model_install` module
already landed in Increment 4.45. It does not authorize opening paid
APIs or paid cloud jobs, merging to main, marking real-inference /
real-device / store-release / paid-API acceptance as passed without
meeting official remainingAcceptance, inventing unrelated product
surfaces, downloading every pack at once, or committing weight files
into git. It does not invent `rnnoise@1.0.0`. It does not invent a
new SCUNet Studio pack id. It does not continue RealESRGAN / SCUNet /
video leftovers already closed as implementable in Increment 4.51, and
does not continue Demucs or Whisper leftovers.

## Decision

The next official pack is `kokoro-82m@1.0.0` (s8o / s8s / s10), the
official hexgrad/Kokoro-82M v1.0 checkpoint, not `kokoro-v0_19.pth`,
not an unofficial or third-party quantization, and not the sherpa-onnx
`kokoro-multi-lang-v1_0` example tarball (s8s: that official example
packs espeak-ng-data; eSpeak GPL is not covered by Kokoro Apache, and
a closed-source mobile build must not copy that pack as-is). s8s
requires model / voices.bin / tokens / lexicon to be pinned for a
runtime; this increment pins the official upstream `.pth`, not a
converted sherpa archive and not a G2P frontend. The already-installed
`whisper-base@1.0.0`, `demucs-htdemucs@1.0.0`, and
`realesrgan-x4plus@1.0.0` packs are kept; cloud disk is sufficient, so
no earlier pack is uninstalled.

The official artifact, independently confirmed on 2026-11-30
(Asia/Shanghai) from the official Hugging Face LFS pointer, from a
HEAD of the official resolve URL (`X-Linked-Size: 327212226`,
`X-Linked-ETag:
"496dba118d1a58f5f3db2efc88dbdc216e0483fc89fe6e47ee1f2c53f18ad1e4"`,
final `Content-Length: 327212226`), and from the official model card
SHA-256 for v1.0, is:

- URL: `https://huggingface.co/hexgrad/Kokoro-82M/resolve/main/kokoro-v1_0.pth`
- filename: `kokoro-v1_0.pth`
- size: `327212226` bytes
- sha256: `496dba118d1a58f5f3db2efc88dbdc216e0483fc89fe6e47ee1f2c53f18ad1e4`
- sourceRevision: hexgrad/Kokoro-82M
  `41e5892b9d8b43e56fc560f892312a328a410973`

Production verify is the full pinned official upstream digest and
size, plus recorded Apache-2.0 project license evidence. The DEV
trusted-signature map is not a production publisher root
(Increment 3.74) and is not filled with a forged Studio signature.
Missing commercial-grant evidence stays `unknown` / missing with
`allow_with_warning` per s1c / 1C. The pack is not marked already
licensed or granted, and `grantRef` is not minted.

Install goes through the shared generic module
`packages/studio_model_install`. Feature code must not invent a second
downloader. The pack root is outside the git work tree
(`/workspace/studio-model-packs`). Weight files, including `*.pth`, are
not git-added. The official payload kind is `torch-pth`. Install
verifies the pinned digest and does not unpickle the checkpoint.
Untrusted `payloadKind` `pickle` / YAML `!new` / `trust_remote_code`
remain refused.

Manual editing stays possible when a pack is missing (ADR 0237). A
missing local model is not auto-promoted to a paid cloud job (s8u).
Missing pack is `MODEL_NOT_INSTALLED`; missing runtime is
`MODEL_ABI_UNVERIFIED`. TTS is not singing. `user_version` stays 9.
`LICENSE.core` is not touched. Typography, cross-device v1.7/v1.8,
schema v10, I-004 attach, source-interval crop, MP4 burn-in, I-043
SAM/LaMa, I-044 SAM2, paid APIs, CosyVoice, and later packs are not
started.

V-014 official remainingAcceptance stays exactly: 「净文本回识别CER目标≤10%且人工可懂度中位≥4/5；拼接无NaN/clip；未知音素明确报错；离线网络请求=0。」
This increment does not invent a Linux Kokoro run path, a G2P
frontend, or a fake TTS engine, and does not report a fake runtime
success. CER, human intelligibility median, and NaN/clip pass/fail
results are not invented. V-014 stays planned. I-049 stays partial.

## Consequences

`kokoro-82m@1.0.0` can be downloaded, sha256-verified, installed, and
uninstalled through the shared module. This is not a Kokoro inference
runtime. V-014 still requires a real offline TTS frontend / 24k run
path and the official remainingAcceptance measurements, including a
human intelligibility median, that this increment does not invent.
87-task counts stay 0 complete / 62 partial / 12 planned / 13 blocked.

## Evidence

`docs/implementation/evidence/s10-kokoro-82m-official-pack-v1/`.

## Follow-up

The next increment may officialize the already-planned s8s Linux Kokoro
run path and reviewed G2P frontend now that this pack is installed, or
take the next already-official pack and feature, one at a time, and
may uninstall a pack if disk is insufficient. Do not invent a V-014
pass. Do not invent unmet human/qa gates. Do not invent a fake TTS
engine. Do not open a paid API. Do not auto-promote a missing local
model to a paid cloud job. Do not claim TTS is singing. Do not copy
espeak-ng-data as if Kokoro Apache covered it. Do not invent
`rnnoise@1.0.0`. Do not invent a new SCUNet Studio pack id. Do not
mark V-014 or I-049 complete until official remainingAcceptance is
actually met. Do not merge to main. Do not commit weights. Do not
continue inventing RealESRGAN / SCUNet / video, Demucs, or Whisper
leftovers.
