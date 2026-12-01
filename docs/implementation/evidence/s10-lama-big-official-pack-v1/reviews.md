# Increment 4.62 reviews

Timezone: Asia/Shanghai (UTC+8).

## Review 1 — plan binding

Official Studio pack id is exactly `lama-big@1.0.0` from Increment
3.77 / s10. Official upstream is advimman/lama. Official Yandex
disk links went bad. Official README at official main
`786f5936b27fb3dacd2b1ad799e4de968ea697e7` names the best-model
(Places2, Places Challenge) download as
`https://huggingface.co/smartywu/big-lama/resolve/main/big-lama.zip`,
first named at `d4239d84c0e1040aabf7a95e3dc85cf728dfc9f4`. This pin
uses the revision-pinned official URL
`https://huggingface.co/smartywu/big-lama/resolve/05cb2be7f8dbe6ca7c6e78f4fc827a4b2baaa4a9/big-lama.zip`.
Independent download and sha256 measured
`f1b358ca24093b93a106183b98a3dea6e8ed09f3b43ea7251eb2c81e7b4575f6`
and 381428720 bytes, matching the official X-Linked-ETag / size.
This is the official-README-named best-model zip, not lama-cleaner,
CoreMLaMa, big-lama-regular, or an unofficial quantization.

s8o names the training checkpoint as `big-lama/last.ckpt`. Official
unzip of the published best-model zip yields `big-lama/config.yaml`
(3947 bytes, sha256
`4fdeed49926e13b101c4dd9e193acec9e58677dfdb4ba49dd6a3a8927964e2a7`)
and `big-lama/models/best.ckpt` (410046389 bytes, sha256
`fccb7adffd53ec0974ee5503c3731c2c2f1e7e07856fd9228cdcc0b46fd5d423`).
This pin does not rename `best.ckpt` to `last.ckpt`. Inner file
digests were independently measured after unzip of the verified
official zip; they are not separate official download URLs. Install
does not unpickle the inner checkpoint.

LaMa is ROI fill, not matting and not MobileSAM intelligent
point/box. A binary mask is not matting; matting is not background
fill. Alpha-only does not call inpaint.

## Review 2 — acceptance gates

`ModelPackInstaller.downloadAndInstall` is the install path, with
`licenseStatus=unknown`, warning `LICENSE_EVIDENCE_MISSING`,
`grantRef` null, and `verifyKind=upstreamDigest`. Production verify
is the pinned official zip digest plus recorded Apache-2.0 project
license evidence from official GitHub main
`786f5936b27fb3dacd2b1ad799e4de968ea697e7`, termsSha256
`4ceeeac5a802e86c413c22b16cce8e9a22027b0250c97e6f8ac97c14cf0542c0`.
Official README does not separately clarify checkpoint license
scope. Commercial-grant evidence stays unknown with
`allow_with_warning`. No Studio signature is forged. The pack is not
marked already licensed or granted.

The independently re-measured installed artifact at
`/workspace/studio-model-packs/lama-big@1.0.0/versions/1.0.0/big-lama.zip`
matches the pin (381428720 bytes, sha256
`f1b358ca24093b93a106183b98a3dea6e8ed09f3b43ea7251eb2c81e7b4575f6`).
Weights and the official zip are not committed. Pack root stays
outside the git work tree. `*.ckpt` is already in `.gitignore`.

Earlier installed official packs are kept: whisper-base@1.0.0,
demucs-htdemucs@1.0.0, realesrgan-x4plus@1.0.0, kokoro-82m@1.0.0,
cosyvoice2-0.5b@1.0.0, mobilesam-vit-t@1.0.0,
sam2.1-hiera-tiny@1.0.0, and birefnet-general@1.0.0. Missing pack
remains `MODEL_NOT_INSTALLED`. A missing local model is not
auto-promoted to a paid cloud job. Manual brush and alpha-only stay
available when the model is missing
(`MODEL_MISSING_BLOCKS_MANUAL_EDIT` remains forbidden).
`user_version` stays 9. `LICENSE.core` is untouched. Counts stay
0 complete / 62 partial / 12 planned / 13 blocked.

## Review 3 — non-claims

This increment is pin-and-install only. It does not open a LaMa
Linux runtime, does not run official ONNX or CoreML conversion, does
not start I-045, and does not open
`EraseLayerSession.proposeSmartMask` / `proposeMatting` product
wiring. Official complete MobileSAM encoder+decoder ONNX/CoreML
conversion stays deferred. SAM 2 CoreML/ONNX conversion and official
CUDA kernels / fill_holes stay unopened / unbuilt. Official BiRefNet
`refine_foreground` is not this slice.

No visible-object mask IoU median and no fill-review median was
taken or invented. V-011 official remainingAcceptance stays exactly:
「可见对象mask IoU中位目标≥0.85；人工锁区像素变化=0；填充审片中位≥3.5/5；所有处理网络调用=0。」
V-011 stays blocked. I-043 stays partial. I-043 remainingAcceptance
is historically non-empty and is left unchanged. This increment does
not claim I-043, V-011, or I-045 passed. Remaining fields of I-044,
V-012, I-010, V-009, I-046, V-010, I-047, V-013, I-048, I-049,
V-014, I-050, V-015, I-033, I-005, I-012, I-001, I-003, I-025, and
I-037 are not touched. I-033 「真实资金对账仍未打开」 and
「不代表许可grant」 stay listed. `rnnoise@1.0.0`, a new SCUNet
Studio pack id, and CosyVoice3 / OpenVoiceV2 pack ids are not
invented. Typography, XD v1.8, schema v10, and I-004 attach are not
started.
