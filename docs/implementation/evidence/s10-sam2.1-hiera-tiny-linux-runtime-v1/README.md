# Increment 4.59 — official Linux SAM 2.1 Hiera Tiny run path

Base `3d2036a5e60ba1849e1ac36184e181c364e514f3` was clean and matched
origin/feat/studio-foundation-20261125 before editing.

This increment officializes and implements
[s10 sam2.1-hiera-tiny Linux runtime v1](../../../studio/spec/s10-sam2.1-hiera-tiny-linux-runtime-v1.md)
and ADR 0342 under t189u / t190u:

- official pack `sam2.1-hiera-tiny@1.0.0` is already installed; the
  pinned sha256 still matched, so the weight was not re-downloaded
- official facebookresearch/sam2 source
  `2b90b9f5ceec907a1c18123530e92e794ad901a4` runs on CPU torch
  2.5.1+cpu, with official `_load_checkpoint` using
  `weights_only=True`
- this is SAM 2.1, not SAM 2.0 `sam2_hiera_tiny.pt`, and not SAM 3
- the delivered path is official `build_sam2_video_predictor` +
  `propagate_in_video`; no ONNX/CoreML conversion is used
- official CUDA kernels are not built; official `fill_holes`
  post-processing is skipped as described in official INSTALL.md
- a confirmed cut clears memory with official `reset_state` and does
  not inherit identity
- locked tiles of a provided base mask are not overwritten
- processing network requests were 0 on this host
- this is not V-012 qualification; IoU, identity-switch field, and
  temporal-inpaint review medians are not invented
- frozen MaskTrackService suites and
  `MaskTrackService.propagateMemory` are not rewritten

Official checks:

- `packages/studio_video_tools` `sam21_linux_runtime_test.dart`
- frozen I-044 suites still pass and are not rewritten
- `dart analyze packages/studio_video_tools` (0 errors / 0 warnings)
- `tools/tests/test_s10_sam2.1_hiera_tiny_linux_runtime.py`
- frozen official pack tests and s10 ids/install/lifecycle/ready/
  verify-license checks still pass
- V-012 remains blocked; I-044 remains partial
