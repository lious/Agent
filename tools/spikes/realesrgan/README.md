# tools/spikes/realesrgan — official Linux RealESRGAN_x4plus run path (Increment 4.51)

Already-planned s8o / s8t / V-013 bindings:

- `setup_runtime.sh` — install official xinntao/Real-ESRGAN v0.3.0
  (`fa4c8a03ae3dbc9ea6ed471a6ab5da94ac15c2ea`) conversion scripts,
  official Tencent/ncnn 20261020
  (`7e36d25cb153092ba87a60530455c7376fedf452`) CPU tools and library,
  and official BasicSR v1.4.2, all outside the git work tree. Converts
  the already-installed official `realesrgan-x4plus@1.0.0` `.pth`
  through `docs/ncnn_conversion.md`. Does not re-download weights.
  Does not invent a Vulkan pass.
- `convert_official.py` — official conversion route with the
  documented `pytorch2onnx.py` modifications (ADR 0334).
- `studio_realesrgan_infer.cpp` / `studio_realesrgan_run.py` — Linux
  run path: verify the pinned official `.pth` digest, load official
  converted ncnn `data`/`output` RGB x4, tile with coreTile plus
  bilateral halo, crop `halo*scale`, write only the non-overlapping
  core, reflect-101 padding. Official default halo is the calibrated
  value 96 (s8t initial 32 did not meet the golden-seam target;
  official torch shows the same gap). The original file is never
  overwritten. Scale 4 is not claimed as new real detail.
- `run_probe.py` — objective V-013 probe on a constructed-truth
  128x128 synthetic fixture. Still-patch inter-frame RMS is not video
  qualification. Watermark/text and failed-frame clauses are protocol
  gates, not invented passes.

The runner does not download weights. The Dart loader
`RealesrganLinuxRuntime` reuses `packages/studio_model_install`,
verifies the pinned sha256, and re-downloads through the shared module
only when the pin is missing or the digest fails.

Default wrapper after setup:

`/workspace/toolchains/realesrgan-runtime/bin/studio-realesrgan-run`
