# s10 official realesrgan-x4plus@1.0.0 pack pin and install v1 (Increment 4.50)

Status: official PLAN plus an implementation slice.
Base `6079eeb13fc8ce132fbab1aff0cde20f3cb99e7c` was clean and matched
origin/feat/studio-foundation-20261125 before editing. Owner grant t189u /
t190u authorizes downloading official model weights, one model and one
feature at a time, and uninstalling an earlier pack if cloud disk is
insufficient. Increment 4.49 finished the implementable Linux slice of
Demucs / V-010 objective clauses on this host; this increment does the
next already-official pack: `realesrgan-x4plus@1.0.0` for I-048 / V-013.
It is not V-013 qualification by itself, not a license grant, and not a
Studio production publisher root.

## P1 — scope and non-claims

This increment officializes the already-named s8o / s8t / s10 pack
`realesrgan-x4plus@1.0.0` as a pinned official upstream artifact and
installs that one pack under `/workspace/studio-model-packs` (outside
the git work tree) through the shared generic module
`packages/studio_model_install` landed in Increment 4.45. Feature code
must not invent a second downloader. Production verify is the pinned
official upstream digest, not a forged Studio signature.

It does not invent a different model family, an `rnnoise@1.0.0` pack
id, a new SCUNet Studio pack id, `RealESRGAN_x4plus_anime_6B`,
`realesr-general-x4v3`, an unofficial or third-party quantization, or
a Studio production publisher root or signing keys. It does not start
SAM, LaMa, SAM2, Qwen, Kokoro, CosyVoice, ACE-Step, Stable Audio, or
YuE. It does not continue inventing Demucs or Whisper leftovers. It
does not open paid APIs or paid cloud jobs. A missing local model is
not auto-promoted to a paid cloud job (s8u). Manual editing stays
possible when a pack is missing (ADR 0237). It does not merge to main,
does not change `user_version` (stays 9), does not touch
`LICENSE.core`, and does not commit weight files. Already-installed
`whisper-base@1.0.0` and `demucs-htdemucs@1.0.0` are kept; disk was
sufficient, so no earlier pack was uninstalled.

V-013 official remainingAcceptance stays exactly: 「合成tile接缝目标≤2/255；静止patch帧间归一RMS目标≤0.03；文字/水印不得无提示替换；失败帧候选不能自动应用。」
Tile-seam, still-patch inter-frame RMS, and watermark/text
measurements are not invented. Frozen I-048 tests and Increment 4.29
remainingAcceptance strings are not rewritten.
I-033 「真实资金对账仍未打开」 and 「不代表许可grant」 are kept.
I-010, V-009, I-046, V-010, and I-047 remaining fields are not touched.
I-004 attach and source-interval crop / MP4 burn-in stay closed.

## P2 — official pinned artifact

s8o: “RealESRGAN_x4plus官方模型/项目BSD-3-Clause，ncnn BSD-3-Clause，走官方Real-ESRGAN-ncnn-vulkan转换路线”; “SR图片ncnn CPU/Vulkan目标，视频逐帧有闪烁风险。iOS CPU、MoltenVK另验，不宣称ncnn直接Metal零拷贝。”
s8t: RealESRGAN_x4plus is RRDB x4; RGB f32[1,3,H,W][0,1]→[1,3,4H,4W];
ncnn input names / channel order must be verified from the official
conversion pack; do not feed OpenCV BGR as RGB; scale 4 is not new
fact / real texture recovery; a 2x delivery may be a deterministic
downsample of the x4 candidate and must not relabel the model as
native x2.

The official pretrained checkpoint is the v0.1.0 GitHub release asset
`RealESRGAN_x4plus.pth`, still named by the official v0.3.0 README
(`fa4c8a03ae3dbc9ea6ed471a6ab5da94ac15c2ea`):

- URL: `https://github.com/xinntao/Real-ESRGAN/releases/download/v0.1.0/RealESRGAN_x4plus.pth`
- filename: `RealESRGAN_x4plus.pth`
- size: `67040989` bytes
- sha256: `4fa0d38905f75ac06eb49a7951b426670021be3018265fd191d2125df9d682f1`
- sourceRevision: xinntao/Real-ESRGAN v0.1.0
  `4c05b20cb30aded73ed3731848a9fbbf70c7c0ac`

The URL, filename, and size were taken from that official release and
independently confirmed with a HEAD of the official object on
2026-11-30 (Asia/Shanghai) (`Content-Length: 67040989`) and the
GitHub releases API (`size: 67040989`). Production verify uses the
full SHA-256 digest above. After install through `ModelPackInstaller`,
the on-disk sha256 must match this pin. This pin is the official
upstream `.pth`, not a converted ncnn archive and not an old portable
executable zip (s6b: those portable builds are not the Studio app
maintenance policy).

## P3 — production verify and license evidence

Production verify is the pinned official upstream digest and size, plus
recorded BSD-3-Clause project license evidence. It is not a Studio
signature. A DEV `trustedSignatures` map must not be used as a
production publisher root and must not be filled with a forged Studio
signature for this pack.

License evidence is the official xinntao/Real-ESRGAN BSD-3-Clause
project license, bound to the official RealESRGAN_x4plus model source
as s8o requires. The v0.1.0 tag does not contain a LICENSE file;
LICENSE was added in `0573f32dd04a6ff9dbafff67df23f808dffc8811`
(2021-07-25) and is identical at v0.3.0 and master:

- Project BSD-3-Clause: `https://raw.githubusercontent.com/xinntao/Real-ESRGAN/v0.3.0/LICENSE`
  (sha256 `4a699ec4863d96a91fc265948a0c90033f7e8735d515524dcf3444736406e0c2`)
  The same text is at `master`.

Commercial-grant evidence is not recorded. Manifest license status stays
`unknown` / missing commercial grant, with `allow_with_warning` per s1c /
s8o (`LICENSE_EVIDENCE_MISSING`). `grantRef` stays null. The pack is not
marked “already licensed/granted”. Historical public discussion of other
weights (including x4v3) is not treated as a grant or as a ban of this
`RealESRGAN_x4plus` checkpoint.

Untrusted pickle / YAML `!new` / `trust_remote_code` remain a hard
security gate. The official payload kind is `torch-pth` (the upstream
Torch `.pth` checkpoint, observed as zip-serialized). Install verifies
the pinned digest and does not unpickle. Declaring `payloadKind`
`pickle` remains refused.

## P4 — shared module reuse

All install / verify / uninstall paths reuse
`packages/studio_model_install`. This increment adds the official pin
`officialRealesrganX4plusPin` to `officialStudioPackPins` and installs
through `installOfficialPack` /
`packages/studio_model_install/bin/install_official_pack.dart`. It does
not invent a second filesystem store or HTTP transport.

Disk-insufficient still isolates the pack and keeps any previous
version (`MODEL_PACK_DISK_INSUFFICIENT`). This increment downloaded
only `realesrgan-x4plus@1.0.0` and did not uninstall
`whisper-base@1.0.0` or `demucs-htdemucs@1.0.0`.

## P5 — deferred

A real Linux/ncnn RealESRGAN inference runtime, V-013 tile-seam,
still-patch inter-frame RMS, watermark/text measurements, typography,
cross-device v1.7/v1.8, I-013 leftover re-wrapping, schema v10, I-004
attach, source-interval crop, MP4 burn-in, I-043 SAM/LaMa, I-044 SAM2,
and every later model pack remain out of this slice. This increment
does not invent a run-RealESRGAN product surface or a fake runtime
success, does not claim video frame-by-frame is flicker-free, does not
claim ncnn direct Metal zero-copy, and does not claim magnification
equals new real detail. I-048 stays partial. V-013 stays blocked.
Counts stay 0/62/12/13. T-4 and the overall program stay unfinished.
