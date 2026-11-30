# s10 official sam2.1-hiera-tiny@1.0.0 pack pin and install bindings v1 (Increment 4.58)

Status: official PLAN plus an implementation slice.
Base `04adc0ea7a299117032f5815e9c2b9ecf2374c47` was clean and matched
origin/feat/studio-foundation-20261125 before editing. Owner grant
t189u / t190u authorizes continuing official weights and advancing one
model and one feature at a time. This increment starts the next
already-official Studio pack after MobileSAM: `sam2.1-hiera-tiny@1.0.0`
for I-044 / V-012. It is pin-and-install only. It is not a SAM 2
Linux runtime, not video tracking, not a CoreML/ONNX conversion, not
typography, XD v1.8, schema v10, or I-004 attach, and it does not
also pin BiRefNet or LaMa, or invent `rnnoise@1.0.0` or a SCUNet
Studio pack id. `EraseLayerSession.proposeSmartMask` product wiring
stays unopened. Official complete MobileSAM encoder+decoder
ONNX/CoreML conversion stays deferred.

## R1 — scope and non-claims

This increment officializes the already-planned s8o / s10 pack id
`sam2.1-hiera-tiny@1.0.0` and installs that official upstream
checkpoint through the shared `packages/studio_model_install` module.
Feature code must not invent a second downloader.

It does not invent a fake tracker or inpaint engine, does not use
unofficial or third-party quantizations, does not mix SAM 2.0
`sam2_hiera_tiny.pt` with SAM 2.1, does not start a SAM 2 Linux
runtime, video tracking, or CoreML/ONNX conversion, does not
overwrite source media, does not auto-promote a missing local model
to a paid cloud job, does not mint a Studio signature, and does not
mark the pack licensed or granted. `user_version` stays 9.
`LICENSE.core` is not touched. Weight files are not committed.

## R2 — official pin

s8o: “记忆追踪：sam2.1-hiera-tiny@1.0.0” names facebookresearch/sam2
and official `sam2.1_hiera_tiny.pt`. Official code and checkpoints
are Apache-2.0. SAM 3 uses a separate SAM License, does not inherit
the SAM 2 license, and is not this pack. Desktop memory propagation
is the later run-path target; this slice does not open it. Phone SAM 2
conversion remains an advanced unverified route. Flow warp must not
pose as SAM 2 memory.
s6b R08: SAM 2 official needs Python>=3.10, torch>=2.5.1,
torchvision>=0.20.1; a desktop implementation or benchmark is not a
phone-complete memory-propagation port. Those runtime requirements
are recorded, not satisfied, by this pin.
s8u: a missing local model is not auto-promoted to a paid cloud job;
`MODEL_NOT_INSTALLED` and `MODEL_ABI_UNVERIFIED` stay named errors.
Manual editing stays possible (ADR 0237).

The official Linux pin is a single-file upstream digest:

- URL:
  `https://dl.fbaipublicfiles.com/segment_anything_2/092824/sam2.1_hiera_tiny.pt`
- filename: `sam2.1_hiera_tiny.pt`
- sizeBytes: 156008466
- digestSha256:
  `7402e0d864fa82708a20fbd15bc84245c2f26dff0eb43a4b5b93452deb34be69`
- sourceRevision: `aa9b8722d0585b661ded4b3dff1bd103540554ae`
- official main observed unchanged:
  `2b90b9f5ceec907a1c18123530e92e794ad901a4`
- payloadKind: `torch-pth`
- verifyKind: `upstreamDigest`
- license evidence: official Apache-2.0 LICENSE, termsSha256
  `c71d239df91726fc519c6eb72d318ec65820627232b2f796219e87dcf35d0ab4`;
  commercial-grant evidence stays unknown with `allow_with_warning`

Install path:
`/workspace/studio-model-packs/sam2.1-hiera-tiny@1.0.0/versions/1.0.0/sam2.1_hiera_tiny.pt`.

This slice does not invent the SAM 2 encoder+decoder runtime, video
tracking, the official ONNX/CoreML conversion, or a BiRefNet / LaMa
pin.

## R3 — V-012 / I-044 measurements

V-012 remainingAcceptance stays exactly:

可见标注帧IoU中位目标≥0.75、身份切换=0；时序补全人评≥3.5/5；切镜不传播、锁mask不改；未过高级补全明确no-go。

Those human and IoU medians are not invented. Identity-switch,
cut-non-propagation, and locked-mask measurements are not invented
in the absence of a runtime. V-012 stays blocked. I-044 stays
partial. I-044 remainingAcceptance is historically non-empty
(Increment 2.65 source-PTS / cut / correction officialization plus
later memory-entrypoint sentences) and is not rewritten or replaced.
87-task counts stay 0/62/12/13 in this increment.

## R4 — deferred

SAM 2 Linux run path, video memory propagation, CoreML/ONNX
conversion, typography, cross-device v1.7/v1.8, schema v10, I-004
attach, paid APIs, BiRefNet, LaMa, and every later model pack remain
out of this slice. T-4 and the overall program stay unfinished.
