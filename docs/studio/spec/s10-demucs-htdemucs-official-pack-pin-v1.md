# s10 official demucs-htdemucs@1.0.0 pack pin and install v1 (Increment 4.48)

Status: official PLAN plus an implementation slice.
Base `44b481a6fbbf7ecd9f47efd98b4168e25d00b43a` was clean and matched
origin/feat/studio-foundation-20261125 before editing. Owner grant t189u /
t190u authorizes downloading official model weights, one model and one
feature at a time, and uninstalling an earlier pack if cloud disk is
insufficient. Increment 4.47 finished the implementable Linux/Web slice
of Whisper / V-009; this increment does the next already-official pack:
`demucs-htdemucs@1.0.0` for I-047 / V-010. It is not V-010 qualification
by itself, not a license grant, and not a Studio production publisher
root.

## P1 — scope and non-claims

This increment officializes the already-named s8o / s8r / s10 pack
`demucs-htdemucs@1.0.0` as a pinned official upstream artifact and
installs that one pack under `/workspace/studio-model-packs` (outside
the git work tree) through the shared generic module
`packages/studio_model_install` landed in Increment 4.45. Feature code
must not invent a second downloader. Production verify is the pinned
official upstream digest, not a forged Studio signature.

It does not invent a different model family, an `rnnoise@1.0.0` pack
id, the `htdemucs_ft` four-model pack, or a Studio production publisher
root or signing keys. It does not start SAM, LaMa, Qwen, Kokoro,
CosyVoice, ACE-Step, Stable Audio, YuE, RealESRGAN, or any video
provider pack. It does not continue inventing Whisper leftovers. It
does not open paid APIs or paid cloud jobs. A missing local model is
not auto-promoted to a paid cloud job (s8u). Manual editing stays
possible when a pack is missing (ADR 0237). It does not merge to main,
does not change `user_version` (stays 9), does not touch
`LICENSE.core`, and does not commit weight files. Already-installed
`whisper-base@1.0.0` is kept; disk was sufficient, so no earlier pack
was uninstalled.

V-010 official remainingAcceptance stays exactly: 「已知混音SI-SDR改善目标≥3dB；输出无NaN/clip；含residual重建相对RMS误差≤1e-5；10段语音主观中位≥3.5/5。」
The 10-clip subjective median is not invented. Frozen I-047 tests and
Increment 4.29 remainingAcceptance strings are not rewritten.
I-033 「真实资金对账仍未打开」 and 「不代表许可grant」 are kept.
I-010 remaining fields are not touched. I-004 attach and source-interval
crop / MP4 burn-in stay closed.

## P2 — official pinned artifact

s8o: “人声分离：demucs-htdemucs@1.0.0 | facebookresearch/demucs
v4/htdemucs官方模型来源与MIT项目证据绑定.”
s8r: FFmpeg decode → f32 stereo 44.1 kHz → model domain [1,2,T];
htdemucs output [1,4,2,T] with fixed stem labels drums/bass/other/vocals;
single official htdemucs model, not the htdemucs_ft four-model pack;
Transformer segment official cap 7.8 s (facebookresearch/demucs README);
initial product policy 6 s / 25% overlap; shifts=0 for consistency;
do not claim cross-backend bit-exact.

The official pretrained mapping is `demucs/remote/htdemucs.yaml`
(`models: ['955717e8']`) and `demucs/remote/files.txt` under
`hybrid_transformer/`, with `ROOT_URL=https://dl.fbaipublicfiles.com/demucs/`
and `DEFAULT_MODEL=htdemucs`, as released in v4.0.1
(`ef66d254cd6d558e207eeff2c4b8d053db2e77dd`) and unchanged at main
(`e976d93ecc3865e5757426930257e200846a520a`):

- URL: `https://dl.fbaipublicfiles.com/demucs/hybrid_transformer/955717e8-8726e21a.th`
- filename: `955717e8-8726e21a.th`
- size: `84141911` bytes
- sha256: `8726e21a993978c7ba086d3872e7608d7d5bfca646ca4aca459ffda844faa8b4`
- sourceRevision: facebookresearch/demucs v4.0.1
  `ef66d254cd6d558e207eeff2c4b8d053db2e77dd`

The URL, filename, and size were taken from that official mapping and
independently confirmed with a HEAD of the official object on
2026-11-30 (Asia/Shanghai) (`Content-Length: 84141911`,
`Last-Modified: Wed, 26 Oct 2022 12:36:24 GMT`). The official LocalRepo
checksum is the first eight hex digits of the sha256 (filename suffix
`8726e21a`). Production verify uses the full SHA-256 digest above.
After install through `ModelPackInstaller`, the on-disk sha256 must
match this pin.

## P3 — production verify and license evidence

Production verify is the pinned official upstream digest and size, plus
recorded MIT project license evidence. It is not a Studio signature. A
DEV `trustedSignatures` map must not be used as a production publisher
root and must not be filled with a forged Studio signature for this pack.

License evidence is the official facebookresearch/demucs MIT project
license, bound to the official v4 / htdemucs model source as s8o
requires:

- Project MIT: `https://raw.githubusercontent.com/facebookresearch/demucs/v4.0.1/LICENSE`
  (sha256 `cf9b17822d1fcd4ff32ccbe14183386fb3adf6f2ff92dc184130823f7fc28173`)
  The same text is at `main`.

Commercial-grant evidence is not recorded. Manifest license status stays
`unknown` / missing commercial grant, with `allow_with_warning` per s1c /
s8o (`LICENSE_EVIDENCE_MISSING`). `grantRef` stays null. The pack is not
marked “already licensed/granted”.

Untrusted pickle / YAML `!new` / `trust_remote_code` remain a hard
security gate. The official payload kind is `torch-th` (the upstream
Torch `.th` checkpoint). Install verifies the pinned digest and does
not unpickle. Declaring `payloadKind` `pickle` remains refused.

## P4 — shared module reuse

All install / verify / uninstall paths reuse
`packages/studio_model_install`. This increment adds the official pin
`officialDemucsHtdemucsPin` to `officialStudioPackPins` and installs
through `installOfficialPack` /
`packages/studio_model_install/bin/install_official_pack.dart`. It does
not invent a second filesystem store or HTTP transport.

Disk-insufficient still isolates the pack and keeps any previous
version (`MODEL_PACK_DISK_INSUFFICIENT`). This increment downloaded
only `demucs-htdemucs@1.0.0` and did not uninstall
`whisper-base@1.0.0`.

## P5 — deferred

A real Linux htdemucs / Demucs inference runtime, V-010 SI-SDR, NaN /
clip, residual RMS, a 10-clip subjective median, typography,
cross-device v1.7/v1.8, I-013 leftover re-wrapping, schema v10, I-004
attach, source-interval crop, MP4 burn-in, and every later model pack
remain out of this slice. This increment does not invent a run-Demucs
product surface or a fake runtime success. I-047 stays partial. V-010
stays blocked. Counts stay 0/62/12/13. T-4 and the overall program
stay unfinished.
