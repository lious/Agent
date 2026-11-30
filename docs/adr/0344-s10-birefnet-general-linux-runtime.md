# ADR 0344 — Official Linux BiRefNet general run path for the installed birefnet-general@1.0.0 pack

## Status

Accepted for Increment 4.61. Owner grant t189u / t190u authorizes
continuing official weight download and advancing one model and one
feature at a time. This increment continues the same model and feature
as Increment 4.60 (`birefnet-general@1.0.0` / I-043 / V-011). It does
not pin or install LaMa, does not start I-045, and does not open
`EraseLayerSession.proposeSmartMask` / `proposeMatting` product
wiring. RNNoise has no pack id and one is not invented. A new SCUNet
Studio pack id is not invented. CosyVoice3 / OpenVoiceV2 do not get a
new invented Studio pack id. Official ONNX/CoreML conversion of the
complete MobileSAM encoder+decoder stays deferred. SAM 2 CoreML/ONNX
conversion and official CUDA kernels / fill_holes stay unopened /
unbuilt and are not this slice.

## Decision

Officialize the already-planned s6b / s8o Linux BiRefNet general run
path now that Increment 4.60 has pinned and installed the official
general pack. The official checkpoint is not re-downloaded unless the
pin is missing or a pinned digest fails. Official BiRefNet source and
the Python 3.10 CPU venv live outside the git work tree.

The official Linux runtime is official ZhengPeng7/BiRefNet source
revision `847fd9c325820b8b1649306d9f5afe0daf937f39`, compatible with
the Increment 4.60 weight pin (sourceRevision
`6a62b7dcfa18a3829087877fb16c8006831e4220`, still present at official
main `e2bf8e4460fc8fa32bba5ea4d94b3233d367b0e4`). Official load is
`BiRefNet(bb_pretrained=False)`, `safetensors.torch.load_file`, official
`check_state_dict`, and strict `load_state_dict`. This is not
`transformers.from_pretrained` and does not use `trust_remote_code`.
Untrusted pickle is not used. Official inference follows official
`inference.py`: ImageNet-normalize and resize to 1024x1024,
`model(inputs)[-1].sigmoid()`, then official bilinear interpolate
back to the original size with `align_corners=True`. Official FP16
weights are moved to CPU float32 because this host has no CUDA; that
is an honest CPU load of the official general file, not a third-party
quantization. Official `refine_foreground` estimates an RGB
foreground and is not this run path (official `inference.py` does not
call it). Official ONNX conversions need a later independent pack and
are not used. This host has no CUDA; a CUDA, CoreML, or mobile GPU
success is not invented.

s8o: BiRefNet is the high-resolution foreground-probability / fine-
edge candidate, not background fill, and does not guarantee physical
alpha for transparent materials. A binary mask is not matting.
s6b R05: BiRefNet high-precision matting is an independent profile,
not background fill.

Frozen Increment 2.64 CoordinateMapper / EraseLayerSession contracts
stay frozen. `EraseLayerSession.proposeSmartMask` / `proposeMatting`
are not rewritten. The Dart API is `BirefnetLinuxRuntime` in
`packages/studio_image_editor`. A missing pack is
`MODEL_NOT_INSTALLED`. A missing or failed official runner is
`MODEL_ABI_UNVERIFIED`. Manual brush and alpha-only stay available
when the model is missing (`MODEL_MISSING_BLOCKS_MANUAL_EDIT` remains
forbidden). A missing local model is not auto-promoted to a paid
cloud job. Source media is never overwritten. Locked tiles of a
provided base matte are not overwritten.

V-011 official remainingAcceptance stays exactly: 「可见对象mask IoU中位目标≥0.85；人工锁区像素变化=0；填充审片中位≥3.5/5；所有处理网络调用=0。」 This increment does not invent the IoU or
fill-review medians. Objective clauses that can be honestly measured
on this host (locked-region pixel change=0 on a constructed fixture,
processing network requests=0) are recorded. V-011 stays blocked and
I-043 stays partial unless official remainingAcceptance is actually
fully met. Because the human/IoU medians cannot be invented, V-011 is
not marked passed. I-043 remainingAcceptance stays historically
non-empty and is not rewritten.

`user_version` stays 9. `LICENSE.core` is not touched. Weight files
are not git-added. The official probe writes only the `--report` path
and does not also write in-tree evidence when that path is outside
the repo.

## Consequences

Linux hosts can run real official BiRefNet general foreground-
probability inference on the installed official pack, with official
resize and interpolate-back and locked-region preservation, and emit
objective V-011 measurements. Qualification stays blocked while the
official IoU and fill-review medians are unmet. Counts stay 0
complete / 62 partial / 12 planned / 13 blocked. LaMa is not started.

## Evidence

`docs/implementation/evidence/s10-birefnet-general-linux-runtime-v1/`.
Increment 4.60 evidence in
`docs/implementation/evidence/s10-birefnet-general-official-pack-v1/`
stays frozen.

## Follow-up

Do not mark V-011 passed until official remainingAcceptance is
actually met, including the visible-object mask IoU median and fill
review median, which this increment does not invent. Do not invent
`rnnoise@1.0.0`. Do not invent a SCUNet Studio pack id. The next
increment may take the next already-official pack and feature, one at
a time, or continue V-011 if a real human/IoU review becomes
available. Do not open paid APIs. Do not merge to main. Do not commit
weights. Do not use `trust_remote_code`.
