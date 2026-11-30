# ADR 0333 — Official realesrgan-x4plus@1.0.0 pin and upstream-digest verify

## Status

Accepted for Increment 4.50. Owner grant t189u / t190u authorizes
downloading official model weights and advancing one model and one
feature at a time, uninstalling an earlier pack if cloud disk is
insufficient. This uses the shared `studio_model_install` module
already landed in Increment 4.45. It does not authorize opening paid
APIs or paid cloud jobs, merging to main, marking real-inference /
real-device / store-release / paid-API acceptance as passed without
meeting official remainingAcceptance, inventing unrelated product
surfaces, downloading every pack at once, or committing weight files
into git. It does not invent `rnnoise@1.0.0`. It does not invent a
new SCUNet Studio pack id. It does not continue Demucs or Whisper
leftovers already closed as implementable in Increment 4.47–4.49.

## Decision

The next official pack is `realesrgan-x4plus@1.0.0` (s8o / s8t / s10),
the official xinntao/Real-ESRGAN `RealESRGAN_x4plus` color x4 RRDB
checkpoint, not `RealESRGAN_x4plus_anime_6B`, not
`realesr-general-x4v3`, and not an unofficial or third-party
quantization. s8o names the official Real-ESRGAN-ncnn-vulkan
conversion route for the image SR ncnn CPU/Vulkan target; this
increment pins the official upstream `.pth`, not a converted ncnn
archive and not an old portable executable zip (s6b: those portable
builds are not the Studio app maintenance policy). The already-installed
`whisper-base@1.0.0` and `demucs-htdemucs@1.0.0` packs are kept; cloud
disk is sufficient, so no earlier pack is uninstalled.

The official artifact, independently confirmed on 2026-11-30
(Asia/Shanghai) from the official v0.1.0 GitHub release asset list,
from a HEAD of the official release URL (`Content-Length: 67040989`),
from the GitHub releases API (`size: 67040989`), and still named by
the official v0.3.0 README
(`fa4c8a03ae3dbc9ea6ed471a6ab5da94ac15c2ea`), is:

- URL: `https://github.com/xinntao/Real-ESRGAN/releases/download/v0.1.0/RealESRGAN_x4plus.pth`
- filename: `RealESRGAN_x4plus.pth`
- size: `67040989` bytes
- sha256: `4fa0d38905f75ac06eb49a7951b426670021be3018265fd191d2125df9d682f1`
- sourceRevision: xinntao/Real-ESRGAN v0.1.0
  `4c05b20cb30aded73ed3731848a9fbbf70c7c0ac`

Production verify is the full pinned official upstream digest and
size, plus recorded BSD-3-Clause project license evidence. The DEV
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
`MODEL_ABI_UNVERIFIED`. `V013_GATE_UNMET` must not auto-accept.
Image qualification does not release video (`VIDEO_GATE_INDEPENDENT`).
Failed frames must not be auto-applied. Watermark/text warnings must
not be dropped (`WATERMARK_WARNING_REQUIRED`); copyright watermarks
stay `RIGHTS_FORBIDDEN`. Full-film resident RAM is forbidden.
Magnification is not claimed as new real detail. `user_version` stays
9. `LICENSE.core` is not touched. Typography, cross-device v1.7/v1.8,
schema v10, I-004 attach, source-interval crop, MP4 burn-in, I-043
SAM/LaMa, I-044 SAM2, paid APIs, and later packs are not started.

V-013 official remainingAcceptance stays exactly: 「合成tile接缝目标≤2/255；静止patch帧间归一RMS目标≤0.03；文字/水印不得无提示替换；失败帧候选不能自动应用。」
This increment does not invent a Linux/ncnn run path or report a
fake runtime success. Tile-seam, still-patch inter-frame RMS, and
watermark/text pass/fail results are not invented. V-013 stays
blocked. I-048 stays partial.

## Consequences

`realesrgan-x4plus@1.0.0` can be downloaded, sha256-verified, installed,
and uninstalled through the shared module. This is not a RealESRGAN or
ncnn inference runtime. V-013 still requires a real image SR ncnn
CPU/Vulkan run path and the official remainingAcceptance measurements
that this increment does not invent. 87-task counts stay 0 complete /
62 partial / 12 planned / 13 blocked.

## Evidence

`docs/implementation/evidence/s10-realesrgan-x4plus-official-pack-v1/`.

## Follow-up

The next increment may officialize the already-planned s8o Linux/ncnn
image SR run path now that this pack is installed, or take the next
already-official pack and feature, one at a time, and may uninstall a
pack if disk is insufficient. Do not invent a V-013 pass. Do not claim
video frame-by-frame is flicker-free. Do not claim ncnn direct Metal
zero-copy. Do not claim magnification equals new real detail. Do not
invent `rnnoise@1.0.0`. Do not invent a new SCUNet Studio pack id.
Do not mark V-013 or I-048 complete until official remainingAcceptance
is actually met. Do not open paid APIs. Do not merge to main. Do not
commit weights. Do not continue inventing Demucs or Whisper leftovers.
