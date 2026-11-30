# ADR 0340 — Official Linux MobileSAM vit_t run path for the installed mobilesam-vit-t@1.0.0 pack

## Status

Accepted for Increment 4.57. Owner grant t189u / t190u authorizes
continuing official weight download and advancing one model and one
feature at a time. This increment continues the same model and feature
as Increment 4.56 (`mobilesam-vit-t@1.0.0` / I-043 / V-011). It does
not start SAM 2, BiRefNet, or LaMa pins or runtimes. RNNoise has no
pack id and one is not invented. A new SCUNet Studio pack id is not
invented. CosyVoice3 / OpenVoiceV2 do not get a new invented Studio
pack id.

## Decision

Officialize the already-planned s6b / s8o Linux MobileSAM run path
now that Increment 4.56 has pinned and installed the official vit_t
pack. The official checkpoint is not re-downloaded unless the pin is
missing or a pinned digest fails. Official MobileSAM source and the
Python 3.10 CPU venv live outside the git work tree.

The official Linux runtime is official ChaoningZhang/MobileSAM source
revision `f706ad9c4eb7f219c00d9050e46328518ffb65d2`, compatible with
the Increment 4.56 weight pin (sourceRevision
`a509aac54fdd7af59f843135f2f7cee307283c88`, still present at that
master). The complete official path is TinyViT image encoder + prompt
encoder + mask decoder on official CPU torch 2.3.1+cpu, then official
`postprocess_masks` padding inverse mapping back to the original
image size. Official architecture load uses
`torch.load(..., map_location="cpu", weights_only=True)`; the
upstream `build_sam_vit_t` helper itself still calls `torch.load(f)`
with neither flag, and this runner does not use that un-flagged
helper to load weights. This host has no CUDA; a CUDA, CoreML, or
mobile GPU success is not invented.

s6b: the official `scripts/export_onnx_model.py` exports the prompt
encoder + mask decoder with `image_embeddings` input. The image
encoder is not treated as already exported. The delivered run path
does not use that incomplete ONNX graph. README GPU 12ms / Mac i5
demo timings are not extrapolated to mobile. Intelligent point/box is
opened only as this honest complete encoder+decoder Linux CPU path
plus official padding inverse mapping; it is not claimed as a mobile
delivery.

Frozen Increment 2.64 CoordinateMapper / EraseLayerSession contracts
stay frozen. `EraseLayerSession.proposeSmartMask` is not rewritten.
The Dart API is `MobileSamLinuxRuntime` in `packages/studio_image_editor`.
A missing pack is `MODEL_NOT_INSTALLED`. A missing or failed official
runner is `MODEL_ABI_UNVERIFIED`. Manual brush and alpha-only stay
available when the model is missing (`MODEL_MISSING_BLOCKS_MANUAL_EDIT`
remains forbidden). A binary mask is not matting. Matting is not
background fill. A missing local model is not auto-promoted to a paid
cloud job. Source media is never overwritten. Locked tiles of a
provided base mask are not overwritten.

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

Linux hosts can run real official MobileSAM vit_t point/box inference
on the installed official pack, with official padding inverse mapping
and locked-region preservation, and emit objective V-011
measurements. Qualification stays blocked while the official IoU and
fill-review medians are unmet. Counts stay 0 complete / 62 partial /
12 planned / 13 blocked. SAM 2, BiRefNet, and LaMa are not started.

## Evidence

`docs/implementation/evidence/s10-mobilesam-vit-t-linux-runtime-v1/`.
Increment 4.56 evidence in
`docs/implementation/evidence/s10-mobilesam-vit-t-official-pack-v1/`
stays frozen.

## Follow-up

Do not mark V-011 passed until official remainingAcceptance is
actually met, including the visible-object mask IoU median and fill
review median, which this increment does not invent. Do not invent
`rnnoise@1.0.0`. Do not invent a SCUNet Studio pack id. The next
increment may take the next already-official pack and feature, one at
a time, or continue V-011 if a real human/IoU review becomes
available. Do not open paid APIs. Do not merge to main. Do not commit
weights. Do not treat the official ONNX decoder export as a complete
encoder+decoder mobile path.
