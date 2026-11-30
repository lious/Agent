# s10 official kokoro-82m@1.0.0 pack pin and install v1 (Increment 4.52)

Status: official PLAN plus an implementation slice.
Base `ccc8779f7b9b0c5f9a24032b5ca6a6d9d5c49978` was clean and matched
origin/feat/studio-foundation-20261125 before editing. Owner grant t189u /
t190u authorizes downloading official model weights, one model and one
feature at a time, and uninstalling an earlier pack if cloud disk is
insufficient. Increment 4.51 finished the implementable Linux image-SR
slice of RealESRGAN / V-013 objective clauses on this host; this
increment does the next already-official pack: `kokoro-82m@1.0.0` for
I-049 / V-014. It is not V-014 qualification by itself, not a license
grant, and not a Studio production publisher root.

## P1 — scope and non-claims

This increment officializes the already-named s8o / s8s / s10 pack
`kokoro-82m@1.0.0` as a pinned official upstream artifact and
installs that one pack under `/workspace/studio-model-packs` (outside
the git work tree) through the shared generic module
`packages/studio_model_install` landed in Increment 4.45. Feature code
must not invent a second downloader. Production verify is the pinned
official upstream digest, not a forged Studio signature.

It does not invent a different model family, an `rnnoise@1.0.0` pack
id, a new SCUNet Studio pack id, `kokoro-v0_19.pth`, an unofficial or
third-party ONNX/GGUF quantization, a sherpa-onnx
`kokoro-multi-lang-v1_0` Studio pack, a fake TTS engine, or a Studio
production publisher root or signing keys. It does not start SAM,
LaMa, SAM2, Qwen, CosyVoice, ACE-Step, Stable Audio, or YuE. It does
not continue inventing RealESRGAN / SCUNet / video, Demucs, or Whisper
leftovers. It does not open paid APIs or paid cloud jobs. A missing
local model is not auto-promoted to a paid cloud job (s8u). Manual
editing stays possible when a pack is missing (ADR 0237). It does not
merge to main, does not change `user_version` (stays 9), does not touch
`LICENSE.core`, and does not commit weight files. Already-installed
`whisper-base@1.0.0`, `demucs-htdemucs@1.0.0`, and
`realesrgan-x4plus@1.0.0` are kept; disk was sufficient, so no earlier
pack was uninstalled.

V-014 official remainingAcceptance stays exactly: 「净文本回识别CER目标≤10%且人工可懂度中位≥4/5；拼接无NaN/clip；未知音素明确报错；离线网络请求=0。」
CER, human intelligibility median, and NaN/clip measurements are not
invented. Frozen I-049 tests and Increment 4.29 remainingAcceptance
strings are not rewritten.
I-033 「真实资金对账仍未打开」 and 「不代表许可grant」 are kept.
I-010, V-009, I-046, V-010, I-047, V-013, and I-048 remaining fields
are not touched. I-004 attach and typography / XD v1.8 / schema v10
stay closed. TTS is not claimed as singing.

## P2 — official pinned artifact

s8o: “Kokoro-82M v1.0 Apache-2.0为轻TTS默认候选”; “手机Kokoro需音素/依赖/资源gate；未通过可显式用OS已下载离线voice。”
s8s: official code/weights are Apache-2.0 with 24k mono output; the
model selects a pretrained voice and is not zero-shot cloning;
sherpa-onnx official `kokoro-multi-lang-v1_0` supports Chinese and
English and must not be extrapolated to every language; a runtime must
pin model / voices.bin / tokens / lexicon; official sherpa examples
pack espeak-ng-data, and eSpeak GPL is not covered by Kokoro Apache;
a closed-source mobile build must not copy that pack as-is.
s8u / s6b name the official weights at
https://huggingface.co/hexgrad/Kokoro-82M.

The official pretrained checkpoint is `kokoro-v1_0.pth` on that
official Hugging Face card. The weight was first published in
Hugging Face commit `41e5892b9d8b43e56fc560f892312a328a410973`, and
current main `f3ff3571791e39611d31c381e3a41a3af07b4987` still has the
same LFS oid:

- URL: `https://huggingface.co/hexgrad/Kokoro-82M/resolve/main/kokoro-v1_0.pth`
- filename: `kokoro-v1_0.pth`
- size: `327212226` bytes
- sha256: `496dba118d1a58f5f3db2efc88dbdc216e0483fc89fe6e47ee1f2c53f18ad1e4`
- sourceRevision: hexgrad/Kokoro-82M
  `41e5892b9d8b43e56fc560f892312a328a410973`

The URL, filename, and size were taken from the official Hugging Face
LFS pointer and independently confirmed with a HEAD of the official
resolve URL on 2026-11-30 (Asia/Shanghai) (`X-Linked-Size: 327212226`,
`X-Linked-ETag:
"496dba118d1a58f5f3db2efc88dbdc216e0483fc89fe6e47ee1f2c53f18ad1e4"`,
final `Content-Length: 327212226`). The official model card publishes
the same full SHA-256 for v1.0. Production verify uses the full
SHA-256 digest above. After install through `ModelPackInstaller`, the
on-disk sha256 must match this pin. This pin is the official upstream
`.pth`, not a sherpa-onnx archive, not espeak-ng-data, and not an
unofficial quantization. Official pretrained voice tensors live in the
same Hugging Face repo under `voices/*.pt` and are not a second Studio
pack id; s8s runtime pins for voices.bin / tokens / lexicon remain a
later runtime concern.

## P3 — production verify and license evidence

Production verify is the pinned official upstream digest and size, plus
recorded Apache-2.0 project license evidence. It is not a Studio
signature. A DEV `trustedSignatures` map must not be used as a
production publisher root and must not be filled with a forged Studio
signature for this pack.

License evidence is the official hexgrad/kokoro Apache-2.0 project
license, bound to the official Kokoro-82M v1.0 weight source as s8o /
s8s require. The code repository has no git tags. The LICENSE text at
main `dfb907a02bba8152ca444717ca5d78747ccb4bec` is identical to the
initial commit `c5a6658a43c3cdbea4d6d062d929dad6cbdf9fb9`:

- Project Apache-2.0: `https://raw.githubusercontent.com/hexgrad/kokoro/dfb907a02bba8152ca444717ca5d78747ccb4bec/LICENSE`
  (sha256 `c71d239df91726fc519c6eb72d318ec65820627232b2f796219e87dcf35d0ab4`)

Commercial-grant evidence is not recorded. Manifest license status stays
`unknown` / missing commercial grant, with `allow_with_warning` per s1c /
s8o (`LICENSE_EVIDENCE_MISSING`). `grantRef` stays null. The pack is not
marked “already licensed/granted”. The G2P / eSpeak GPL fact described
in s8s is a runtime frontend issue; this increment does not copy
espeak-ng-data and does not claim process isolation waives GPL.

Untrusted pickle / YAML `!new` / `trust_remote_code` remain a hard
security gate. The official payload kind is `torch-pth` (the upstream
Torch `.pth` checkpoint). Install verifies the pinned digest and does
not unpickle. Declaring `payloadKind` `pickle` remains refused.

## P4 — shared module reuse

All install / verify / uninstall paths reuse
`packages/studio_model_install`. This increment adds the official pin
`officialKokoro82mPin` to `officialStudioPackPins` and installs
through `installOfficialPack` /
`packages/studio_model_install/bin/install_official_pack.dart`. It does
not invent a second filesystem store or HTTP transport.

Disk-insufficient still isolates the pack and keeps any previous
version (`MODEL_PACK_DISK_INSUFFICIENT`). This increment downloaded
only `kokoro-82m@1.0.0` and did not uninstall `whisper-base@1.0.0`,
`demucs-htdemucs@1.0.0`, or `realesrgan-x4plus@1.0.0`. Missing pack is
`MODEL_NOT_INSTALLED`; missing runtime is `MODEL_ABI_UNVERIFIED`.

## P5 — deferred

A real Linux Kokoro inference runtime, a reviewed G2P / dictionary /
phoneme frontend, V-014 CER / intelligibility / NaN-clip /
offline-network measurements, typography, cross-device v1.7/v1.8,
I-013 leftover re-wrapping, schema v10, I-004 attach, source-interval
crop, MP4 burn-in, I-043 SAM/LaMa, I-044 SAM2, CosyVoice, and every
later model pack remain out of this slice. This increment does not
invent a run-Kokoro product surface or a fake TTS engine, does not
open a paid API, does not auto-promote a missing local model to a paid
cloud job, and does not claim TTS is singing. I-049 stays partial.
V-014 stays planned. Counts stay 0/62/12/13. T-4 and the overall
program stay unfinished.
