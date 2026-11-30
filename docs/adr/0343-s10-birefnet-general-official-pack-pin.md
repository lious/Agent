# ADR 0343 — Official birefnet-general@1.0.0 pack pin and install

## Status

Accepted for Increment 4.60. Owner grant t189u / t190u authorizes
continuing official weight download and advancing one model and one
feature at a time. This increment starts the next already-official
Studio pack after SAM 2.1 Hiera Tiny: `birefnet-general@1.0.0` /
I-043 / V-011. It is pin-and-install only. It does not open a
BiRefNet Linux runtime, does not run official ONNX or CoreML
conversion, does not open `EraseLayerSession.proposeSmartMask`
product wiring, and does not also pin LaMa in the same increment.
RNNoise has no pack id and one is not invented. A new SCUNet Studio
pack id is not invented. CosyVoice3 / OpenVoiceV2 do not get a new
invented Studio pack id. Official ONNX/CoreML conversion of the
complete MobileSAM encoder+decoder stays deferred and is not
started. SAM 2 CoreML/ONNX conversion stays unopened. Official SAM 2
CUDA kernels / fill_holes stay unbuilt on the existing CPU path and
are not this slice.

## Decision

Officialize and install the already-planned s8o / s6b / s10 pack id
`birefnet-general@1.0.0` by pinning the official ZhengPeng7/BiRefNet
general checkpoint `model.safetensors` published on the official
Hugging Face card https://huggingface.co/ZhengPeng7/BiRefNet, which
official ZhengPeng7/BiRefNet GitHub README links as the official HF
Model. The official artifact is a single file. Production verify is
the pinned official upstream sha256 and size, independently
re-measured after install through the shared
`packages/studio_model_install` module. This is not a Studio
signature and not a Studio production publisher root.

The official pin is:

- URL:
  `https://huggingface.co/ZhengPeng7/BiRefNet/resolve/6a62b7dcfa18a3829087877fb16c8006831e4220/model.safetensors`
- filename: `model.safetensors`
- sizeBytes: 444473596
- digestSha256:
  `9ab37426bf4de0567af6b5d21b16151357149139362e6e8992021b8ce356a154`
- sourceRevision: `6a62b7dcfa18a3829087877fb16c8006831e4220` (the
  official commit that last changed this file, turning the weights
  to FP16), still present and unchanged at official main
  `e2bf8e4460fc8fa32bba5ea4d94b3233d367b0e4`

This is the official general-use BiRefNet weight, not BiRefNet_HR,
not BiRefNet_lite, not BiRefNet-matting / portrait / HR-matting /
dynamic, not a third-party GGUF or RMBG-2.0 re-upload, and not an
unofficial quantization. The author's official FP16 conversion of
this same official general weight is not a third-party quantized
file. Official ONNX conversions, if used later, need an independent
pack and are not this pin. A binary mask is not matting; matting is
not background fill. This pack is the already-planned matting
profile, not a LaMa background-fill engine and not a MobileSAM
intelligent point/box pack.

Official project LICENSE evidence is MIT, recorded from official
GitHub main `847fd9c325820b8b1649306d9f5afe0daf937f39` (the official
HF card has no LICENSE file), termsSha256
`92a7089e0915fc32bc40067560b398f1e6a7a5958abd7d04eda393629a5acefb`.
Commercial-grant evidence is missing and stays `unknown` with
`allow_with_warning`. A Studio signature is not forged. The pack is
not marked already licensed or granted. MIT permits commercial use;
that is not turned into a Studio grant. `trust_remote_code` is not
this pack install path.

V-011 official remainingAcceptance stays exactly: 「可见对象mask IoU中位目标≥0.85；人工锁区像素变化=0；填充审片中位≥3.5/5；所有处理网络调用=0。」 This increment does not invent those IoU or
fill-review medians, does not invent locked-region or processing-
network qualification, and does not mark V-011 or I-043 complete.
I-043 remainingAcceptance is historically non-empty and is left
unchanged. I-043 stays partial. V-011 stays blocked. Counts stay 0
complete / 62 partial / 12 planned / 13 blocked.

`user_version` stays 9. `LICENSE.core` is not touched. Weight files
are not git-added. Earlier installed official packs are kept. A
missing local model is not auto-promoted to a paid cloud job. Manual
editing stays possible when the pack is missing (ADR 0237).

The Increment 4.56 official mobilesam-vit-t Dart suite and the
Increment 4.58 official sam2.1-hiera-tiny Dart suite had asserted
that `packBirefnetGeneral` was not yet in `officialStudioPackPins`.
Those earlier non-claims are updated by one surgical line each so
this already-planned official pack can be added; the rest of the
frozen MobileSAM and SAM 2 pin assertions are left unchanged.

## Consequences

Linux hosts can install the official BiRefNet general weight through
the shared module and verify the pinned upstream digest.
Qualification stays blocked while official remainingAcceptance is
unmet. The BiRefNet runtime, CoreML/ONNX conversion, LaMa pin, and
product-wiring rewrite are not started in this increment.

## Evidence

`docs/implementation/evidence/s10-birefnet-general-official-pack-v1/`.

## Follow-up

Do not mark V-011 passed until official remainingAcceptance is
actually met, including the visible-object mask IoU median and the
fill-review median, which this increment does not invent. Do not
invent `rnnoise@1.0.0`. Do not invent a SCUNet Studio pack id. The
next increment may officialize the already-planned BiRefNet Linux
run path, or take the next already-official pack and feature, one at
a time. Do not open paid APIs. Do not merge to main. Do not commit
weights.
