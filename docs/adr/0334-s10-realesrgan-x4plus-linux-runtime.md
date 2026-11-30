# ADR 0334 — Official Linux image-SR run path for the installed realesrgan-x4plus@1.0.0 pack

## Status

Accepted for Increment 4.51. Owner grant t189u / t190u authorizes
continuing official weight download and advancing one model and one
feature at a time. This increment continues the same model and feature
as Increment 4.50 (`realesrgan-x4plus@1.0.0` / I-048 / V-013). It does
not start the next pack. RNNoise has no pack id and one is not
invented. A new SCUNet Studio pack id is not invented. Demucs and
Whisper leftovers already closed as implementable in Increment
4.47–4.49 are not continued.

## Decision

Officialize the already-planned s8o / s8t Linux image-SR run path now
that Increment 4.50 has pinned and installed the official pack, plus a
Linux ncnn CPU run path that loads that already-installed pack through
the official Real-ESRGAN-ncnn-vulkan conversion route.

The official conversion follows xinntao/Real-ESRGAN v0.3.0
`docs/ncnn_conversion.md` (source revision
`fa4c8a03ae3dbc9ea6ed471a6ab5da94ac15c2ea`): official
`scripts/pytorch2onnx.py` over the already-installed official
`RealESRGAN_x4plus.pth`, official Tencent/ncnn `onnx2ncnn`, official
`ncnnoptimize` in fp16 mode (flag 1), and rename of the input/output
blobs to `data` and `output`. Official ncnn 20261020 (source revision
`7e36d25cb153092ba87a60530455c7376fedf452`) disables the default
`onnx2ncnn` tool build (PR #6324) in favor of pnnx; this increment
still builds the official `onnx2ncnn` sources that remain in that
same ncnn tree, because that is the tool named by the official
Real-ESRGAN conversion document. Converted artifacts stay outside the
git work tree. The official `.pth` is not re-downloaded. No Studio
signature is minted and the pack is not marked licensed or granted.

Documented modifications to official `pytorch2onnx.py`, as that
document says “Remember to modify codes accordingly”: current torch
loads the trusted official package dict with `weights_only=False`;
`params_ema` is preferred when present, matching official
`realesrgan/utils.py`; `torch.onnx.export(..., dynamo=False, opset 11)`
replaces the removed `torch.onnx._export`; dynamic spatial axes are
set so the fully-convolutional x4 RRDB net can run variable tile
sizes. Official RRDBNet comes from official BasicSR v1.4.2
(`651835a1b9d38dbbdaf45750f56906be2364f01a`).

This Linux cloud host has no Vulkan ICD and no `/dev/dri`. Official
Real-ESRGAN-ncnn-vulkan is Vulkan-only and is not invoked. The honest
target is official Tencent ncnn on CPU. A Vulkan pass is not invented.
ncnn direct Metal zero-copy is not claimed. Video frame-by-frame is
not claimed flicker-free. Image qualification does not release video
(`VIDEO_GATE_INDEPENDENT`). Scale 4 is not claimed as new real detail.
The original file is never overwritten. Input is RGB f32 in `[0,1]`
(`/255` then `*255`); OpenCV BGR is not fed as RGB. s8t tiling uses
coreTile plus bilateral halo, crops `halo*scale`, and writes only the
non-overlapping core, with reflect-101 padding. s8t initial halo 32
is a to-be-calibrated policy and did not meet the golden-seam target
on this host; official torch shows the same gap, so this is not an
ncnn conversion error. Calibration on a constructed 128x128 fixture
(coreTile 32) found halo 96 as the first value whose all-stitch
golden maxAbs was ≤2/255. That calibrated halo is the official
default for this Linux CPU path. OOM may reduce coreTile and must
keep the necessary halo; scale and model are not silently changed.

The shared module `packages/studio_model_install` remains the only
downloader. The run path verifies the pinned official upstream sha256
`4fa0d38905f75ac06eb49a7951b426670021be3018265fd191d2125df9d682f1`
and size `67040989`, plus the converted ncnn param/bin digests, and
does not re-download unless the pin is missing or that digest fails.
A missing pack is `MODEL_NOT_INSTALLED`. A missing or failed official
runner is `MODEL_ABI_UNVERIFIED`. Manual editing stays possible when
the runtime or pack is missing (ADR 0237). A missing local model is
not auto-promoted to a paid cloud job. `V013_GATE_UNMET` must not
auto-accept. Failed frames must not be auto-applied.
Watermark/text warnings must not be dropped
(`WATERMARK_WARNING_REQUIRED`); copyright watermarks stay
`RIGHTS_FORBIDDEN`. Full-film resident RAM is forbidden. Unofficial
or third-party quantizations, `anime_6B`, `x4v3`, and old portable
ncnn zips are not used in place of the official pin.

V-013 official remainingAcceptance stays exactly: 「合成tile接缝目标≤2/255；静止patch帧间归一RMS目标≤0.03；文字/水印不得无提示替换；失败帧候选不能自动应用。」 This increment does not rewrite it.
The objective clauses that can be honestly measured on this host are
recorded. V-013 and I-048 are not marked complete unless official
remainingAcceptance is actually fully met. Image qualification does
not release video. 87-task counts stay 0 complete / 62 partial / 12
planned / 13 blocked unless a later increment actually changes them
after remainingAcceptance is met and remainingScope (including
SCUNet and video) is also honestly closed. `user_version` stays 9.
`LICENSE.core` is not touched. Weight files and converted ncnn
artifacts are not git-added.

The Dart API is `RealesrganLinuxRuntime` in
`packages/studio_image_tools`. Frozen I-048 suites under
`packages/studio_image_tools/test/upscale/tiles_encode/` are not
rewritten.

## Consequences

Linux hosts can run real official RealESRGAN_x4plus inference on the
installed official pack via the official conversion and official ncnn
CPU, and emit objective V-013 measurements. Qualification and the
87-task counts are not silently flipped. The next pack is not started.

## Evidence

`docs/implementation/evidence/s10-realesrgan-x4plus-linux-runtime-v1/`.
Increment 4.50 evidence in
`docs/implementation/evidence/s10-realesrgan-x4plus-official-pack-v1/`
stays frozen.

## Follow-up

Do not mark V-013 passed in the 87-task counts until official
remainingAcceptance and remainingScope are actually closed, including
SCUNet and video, which this increment does not invent or release.
Do not invent `rnnoise@1.0.0`. Do not invent a new SCUNet Studio pack
id. Do not claim video frame-by-frame is flicker-free. Do not claim
ncnn direct Metal zero-copy. Do not claim magnification equals new
real detail. The next increment may take the next already-official
pack and feature, one at a time, or continue V-013 if SCUNet/video
work is honestly opened. Do not open paid APIs. Do not merge to main.
Do not commit weights.
