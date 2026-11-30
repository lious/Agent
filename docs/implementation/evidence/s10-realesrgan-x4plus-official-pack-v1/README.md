# Increment 4.50 — official realesrgan-x4plus@1.0.0 pin and install

Base `6079eeb13fc8ce132fbab1aff0cde20f3cb99e7c` was clean and matched
origin/feat/studio-foundation-20261125 before editing.

This increment officializes and implements
[s10 realesrgan-x4plus official pack pin v1](../../../studio/spec/s10-realesrgan-x4plus-official-pack-pin-v1.md)
and ADR 0333 under t189u / t190u:

- official pack `realesrgan-x4plus@1.0.0` is pinned to the official
  xinntao/Real-ESRGAN `RealESRGAN_x4plus.pth` checkpoint (v0.1.0
  release), not `RealESRGAN_x4plus_anime_6B`, not
  `realesr-general-x4v3`, and not an unofficial quantization
- sourceRevision is v0.1.0
  `4c05b20cb30aded73ed3731848a9fbbf70c7c0ac`
- production verify is the pinned upstream sha256 and size, plus
  recorded BSD-3-Clause project license evidence; commercial-grant
  evidence stays unknown / missing with allow_with_warning
- no Studio publisher root or signature is invented or forged
- install reuses `packages/studio_model_install`; feature code does
  not invent a second downloader
- the pack is installed at
  `/workspace/studio-model-packs/realesrgan-x4plus@1.0.0/versions/1.0.0/RealESRGAN_x4plus.pth`
  (outside the git work tree) through `ModelPackInstaller`
- measured sha256 matches the pin
- already-installed `whisper-base@1.0.0` and `demucs-htdemucs@1.0.0`
  are kept
- this is not a RealESRGAN/ncnn inference runtime and not V-013
  qualification

Official checks:

- `packages/studio_model_install` `model_pack_official_realesrgan_test.dart`
- existing `studio_model_install` suites still pass, including the
  4.45 official whisper and 4.48 official demucs pin tests
- `dart analyze packages/studio_model_install` (0 errors / 0 warnings)
- `tools/tests/test_s10_realesrgan_x4plus_official_pack.py`
- frozen s10 install / lifecycle / ids / ready / verify-license checks
  still pass
- frozen I-048 suites are not rewritten
- V-013 remains blocked; I-048 remains partial
