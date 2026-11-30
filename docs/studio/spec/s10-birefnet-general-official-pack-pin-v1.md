# s10 — Official birefnet-general@1.0.0 pack pin (v1)

Increment 4.60 officializes the already-planned s8o / s6b / s10
Studio pack id `birefnet-general@1.0.0` by pinning and installing
the official ZhengPeng7/BiRefNet general checkpoint
`model.safetensors` from the official Hugging Face card
https://huggingface.co/ZhengPeng7/BiRefNet, which official
ZhengPeng7/BiRefNet GitHub README links as the official HF Model.
This is pin-and-install only through the shared
`studio_model_install` module. It is not a BiRefNet Linux runtime,
not an ONNX or CoreML conversion, and not a product-wiring rewrite.

## Official pin

- pack id: `birefnet-general@1.0.0`
- URL:
  `https://huggingface.co/ZhengPeng7/BiRefNet/resolve/6a62b7dcfa18a3829087877fb16c8006831e4220/model.safetensors`
- filename: `model.safetensors`
- sizeBytes: 444473596
- digestSha256:
  `9ab37426bf4de0567af6b5d21b16151357149139362e6e8992021b8ce356a154`
- payloadKind: `safetensors`
- verifyKind: `upstreamDigest`
- sourceRevision: `6a62b7dcfa18a3829087877fb16c8006831e4220` (the
  official commit that last changed this file, turning the weights
  to FP16), still present and unchanged at official main
  `e2bf8e4460fc8fa32bba5ea4d94b3233d367b0e4`
- file count: 1
- pack root: `/workspace/studio-model-packs` (outside the git work
  tree)

This is not BiRefNet_HR, BiRefNet_lite, BiRefNet-matting, a
third-party GGUF or RMBG-2.0 re-upload, or an unofficial
quantization. A binary mask is not matting; matting is not
background fill. This pack is the already-planned matting profile,
not a LaMa ROI fill engine and not a MobileSAM intelligent
point/box pack.

## License evidence

Official project LICENSE is MIT, recorded from official GitHub main
`847fd9c325820b8b1649306d9f5afe0daf937f39` (the official HF card has
no LICENSE file), termsSha256
`92a7089e0915fc32bc40067560b398f1e6a7a5958abd7d04eda393629a5acefb`.
Commercial-grant evidence stays unknown / missing with
`allow_with_warning`. No Studio signature is forged. The pack is
not marked already licensed or granted. `trust_remote_code` is not
this pack install path.

## Acceptance that stays unmet

V-011 official remainingAcceptance stays exactly:

可见对象mask IoU中位目标≥0.85；人工锁区像素变化=0；填充审片中位≥3.5/5；所有处理网络调用=0。

This increment does not invent an IoU median or a fill-review
median. V-011 stays blocked. I-043 stays partial. I-043
remainingAcceptance is historically non-empty and is left
unchanged. A missing pack remains `MODEL_NOT_INSTALLED`. A missing
local model must not be auto-promoted to a paid cloud job. Manual
brush and alpha-only stay available when the model is missing
(`MODEL_MISSING_BLOCKS_MANUAL_EDIT` remains forbidden).

## Out of scope

Do not start a BiRefNet Linux runtime, CoreML/ONNX conversion, or
product-wiring rewrite in this increment. Do not pin or install
LaMa in the same increment. Do not invent `rnnoise@1.0.0`, a SCUNet
Studio pack id, or a CosyVoice3 / OpenVoiceV2 pack id. Do not claim
I-043 or V-011 passed. Do not start typography, XD v1.8, schema
v10, or I-004 attach. `user_version` stays 9. Weights must never be
committed.
