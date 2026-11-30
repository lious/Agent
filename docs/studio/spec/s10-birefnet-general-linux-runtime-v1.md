# s10 official Linux BiRefNet general run path and V-011 probe bindings v1 (Increment 4.61)

Status: official PLAN plus an implementation slice.
Base `6d12f87e401dad174b14c016da5f7883398186df` was clean and matched
origin/feat/studio-foundation-20261125 before editing. Owner grant
t189u / t190u authorizes continuing official weights and advancing one
model and one feature at a time. This increment continues the same
model and feature as Increment 4.60: `birefnet-general@1.0.0` for I-043 /
V-011. It is not typography, XD v1.8, schema v10, I-004 attach, I-045,
or a LaMa pin or runtime, and it does not invent `rnnoise@1.0.0` or a
SCUNet Studio pack id.

## R1 — scope and non-claims

This increment officializes the already-planned s6b / s8o Linux
BiRefNet general run path that
[s10 birefnet-general official pack pin v1](s10-birefnet-general-official-pack-pin-v1.md)
recorded as missing, and implements that path so it loads the
already-installed official pack through the shared
`packages/studio_model_install` module. Feature code must not invent a
second downloader. The pack is not re-downloaded unless the pin is
missing or a pinned digest fails.

It does not invent a fake matting engine, does not load HR / lite /
matting variants or unofficial quantizations as if they were this
pack, does not use `trust_remote_code` or
`transformers.from_pretrained`, does not invent a CUDA/CoreML/mobile
success this machine does not have, does not treat a binary mask as
matting, does not treat matting as background fill, does not
overwrite source media, does not auto-promote a missing local model
to a paid cloud job, does not mint a Studio signature, and does not
mark the pack licensed or granted. Official `refine_foreground` is an
RGB foreground estimator and is not the delivered run path.
`user_version` stays 9. `LICENSE.core` is not touched. Weight files
are not committed. Frozen I-043 suites are not rewritten.
`EraseLayerSession.proposeSmartMask` / `proposeMatting` product
wiring is left unopened.

## R2 — official runtime pin

s8o: ZhengPeng7/BiRefNet and the official HF card are MIT.
BiRefNet is high-resolution foreground probability / fine-edge
candidate, not background fill, and does not guarantee physical alpha
for transparent materials. Desktop Torch is the baseline; phone
lite/ONNX quantization needs an independent pack.
s6b R05: BiRefNet high-precision matting is an independent profile,
not background fill.
s8u: a missing local model is not auto-promoted to a paid cloud job;
`MODEL_NOT_INSTALLED` and `MODEL_ABI_UNVERIFIED` stay named errors.
Manual editing stays possible (ADR 0237).
`MODEL_MISSING_BLOCKS_MANUAL_EDIT` remains forbidden.

The official Linux runtime is:

- inference library: ZhengPeng7/BiRefNet, source revision
  `847fd9c325820b8b1649306d9f5afe0daf937f39`
- official CPU torch 2.5.1+cpu / torchvision 0.20.1+cpu / CPython
  3.10.22. Official FP16 `model.safetensors` is loaded onto CPU
  float32. `bb_pretrained=False`. No CUDA or CoreML is claimed.
  `trust_remote_code` is not used.
- model payload: the already-installed official pack
  `/workspace/studio-model-packs/birefnet-general@1.0.0/versions/1.0.0/model.safetensors`
  (sha256
  `9ab37426bf4de0567af6b5d21b16151357149139362e6e8992021b8ce356a154`,
  444473596 bytes, sourceRevision
  `6a62b7dcfa18a3829087877fb16c8006831e4220`)
- path: official `BiRefNet(bb_pretrained=False)` + official
  `safetensors.torch.load_file` + official `check_state_dict`, official
  1024x1024 ImageNet-normalized resize, official sigmoid probability,
  official bilinear interpolate back to the original size
  (`align_corners=True`)
- conversion route: none for the delivered path. Official ONNX
  conversions, if used later, need an independent pack. Official
  `refine_foreground` is not this run path.
- entry: `studio-birefnet-run`
  (`tools/spikes/birefnet/studio_birefnet_run.py`), official CPU,
  installed outside the git work tree
- output: a foreground-probability matte at the original image size;
  inference network requests = 0; locked tiles of a provided base
  matte stay unchanged

The Dart API is `BirefnetLinuxRuntime` in
`packages/studio_image_editor`. Frozen I-043 tests are not rewritten.

## R3 — V-011 measurements

V-011 remainingAcceptance stays exactly:

可见对象mask IoU中位目标≥0.85；人工锁区像素变化=0；填充审片中位≥3.5/5；所有处理网络调用=0。

The official probe is `python tools/spikes/birefnet/run_probe.py
--profile <FROZEN_PROFILE> --report artifacts/acceptance/V-011.json`.
`--report` writes only that path and does not also write in-tree
evidence. Objective clauses that can be honestly measured on this
host are recorded: locked-region pixel change = 0 on a constructed
fixture, and processing network request count = 0. The visible-object
mask IoU median and the fill-review median are not invented and are
not measured. A constructed-fixture IoU on a synthetic ellipse, if
recorded, is a technical smoke test only and is not official gold and
not a median.

V-011 stays blocked and I-043 stays partial unless official
remainingAcceptance is actually fully met. I-043 remainingAcceptance
is historically non-empty and is not rewritten. 87-task counts stay
0/62/12/13 in this increment.

## R4 — deferred

Human visible-object IoU median listening/review, fill-review median,
ORT/CoreML numeric checks, typography, cross-device v1.7/v1.8, schema
v10, I-004 attach, I-045, paid APIs, LaMa, official lite/HR/matting
or ONNX packs, and every later model pack remain out of this slice.
T-4 and the overall program stay unfinished.
