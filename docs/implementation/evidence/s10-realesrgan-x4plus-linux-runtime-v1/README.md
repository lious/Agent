# Evidence — s10 RealESRGAN_x4plus Linux runtime v1 (Increment 4.51)

Increment 4.51 officializes the already-planned s8o / s8t Linux
image-SR run path and implements it with official
xinntao/Real-ESRGAN v0.3.0 conversion
(`fa4c8a03ae3dbc9ea6ed471a6ab5da94ac15c2ea`) plus official
Tencent/ncnn 20261020 CPU
(`7e36d25cb153092ba87a60530455c7376fedf452`) on the
already-installed official `realesrgan-x4plus@1.0.0` pack.

- Official `.pth` was not re-downloaded. On-disk sha256 still matches
  Increment 4.50:
  `4fa0d38905f75ac06eb49a7951b426670021be3018265fd191d2125df9d682f1`
  (67,040,989 bytes).
- Conversion followed `docs/ncnn_conversion.md`: official
  `pytorch2onnx.py` (documented modifications in ADR 0334), official
  `onnx2ncnn`, official `ncnnoptimize` fp16 flag 1, blob names `data`
  and `output`. Converted artifacts stay outside the work tree;
  digests are in `conversion-report.json`.
- This Linux cloud host has no Vulkan ICD and no `/dev/dri`. The
  official Real-ESRGAN-ncnn-vulkan executable is Vulkan-only and was
  not used. Backend is CPU. A Vulkan pass was not invented. ncnn
  direct Metal zero-copy is not claimed.
- `whisper-base@1.0.0` and `demucs-htdemucs@1.0.0` were kept.
- s8t initial halo 32 did not meet the golden-seam target; official
  torch shows the same gap. Calibrated halo 96 is the official default
  for this path (see `v013-report.json`).
- Objective V-013 clauses were measured on a constructed 128x128
  synthetic fixture. Tile-seam max abs was 1/255 (≤2/255). Still-patch
  inter-frame normalized RMS was 0 (≤0.03). Watermark/text and
  failed-frame gates still hold. Official remainingAcceptance clauses
  were met on this image-still path. Video is not released
  (`VIDEO_GATE_INDEPENDENT`). V-013 is not marked passed in the
  87-task counts. I-048 stays partial. Weights were not committed.
  `LICENSE.core` was not touched. `user_version` stayed 9.
