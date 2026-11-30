# Increment 4.56 — official mobilesam-vit-t@1.0.0 pin and install

Base `8e861993230d83828b9457f9b0cbc9165f5cb97b` was clean and matched
origin/feat/studio-foundation-20261125 before editing.

This increment officializes and implements
[s10 mobilesam-vit-t official pack pin v1](../../../studio/spec/s10-mobilesam-vit-t-official-pack-pin-v1.md)
and ADR 0339 under t189u / t190u:

- official pack `mobilesam-vit-t@1.0.0` is pinned to the official
  ChaoningZhang/MobileSAM `weights/mobile_sam.pt` checkpoint for
  `vit_t`, not MobileSAMv2, not EfficientSAM, not SAM 2, and not an
  unofficial or third-party ONNX/CoreML/quantized conversion
- sourceRevision is the GitHub commit that last changed this
  weight, `a509aac54fdd7af59f843135f2f7cee307283c88`; the same
  object is unchanged at official master
  `f706ad9c4eb7f219c00d9050e46328518ffb65d2`
- production verify is the pinned upstream sha256 and size, plus
  recorded Apache-2.0 project license evidence; commercial-grant
  evidence stays unknown / missing with allow_with_warning
- no Studio publisher root or signature is invented or forged
- install reuses `packages/studio_model_install`; feature code does
  not invent a second downloader
- the pack is installed at
  `/workspace/studio-model-packs/mobilesam-vit-t@1.0.0/versions/1.0.0/mobile_sam.pt`
  (outside the git work tree) through `ModelPackInstaller`
- measured sha256 matches the pin
- already-installed earlier official packs are kept
- this is not a MobileSAM inference runtime, not an ONNX/CoreML
  conversion, and not V-011 qualification

Official checks:

- `packages/studio_model_install` `model_pack_official_mobilesam_test.dart`
- existing `studio_model_install` suites still pass, including the
  official whisper / demucs / realesrgan / kokoro / cosyvoice pin tests
- `dart analyze packages/studio_model_install` (0 errors / 0 warnings)
- `tools/tests/test_s10_mobilesam_vit_t_official_pack.py`
- frozen s10 install / lifecycle / ids / ready / verify-license checks
  still pass
- frozen I-043 / mask suites are not rewritten
- V-011 remains blocked; I-043 remains partial
