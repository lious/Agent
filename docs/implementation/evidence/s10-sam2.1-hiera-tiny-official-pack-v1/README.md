# Increment 4.58 — official sam2.1-hiera-tiny@1.0.0 pin and install

Base `04adc0ea7a299117032f5815e9c2b9ecf2374c47` was clean and matched
origin/feat/studio-foundation-20261125 before editing.

This increment officializes and implements
[s10 sam2.1-hiera-tiny official pack pin v1](../../../studio/spec/s10-sam2.1-hiera-tiny-official-pack-pin-v1.md)
and ADR 0341 under t189u / t190u:

- official pack `sam2.1-hiera-tiny@1.0.0` is pinned to the official
  facebookresearch/sam2 SAM 2.1 Hiera Tiny checkpoint
  `sam2.1_hiera_tiny.pt`, not the SAM 2.0 `sam2_hiera_tiny.pt`
  (072824), not SAM 3, and not an unofficial or third-party
  ONNX/CoreML/quantized conversion
- sourceRevision is the official SAM 2.1 Developer Suite commit that
  added the 092824 URLs,
  `aa9b8722d0585b661ded4b3dff1bd103540554ae`; the same official URL
  is still present at official main
  `2b90b9f5ceec907a1c18123530e92e794ad901a4`
- production verify is the pinned upstream sha256 and size, plus
  recorded Apache-2.0 project license evidence; commercial-grant
  evidence stays unknown / missing with allow_with_warning
- no Studio publisher root or signature is invented or forged
- install reuses `packages/studio_model_install`; feature code does
  not invent a second downloader
- the pack is installed at
  `/workspace/studio-model-packs/sam2.1-hiera-tiny@1.0.0/versions/1.0.0/sam2.1_hiera_tiny.pt`
  (outside the git work tree) through `ModelPackInstaller`
- measured sha256 matches the pin
- already-installed earlier official packs are kept
- this is not a SAM 2 inference runtime, not video tracking, not a
  CoreML/ONNX conversion, and not V-012 qualification

Official checks:

- `packages/studio_model_install` `model_pack_official_sam2_test.dart`
- existing `studio_model_install` suites still pass, including the
  official whisper / demucs / realesrgan / kokoro / cosyvoice /
  mobilesam pin tests (the mobilesam suite received a one-line
  surgical update so `packSam21HieraTiny` may now be present)
- `dart analyze packages/studio_model_install` (0 errors / 0 warnings)
- `tools/tests/test_s10_sam2.1_hiera_tiny_official_pack.py`
- frozen s10 install / lifecycle / ids / ready / verify-license checks
  still pass
- frozen I-044 / V-012 suites are not rewritten
- V-012 remains blocked; I-044 remains partial
