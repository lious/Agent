# Reviews — Increment 4.51

- Official xinntao/Real-ESRGAN v0.3.0
  (`fa4c8a03ae3dbc9ea6ed471a6ab5da94ac15c2ea`) conversion scripts and
  official Tencent/ncnn 20261020
  (`7e36d25cb153092ba87a60530455c7376fedf452`) CPU tools/library were
  installed on this Linux cloud host outside the git work tree and
  loaded the already-installed official `realesrgan-x4plus@1.0.0`
  pack. The on-disk `.pth` sha256 still matches the Increment 4.50
  pin. `whisper-base@1.0.0` and `demucs-htdemucs@1.0.0` were kept.
  The pack was not re-downloaded.
- Conversion used official `docs/ncnn_conversion.md` (`params_ema`,
  opset 11, `onnx2ncnn`, `ncnnoptimize` fp16, blobs `data`/`output`).
  Converted param sha256
  `8ce663a626384752718afcdab0f4f1392a34b0dafa4072160eeed51196c705c3`
  and bin sha256
  `3fd05236a1df65c032f0284eefbd893b178c1a258ea367d9fb9dfc29e4a4d631`.
  A comparison of official torch RRDBNet versus the converted ncnn
  CPU path on 16–192 px patches stayed within about 2 gray levels.
- This host has no Vulkan ICD and no `/dev/dri`. Official
  Real-ESRGAN-ncnn-vulkan is Vulkan-only and was not invoked. Backend
  is CPU. A Vulkan pass was not invented. ncnn direct Metal zero-copy
  was not claimed. Video frame-by-frame was not claimed flicker-free.
- s8t initial halo 32 failed the golden-seam target (center-seam max
  76/255). Official torch shows the same gap. Calibration adopted
  halo 96, the first value with all-stitch golden maxAbs ≤2/255.
- Objective V-013 numbers were measured by `run_probe.py` on a
  constructed 128x128 fixture (coreTile 32, halo 96) and recorded in
  `v013-report.json`. Tile-seam max abs 1/255; still-patch normalized
  RMS 0; watermark/text and failed-frame gates still hold. Official
  remainingAcceptance clauses were met on this image-still path.
  Video is not released. SCUNet is not opened. V-013 is not marked
  passed in the 87-task counts. I-048 stays partial.
- The original image was not overwritten. No paid cloud job was
  opened. Weight files and converted ncnn artifacts were not
  git-added. `LICENSE.core` was not touched. `user_version` stayed 9.
  Magnification is not claimed as new real detail.
