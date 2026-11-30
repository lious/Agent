# s10 official Linux MobileSAM vit_t run path and V-011 probe bindings v1 (Increment 4.57)

Status: official PLAN plus an implementation slice.
Base `6766b5c3b20eb500d2c6289237235d78cd77bda5` was clean and matched
origin/feat/studio-foundation-20261125 before editing. Owner grant
t189u / t190u authorizes continuing official weights and advancing one
model and one feature at a time. This increment continues the same
model and feature as Increment 4.56: `mobilesam-vit-t@1.0.0` for I-043 /
V-011. It is not typography, XD v1.8, schema v10, I-004 attach, or a
SAM 2 / BiRefNet / LaMa pin or runtime, and it does not invent
`rnnoise@1.0.0` or a SCUNet Studio pack id.

## R1 — scope and non-claims

This increment officializes the already-planned s6b / s8o Linux
MobileSAM run path that
[s10 mobilesam-vit-t official pack pin v1](s10-mobilesam-vit-t-official-pack-pin-v1.md)
recorded as missing, and implements that path so it loads the
already-installed official pack through the shared
`packages/studio_model_install` module. Feature code must not invent a
second downloader. The pack is not re-downloaded unless the pin is
missing or a pinned digest fails.

It does not invent a fake mask engine, does not use unofficial or
third-party quantizations, does not treat the official ONNX export
script as already exporting the TinyViT image encoder, does not
extrapolate README GPU/Mac demo timings to mobile, does not invent a
CUDA/CoreML/mobile success this machine does not have, does not treat
a binary mask as matting, does not treat matting as background fill,
does not overwrite source media, does not auto-promote a missing local
model to a paid cloud job, does not mint a Studio signature, and does
not mark the pack licensed or granted. `user_version` stays 9.
`LICENSE.core` is not touched. Weight files are not committed. Frozen
I-043 suites are not rewritten.

## R2 — official runtime pin

s8o: ChaoningZhang/MobileSAM vit_t and official
`weights/mobile_sam.pt` are the default lightweight point/box mask
route. The official ONNX script exports the decoder and does not prove
that the full TinyViT encoder/decoder already runs on a phone.
s6b R05: complete encoder + decoder and padding inverse mapping must
be honest before opening intelligent point/box as delivered. The
official export script exports the prompt encoder + mask decoder with
`image_embeddings` input; the image encoder cannot be treated as
already exported. README GPU 12ms / Mac i5 timings cannot be
extrapolated to mobile.
s8u: a missing local model is not auto-promoted to a paid cloud job;
`MODEL_NOT_INSTALLED` and `MODEL_ABI_UNVERIFIED` stay named errors.
Manual editing stays possible (ADR 0237).
`MODEL_MISSING_BLOCKS_MANUAL_EDIT` remains forbidden.

The official Linux runtime is:

- inference library: ChaoningZhang/MobileSAM, source revision
  `f706ad9c4eb7f219c00d9050e46328518ffb65d2`
- official CPU torch 2.3.1+cpu / torchvision 0.18.1+cpu; TinyViT
  dependency timm 0.9.16 (needed by official `tiny_vit_sam.py`).
  `weights_only=True`, `map_location=cpu`. No CUDA or CoreML is claimed.
- model payload: the already-installed official pack
  `/workspace/studio-model-packs/mobilesam-vit-t@1.0.0/versions/1.0.0/mobile_sam.pt`
  (sha256
  `6dbb90523a35330fedd7f1d3dfc66f995213d81b29a5ca8108dbcdd4e37d6c2f`,
  40728226 bytes, sourceRevision
  `a509aac54fdd7af59f843135f2f7cee307283c88`)
- path: official TinyViT encoder + official prompt encoder + official
  mask decoder, then official `postprocess_masks` padding inverse to
  the original image size
- conversion route: none for the delivered path. Official
  `scripts/export_onnx_model.py` is documented as prompt-encoder +
  mask-decoder only and is not used as the run path.
- entry: `studio-mobilesam-run`
  (`tools/spikes/mobilesam/studio_mobilesam_run.py`), official CPU,
  installed outside the git work tree
- output: a binary mask at the original image size; inference network
  requests = 0; locked tiles of a provided base mask stay unchanged

The Dart API is `MobileSamLinuxRuntime` in
`packages/studio_image_editor`. Frozen I-043 tests are not rewritten.

## R3 — V-011 measurements

V-011 remainingAcceptance stays exactly:

可见对象mask IoU中位目标≥0.85；人工锁区像素变化=0；填充审片中位≥3.5/5；所有处理网络调用=0。

The official probe is `python tools/spikes/mobilesam/run_probe.py
--profile <FROZEN_PROFILE> --report artifacts/acceptance/V-011.json`
(also `tools/acceptance/cases/v011.py`). `--report` writes only that
path and does not also write in-tree evidence. Objective clauses that
can be honestly measured on this host are recorded: locked-region
pixel change = 0 on a constructed fixture, and processing network
request count = 0. The visible-object mask IoU median and the
fill-review median are not invented and are not measured. A
constructed-fixture IoU on a synthetic rectangle, if recorded, is a
technical smoke test only and is not official gold and not a median.

V-011 stays blocked and I-043 stays partial unless official
remainingAcceptance is actually fully met. I-043 remainingAcceptance
is historically non-empty and is not rewritten. 87-task counts stay
0/62/12/13 in this increment.

## R4 — deferred

Human visible-object IoU median listening/review, fill-review median,
ORT/CoreML numeric checks, typography, cross-device v1.7/v1.8, schema
v10, I-004 attach, paid APIs, SAM 2, BiRefNet, LaMa, and every later
model pack remain out of this slice. T-4 and the overall program stay
unfinished.
