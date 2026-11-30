# s10 official Linux RealESRGAN_x4plus run path and V-013 probe bindings v1 (Increment 4.51)

Status: official PLAN plus an implementation slice.
Base `115794a398f5c4a503fdaaf1c51a4e4a7ad13584` was clean and matched
origin/feat/studio-foundation-20261125 before editing. Owner grant
t189u / t190u authorizes continuing official weights and advancing one
model and one feature at a time. This increment continues the same
model and feature as Increment 4.50: `realesrgan-x4plus@1.0.0` for
I-048 / V-013. It is not an RNNoise, typography, XD v1.8, schema v10,
I-004 attach, I-043 SAM/LaMa, or I-044 SAM2 slice, and it does not
continue Demucs or Whisper leftovers.

## R1 — scope and non-claims

This increment officializes the already-planned s8o / s8t Linux image
SR ncnn CPU/Vulkan target that
[s10 realesrgan-x4plus official pack pin v1](s10-realesrgan-x4plus-official-pack-pin-v1.md)
recorded as missing, and implements that path so it loads the
already-installed official pack through the shared
`packages/studio_model_install` module. Feature code must not invent a
second downloader. The pack is not re-downloaded unless the pin is
missing or the pinned digest fails.

It does not invent a Vulkan pass on a host without Vulkan, does not
use unofficial or third-party quantizations, `anime_6B`, `x4v3`, or
old portable ncnn zips in place of the official pin, does not claim
ncnn direct Metal zero-copy, does not claim video frame-by-frame is
flicker-free, does not release video because an image pass passed
(`VIDEO_GATE_INDEPENDENT`), does not overwrite the original, does not
auto-accept `V013_GATE_UNMET`, does not auto-apply failed frames, does
not drop watermark or text warnings, does not treat a copyright
watermark as removable, does not hold the full film in RAM, does not
auto-promote a missing local model to a paid cloud job, does not
invent a fake upscaler, and does not equate upscale factor with new
real detail. It does not invent `rnnoise@1.0.0` or a new SCUNet
Studio pack id. `user_version` stays 9. `LICENSE.core` is not
touched. Weight files and converted ncnn artifacts are not committed.

## R2 — official runtime pin

s8o: “RealESRGAN_x4plus官方模型/项目BSD-3-Clause，ncnn BSD-3-Clause，走官方Real-ESRGAN-ncnn-vulkan转换路线”; “SR图片ncnn CPU/Vulkan目标，视频逐帧有闪烁风险。iOS CPU、MoltenVK另验，不宣称ncnn直接Metal零拷贝。”
s8t: RealESRGAN_x4plus is RRDB x4; RGB f32 `[1,3,H,W][0,1]` →
`[1,3,4H,4W]`; ncnn input names and channel order come from the
official conversion pack; do not feed OpenCV BGR as RGB; scale 4 is
not new real detail; tile with coreTile plus bilateral halo, crop
`halo*scale`, write only the non-overlapping core; odd/narrow tails
must not drop pixels; initial halo 32 is a to-be-calibrated policy;
OOM reduces coreTile and keeps necessary halo; no silent scale/model
change; 2x delivery is a deterministic downsample of the x4 candidate.

The official Linux conversion and runtime are:

- conversion document: xinntao/Real-ESRGAN v0.3.0
  `docs/ncnn_conversion.md`, source revision
  `fa4c8a03ae3dbc9ea6ed471a6ab5da94ac15c2ea`
- official tools: `scripts/pytorch2onnx.py` (with the documented
  modifications in ADR 0334), Tencent/ncnn `onnx2ncnn` and
  `ncnnoptimize` fp16 flag 1 from tag 20261020, source revision
  `7e36d25cb153092ba87a60530455c7376fedf452`; official RRDBNet from
  BasicSR v1.4.2 `651835a1b9d38dbbdaf45750f56906be2364f01a`
- blob names after conversion: `data` and `output`; channel order RGB
- model payload: the already-installed official pack
  `/workspace/studio-model-packs/realesrgan-x4plus@1.0.0/versions/1.0.0/RealESRGAN_x4plus.pth`
  (sha256 `4fa0d38905f75ac06eb49a7951b426670021be3018265fd191d2125df9d682f1`,
  67040989 bytes)
- converted artifacts (outside the work tree, not committed):
  `/workspace/toolchains/realesrgan-runtime/models/realesrgan-x4.param`
  (sha256 `8ce663a626384752718afcdab0f4f1392a34b0dafa4072160eeed51196c705c3`,
  238845 bytes) and `realesrgan-x4.bin`
  (sha256 `3fd05236a1df65c032f0284eefbd893b178c1a258ea367d9fb9dfc29e4a4d631`,
  33424520 bytes)
- entry: `studio-realesrgan-run`
  (`tools/spikes/realesrgan/studio_realesrgan_run.py` plus
  `studio_realesrgan_infer.cpp`), official ncnn CPU, installed
  outside the git work tree
- this host: no Vulkan ICD / no `/dev/dri`; backend is CPU; Vulkan is
  not invented
- product tiling: coreTile 32, calibrated halo 96, reflect-101 padding

A missing pack is `MODEL_NOT_INSTALLED`. A missing or failed official
runner is `MODEL_ABI_UNVERIFIED`. Manual editing stays possible
(ADR 0237). The Dart API is `RealesrganLinuxRuntime` in
`packages/studio_image_tools`. Frozen I-048 tests under
`test/upscale/tiles_encode/` are not rewritten.

This slice does not invent the full `native/studio_inference/` or
`workers/studio_torch_local/` product framework listed in s8o. The
already-planned s8o / s8t Linux image-SR path plus this official
conversion and ncnn CPU install are the official bindings landed here.

## R3 — V-013 measurements

V-013 remainingAcceptance stays exactly:

合成tile接缝目标≤2/255；静止patch帧间归一RMS目标≤0.03；文字/水印不得无提示替换；失败帧候选不能自动应用。

The official probe is `python tools/spikes/realesrgan/run_probe.py
--profile <FROZEN_PROFILE> --report artifacts/acceptance/V-013.json`
(also `tools/acceptance/cases/v013.py`). Materials are a
constructed-truth 128x128 synthetic fixture. Tile seam is the max abs
difference versus a full-image golden in a 2-pixel band around every
interior stitch line, reported as /255. Still-patch inter-frame
normalized RMS is `sqrt(mean(((frame1-frame2)/255)^2))` on two
independent runs of the same still; this is not video qualification
and is not a flicker-free video claim. Watermark/text and failed-frame
clauses are protocol gates (`WATERMARK_WARNING_REQUIRED`,
`RIGHTS_FORBIDDEN`, `FAILED_FRAME_NOT_AUTO_APPLIED`,
`V013_GATE_UNMET`) and are re-checked by the frozen I-048 suite and
the new runtime suite; they are not invented.

V-013 stays blocked and I-048 stays partial unless official
remainingAcceptance is actually fully met. 87-task counts stay
0/62/12/13 in this increment. Image qualification does not release
video.

## R4 — deferred

SCUNet real runtime, video frame-by-frame qualification, phone /
Vulkan / Metal / other-backend qualification, typography,
cross-device v1.8, schema v10, I-004 attach, source-interval crop /
MP4 burn-in, I-043 SAM/LaMa, I-044 SAM2, paid APIs, and every later
model pack remain out of this slice. T-4 and the overall program stay
unfinished.
