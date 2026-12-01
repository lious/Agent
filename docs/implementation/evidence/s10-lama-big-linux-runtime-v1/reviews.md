# Increment 4.63 reviews

Timezone: Asia/Shanghai (UTC+8).

## Review 1 — plan binding

Official Studio pack id remains exactly `lama-big@1.0.0` from
Increment 3.77 / s10 / Increment 4.62. Official source is
advimman/lama at `786f5936b27fb3dacd2b1ad799e4de968ea697e7`. Official
inference is `FFCResNetGenerator` with the exact official big-lama
schema, official `pad_img_to_modulo(..., 8)` and unpad back to exact
input H×W, official RGB [0,1] plus binary mask [0,1] concat, and
official compositing `mask * predicted + (1 - mask) * image`. The
installed official zip
`f1b358ca24093b93a106183b98a3dea6e8ed09f3b43ea7251eb2c81e7b4575f6`
is digest-verified and unpacked to a cache outside the work tree.
Official unzip yields `big-lama/models/best.ckpt`; this runtime does
not rename it to `last.ckpt` and does not modify the installed zip.

Architecture is bound to a fixed schema taken from the pinned
`config.yaml` (sha256
`4fdeed49926e13b101c4dd9e193acec9e58677dfdb4ba49dd6a3a8927964e2a7`).
Pack YAML is hash-checked with `yaml.safe_load`. OmegaConf
interpolation of pack YAML is not the production architecture
source. Pack YAML is not eval'd or executed.

LaMa is ROI fill, not matting and not MobileSAM intelligent
point/box. A binary mask is not matting; matting is not background
fill. Alpha-only does not call inpaint. I-045 is not this slice.

## Review 2 — acceptance gates

`LamaLinuxRuntime` fail-closes with `MODEL_NOT_INSTALLED` when the
pack is missing, and `MODEL_ABI_UNVERIFIED` when the official
wrapper or runtime is missing or a digest mismatches. Manual brush
and alpha-only stay available when the model is missing
(`MODEL_MISSING_BLOCKS_MANUAL_EDIT` remains forbidden). A missing
local model is not auto-promoted to a paid cloud job.

Official `best.ckpt` is a PyTorch Lightning checkpoint. Current
torch defaults `weights_only=True`, which cannot reconstruct
Lightning `ModelCheckpoint` metadata. After official digest verify,
the trusted official file is loaded with `weights_only=False`, the
same honest disclosure as Increment 4.49 Demucs. Generator
`load_state_dict` is strict; missing keys = 0 and unexpected keys =
0. Processing network requests are blocked and counted. Source
media is never overwritten. Locked-region pixels stay unchanged.

Objective V-011 clauses measured on constructed fixtures: official
CPU inference and unpad to exact input dimensions (including a
250×185 non-multiple-of-8 rectangle padded to 256×192),
locked-region pixel change=0 (2304 locked pixels on the square
fixture), unmasked pixel change=0, masked region actually filled
(non-zero delta vs the masked hole, no NaN/Inf, valid uint8), and
processing network requests=0. The visible-object mask IoU median
and fill-review median are not invented.
`v011RemainingAcceptanceMet` is false. V-011 official
remainingAcceptance stays exactly: 「可见对象mask IoU中位目标≥0.85；人工锁区像素变化=0；填充审片中位≥3.5/5；所有处理网络调用=0。」

`user_version` stays 9. `LICENSE.core` is untouched. Counts stay
0 complete / 62 partial / 12 planned / 13 blocked. Weights are not
committed. Earlier official packs are kept.

## Review 3 — non-claims

This increment opens the official Linux CPU run path only. It does
not start official ONNX or CoreML conversion, does not start I-045,
and does not open `EraseLayerSession.removeAndFill` /
`proposeSmartMask` / `proposeMatting` product wiring. Official
complete MobileSAM encoder+decoder ONNX/CoreML conversion stays
deferred. SAM 2 CoreML/ONNX conversion and official CUDA kernels /
fill_holes stay unopened / unbuilt. Official BiRefNet
`refine_foreground` is not this slice. Official LaMa
`refine_predict` is not this run path. `trust_remote_code` is not
used. No CUDA, CoreML, or mobile-ready success is invented.

No visible-object mask IoU median and no fill-review median was
taken or invented. V-011 stays blocked. I-043 stays partial. I-043
remainingAcceptance is historically non-empty and is left
unchanged. This increment does not claim I-043, V-011, or I-045
passed. Remaining fields of I-044, V-012, I-010, V-009, I-046,
V-010, I-047, V-013, I-048, I-049, V-014, I-050, V-015, I-033,
I-005, I-012, I-001, I-003, I-025, and I-037 are not touched.
I-033 「真实资金对账仍未打开」 and 「不代表许可grant」 stay
listed. `rnnoise@1.0.0`, a new SCUNet Studio pack id, and
CosyVoice3 / OpenVoiceV2 pack ids are not invented. Typography,
XD v1.8, schema v10, and I-004 attach are not started.
