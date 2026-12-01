# ADR 0346 — Official Linux LaMa big run path for the installed lama-big@1.0.0 pack

## Status

Accepted for Increment 4.63. Owner grant t189u / t190u authorizes
continuing official weight download and advancing one model and one
feature at a time. This increment continues the same model and feature
as Increment 4.62 (`lama-big@1.0.0` / I-043 / V-011). It does not
start I-045, and does not open
`EraseLayerSession.removeAndFill` / `proposeSmartMask` /
`proposeMatting` product wiring. RNNoise has no pack id and one is
not invented. A new SCUNet Studio pack id is not invented.
CosyVoice3 / OpenVoiceV2 do not get a new invented Studio pack id.
Official complete MobileSAM encoder+decoder ONNX/CoreML conversion
stays deferred. SAM 2 CoreML/ONNX conversion and official CUDA
kernels / fill_holes stay unopened / unbuilt and are not this slice.
Official BiRefNet `refine_foreground` is not this slice.

## Decision

Officialize the already-planned s6b / s8o Linux LaMa big run path
now that Increment 4.62 has pinned and installed the official
best-model zip. The official zip is not re-downloaded unless the pin
is missing or a pinned digest fails. Official advimman/lama source
and the Python 3.10 CPU venv live outside the git work tree.

The official Linux runtime is official advimman/lama source revision
`786f5936b27fb3dacd2b1ad799e4de968ea697e7`, compatible with the
Increment 4.62 zip pin (artifact revision
`05cb2be7f8dbe6ca7c6e78f4fc827a4b2baaa4a9`). Official inference
loads official `FFCResNetGenerator` with the exact official
big-lama generator schema (`input_nc=4`, `output_nc=3`, `ngf=64`,
`n_downsampling=3`, `n_blocks=18`, `add_out_act=sigmoid`,
`init_conv_kwargs` ratio 0/0, `resnet_conv_kwargs` ratio 0.75/0.75,
`enable_lfu=false`). Official
`pad_img_to_modulo(..., 8)` from
`saicinpainting/evaluation/data.py` and official
`configs/prediction/default.yaml` (`pad_out_to_modulo: 8`,
`checkpoint: best.ckpt`) are used, then unpad back to the exact
input H×W. Input is official RGB [0,1] plus binary mask [0,1].
Official masked compositing is
`mask * predicted + (1 - mask) * image`. The installed zip is
digest-verified and unpacked to a cache outside the work tree; this
runtime does not rename `best.ckpt` to `last.ckpt` and does not
modify the installed zip.

Architecture constants are bound to a fixed schema taken from the
pinned `config.yaml` (sha256
`4fdeed49926e13b101c4dd9e193acec9e58677dfdb4ba49dd6a3a8927964e2a7`).
The pack YAML is hash-checked and read with `yaml.safe_load`.
OmegaConf interpolation of pack YAML is not the production
architecture source. Pack YAML is not eval'd or executed.

Official `best.ckpt` is a PyTorch Lightning checkpoint. Current
torch defaults `weights_only=True`, which cannot reconstruct
Lightning `ModelCheckpoint` metadata in this file. After the
official zip and inner file digests are verified, the trusted
official `state_dict` is loaded with `weights_only=False`, the same
honest disclosure as Increment 4.49 Demucs. Generator keys are
loaded with strict `load_state_dict` (missing=0, unexpected=0).
This is not `trust_remote_code`. Official `refine_predict` is not
this run path. Official ONNX or CoreML conversion is not used.
This host has no CUDA; a CUDA, CoreML, or mobile GPU success is not
invented.

s8o: LaMa is the ROI fill / intelligent erase path, not matting and
not MobileSAM intelligent point/box. A binary mask is not matting.
Matting is not background fill. Alpha-only does not call inpaint.
I-045 advanced / temporal inpaint is not this slice.

Frozen Increment 2.64 CoordinateMapper / EraseLayerSession contracts
stay frozen. `EraseLayerSession.removeAndFill` / `proposeSmartMask`
/ `proposeMatting` are not rewritten. The Dart API is
`LamaLinuxRuntime` in `packages/studio_image_editor`. A missing pack
is `MODEL_NOT_INSTALLED`. A missing or failed official runner, or a
digest mismatch, is `MODEL_ABI_UNVERIFIED`. Manual brush and
alpha-only stay available when the model is missing
(`MODEL_MISSING_BLOCKS_MANUAL_EDIT` remains forbidden). A missing
local model is not auto-promoted to a paid cloud job. Source media
is never overwritten. Locked-region pixels stay unchanged.

V-011 official remainingAcceptance stays exactly: 「可见对象mask IoU中位目标≥0.85；人工锁区像素变化=0；填充审片中位≥3.5/5；所有处理网络调用=0。」 This increment does not invent the IoU or
fill-review medians. Objective clauses that can be honestly measured
on this host (official CPU inference and unpad to exact input
dimensions, locked-region pixel change=0, unmasked pixel change=0,
masked region actually filled, processing network requests=0) are
recorded. V-011 stays blocked and I-043 stays partial unless
official remainingAcceptance is actually fully met. Because the
human/IoU medians cannot be invented, V-011 is not marked passed.
I-043 remainingAcceptance stays historically non-empty and is not
rewritten.

`user_version` stays 9. `LICENSE.core` is not touched. Weight files
are not git-added. The official probe writes only the `--report`
path and does not also write in-tree evidence when that path is
outside the repo.

## Consequences

Linux hosts can run real official LaMa big ROI-fill inference on the
installed official pack, with official pad/unpad and locked-region
preservation, and emit objective V-011 measurements. Qualification
stays blocked while the official IoU and fill-review medians are
unmet. Counts stay 0 complete / 62 partial / 12 planned / 13
blocked. I-045 is not started.

## Evidence

`docs/implementation/evidence/s10-lama-big-linux-runtime-v1/`.
Increment 4.62 evidence in
`docs/implementation/evidence/s10-lama-big-official-pack-v1/`
stays frozen.

## Follow-up

Do not mark V-011 passed until official remainingAcceptance is
actually met, including the visible-object mask IoU median and fill
review median, which this increment does not invent. Do not start
I-045. Do not invent `rnnoise@1.0.0`. Do not invent a SCUNet Studio
pack id. The next increment may take the next already-official pack
and feature, one at a time, or continue V-011 if a real human/IoU
review becomes available. Do not open paid APIs. Do not merge to
main. Do not commit weights. Do not use `trust_remote_code`.
