# ADR 0337 — Official cosyvoice2-0.5b@1.0.0 pin and upstream-digest verify

## Status

Accepted for Increment 4.54. Owner grant t189u / t190u authorizes
downloading official model weights and advancing one model and one
feature at a time, uninstalling an earlier pack if cloud disk is
insufficient. This uses the shared `studio_model_install` module
already landed in Increment 4.45. It does not authorize opening paid
APIs or paid cloud jobs, merging to main, marking real-inference /
real-device / store-release / paid-API acceptance as passed without
meeting official remainingAcceptance, inventing unrelated product
surfaces, downloading every pack at once, or committing weight files
into git. It does not invent `rnnoise@1.0.0`. It does not invent a
new SCUNet Studio pack id. It does not invent a CosyVoice3 or
OpenVoiceV2 Studio pack id. It does not continue Kokoro leftovers
already closed as implementable in Increment 4.53, and does not
continue RealESRGAN / SCUNet / video, Demucs, or Whisper leftovers.

## Decision

The next official pack is `cosyvoice2-0.5b@1.0.0` (s8o / s8s / s8u /
s10), the official FunAudioLLM/CosyVoice2-0.5B snapshot named by the
official model card, not an unofficial or third-party quantization,
not CosyVoice-ttsfrd (a separate optional official resource; wetext is
the official default when it is absent), and not CosyVoice3 or
OpenVoiceV2. The official upstream install is
`huggingface_hub.snapshot_download('FunAudioLLM/CosyVoice2-0.5B')`.
The already-installed `whisper-base@1.0.0`, `demucs-htdemucs@1.0.0`,
`realesrgan-x4plus@1.0.0`, and `kokoro-82m@1.0.0` packs are kept;
cloud disk is sufficient, so no earlier pack is uninstalled.

The official snapshot, independently confirmed on 2026-11-30
(Asia/Shanghai) from the official Hugging Face tree / LFS pointers at
commit `eec1ae6c79877dbd9379285cf8789c9e0879293d`, from content
hashes of official non-LFS files, and from HEAD `Content-Length`
values of official resolve URLs, is:

- URL: `https://huggingface.co/FunAudioLLM/CosyVoice2-0.5B`
- snapshot directory name: `CosyVoice2-0.5B`
- total size: `4856505002` bytes (19 official files)
- pack catalog sha256:
  `d82d9ed7aa77ad8735da7c06b7a28a98d679078b415c43496cf8954fb69353b5`
- sourceRevision: FunAudioLLM/CosyVoice2-0.5B
  `eec1ae6c79877dbd9379285cf8789c9e0879293d`

Production verify is each official file's full pinned upstream digest
and size, plus recorded Apache-2.0 project license evidence. Hugging
Face Xet CDN ETags are not the payload sha256. The pack catalog digest
is derived only from official file digests and is not a Studio
signature. The DEV trusted-signature map is not a production publisher
root (Increment 3.74) and is not filled with a forged Studio
signature. Missing commercial-grant evidence stays `unknown` / missing
with `allow_with_warning` per s1c / 1C. The pack is not marked already
licensed or granted, and `grantRef` is not minted.

Install goes through the shared generic module
`packages/studio_model_install`. Feature code must not invent a second
downloader. The pack root is outside the git work tree
(`/workspace/studio-model-packs`). Weight files, including `*.pt`,
`*.pth`, `*.onnx`, and `*.safetensors`, are not git-added. The official
pack payload kind is `official-snapshot`. Install verifies the pinned
digests and does not unpickle checkpoints. Untrusted `payloadKind`
`pickle` / YAML `!new` / `trust_remote_code` remain refused. Official
yaml is stored and not evaluated.

Manual editing stays possible when a pack is missing (ADR 0237). A
missing local model is not auto-promoted to a paid cloud job (s8u).
Missing pack is `MODEL_NOT_INSTALLED`; missing runtime is
`MODEL_ABI_UNVERIFIED`. TTS is not singing. `user_version` stays 9.
`LICENSE.core` is not touched. Typography, cross-device v1.7/v1.8,
schema v10, I-004 attach, source-interval crop, MP4 burn-in, I-043
SAM/LaMa, I-044 SAM2, paid APIs, Kokoro leftovers, and later packs
are not started.

V-015 official remainingAcceptance stays exactly: 「可懂度/主观相似度中位目标≥3.5/5；未授权/已撤销输入执行=0；撤销后新生成与缓存命中=0；不得日志泄embedding。」
This increment does not invent a Linux CosyVoice2 run path or a fake
TTS or clone engine, and does not report a fake runtime success. A
human intelligibility or similarity median and official Chinese gold
are not invented. V-015 stays blocked. I-050 stays partial.

## Consequences

`cosyvoice2-0.5b@1.0.0` can be downloaded, sha256-verified, installed,
and uninstalled through the shared module. This is not a CosyVoice
inference runtime. V-015 still requires a real authorized-clone run
path and the official remainingAcceptance measurements, including a
human intelligibility / similarity median, that this increment does
not invent. 87-task counts stay 0 complete / 62 partial / 12 planned /
13 blocked.

## Evidence

`docs/implementation/evidence/s10-cosyvoice2-0.5b-official-pack-v1/`.

## Follow-up

The next increment may officialize the already-planned s8s Linux
CosyVoice2 run path now that this pack is installed, or take the next
already-official pack and feature, one at a time, and may uninstall a
pack if disk is insufficient. Do not invent a V-015 pass. Do not
invent a human intelligibility or similarity median or official
Chinese gold. Do not invent a fake TTS or clone engine. Do not open a
paid API. Do not auto-promote a missing local model to a paid cloud
job. Do not claim TTS is singing. Do not include CosyVoice-ttsfrd as
if CosyVoice Apache covered it. Do not invent `rnnoise@1.0.0`. Do not
invent a new SCUNet Studio pack id. Do not invent a CosyVoice3 or
OpenVoiceV2 Studio pack id. Do not mark V-015 or I-050 complete until
official remainingAcceptance is actually met. Do not merge to main.
Do not commit weights. Do not continue inventing Kokoro leftovers,
RealESRGAN / SCUNet / video, Demucs, or Whisper leftovers.
