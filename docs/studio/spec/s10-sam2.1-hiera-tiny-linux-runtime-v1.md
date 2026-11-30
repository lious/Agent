# s10 official sam2.1-hiera-tiny@1.0.0 Linux run path bindings v1 (Increment 4.59)

Status: official PLAN plus an implementation slice.
Base `3d2036a5e60ba1849e1ac36184e181c364e514f3` was clean and matched
origin/feat/studio-foundation-20261125 before editing. Owner grant
t189u / t190u authorizes continuing official weights and advancing one
model and one feature at a time. This increment continues the same
already-official Studio pack after the 4.58 pin:
`sam2.1-hiera-tiny@1.0.0` for I-044 / V-012. It officializes the
already-planned s6b Linux SAM 2.1 Hiera Tiny run path. It is not a
BiRefNet or LaMa pin or runtime, not typography, XD v1.8, schema v10,
or I-004 attach, and it does not invent `rnnoise@1.0.0` or a SCUNet
Studio pack id. `EraseLayerSession.proposeSmartMask` product wiring
stays unopened. Official complete MobileSAM encoder+decoder
ONNX/CoreML conversion stays deferred.

## R1 — scope and non-claims

This increment officializes a real Linux CPU run path for the already
installed official pack `sam2.1-hiera-tiny@1.0.0` through official
facebookresearch/sam2 source and the shared
`packages/studio_model_install` module. Feature code must not invent a
second downloader. The official weight is not re-downloaded when the
pinned digest still matches.

It does not invent a fake tracker, does not use unofficial or
third-party quantizations, does not mix SAM 2.0 `sam2_hiera_tiny.pt`
with SAM 2.1, does not invent a SAM 3 pack, does not start I-045
temporal inpaint, does not treat bbox or per-frame LaMa as stable
repair, does not overwrite source frames, does not auto-promote a
missing local model to a paid cloud job, and does not invent a CUDA,
CoreML, or mobile success. `user_version` stays 9. `LICENSE.core` is
not touched. Weight files are not committed. Frozen I-044
MaskTrackService suites are not rewritten.

## R2 — official run path

s8o: “记忆追踪：sam2.1-hiera-tiny@1.0.0” names facebookresearch/sam2
and official `sam2.1_hiera_tiny.pt`. Official code and checkpoints are
Apache-2.0. SAM 3 uses a separate SAM License and is not this pack.
Flow warp must not pose as SAM 2 memory.
s6b R08: SAM 2 official needs Python>=3.10, torch>=2.5.1,
torchvision>=0.20.1. A desktop implementation is not a phone-complete
memory-propagation port.
s8u: a missing local model is not auto-promoted to a paid cloud job;
`MODEL_NOT_INSTALLED` and `MODEL_ABI_UNVERIFIED` stay named errors.
Manual / pack-free cut-clears-memory stays possible when the model is
missing (`MODEL_MISSING_BLOCKS_MANUAL_EDIT` remains forbidden).

The official Linux run path is:

- source repo: `https://github.com/facebookresearch/sam2`
- sourceRevision: `2b90b9f5ceec907a1c18123530e92e794ad901a4`
- pack sourceRevision: `aa9b8722d0585b661ded4b3dff1bd103540554ae`
- pack id: `sam2.1-hiera-tiny@1.0.0`
- checkpoint:
  `/workspace/studio-model-packs/sam2.1-hiera-tiny@1.0.0/versions/1.0.0/sam2.1_hiera_tiny.pt`
- model cfg: `configs/sam2.1/sam2.1_hiera_t.yaml`
- backend: official CPU torch 2.5.1+cpu / torchvision 0.20.1+cpu
- Python: 3.10.22
- load flags: official `_load_checkpoint` uses
  `torch.load(..., map_location="cpu", weights_only=True)`
- conversion route: none for the delivered path; official PyTorch CPU
  video predictor. Official CUDA extension is not built
  (`SAM2_BUILD_CUDA=0`); official `fill_holes` post-processing is
  skipped as described in official INSTALL.md
- wrapper:
  `/workspace/toolchains/sam2-runtime/bin/studio-sam21-run`
- in-tree launcher: `tools/spikes/sam2/studio-sam21-run`
- Dart API: `Sam21LinuxRuntime` in `packages/studio_video_tools`
- a confirmed cut uses official `reset_state` and does not inherit
  identity across the cut
- locked tiles of a provided base mask are not overwritten

## R3 — V-012 / I-044 measurements

V-012 remainingAcceptance stays exactly:

可见标注帧IoU中位目标≥0.75、身份切换=0；时序补全人评≥3.5/5；切镜不传播、锁mask不改；未过高级补全明确no-go。

Those human, IoU, and identity-switch field medians are not invented.
Objective clauses that can be honestly measured on this Linux host
are recorded: cut does not propagate identity on a constructed
two-shot fixture, locked-mask pixel change=0 on a constructed fixture,
and processing network requests=0. A constructed-fixture IoU is a
smoke test only and is not official gold. V-012 stays blocked. I-044
stays partial. I-044 remainingAcceptance is historically non-empty
and is not rewritten or replaced. 87-task counts stay 0/62/12/13 in
this increment.

## R4 — deferred

I-045 temporal inpaint, CoreML/ONNX conversion, typography,
cross-device v1.7/v1.8, schema v10, I-004 attach, paid APIs, BiRefNet,
LaMa, and every later model pack remain out of this slice. T-4 and
the overall program stay unfinished.
