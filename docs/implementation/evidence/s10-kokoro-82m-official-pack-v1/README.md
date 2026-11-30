# Increment 4.52 — official kokoro-82m@1.0.0 pin and install

Base `ccc8779f7b9b0c5f9a24032b5ca6a6d9d5c49978` was clean and matched
origin/feat/studio-foundation-20261125 before editing.

This increment officializes and implements
[s10 kokoro-82m official pack pin v1](../../../studio/spec/s10-kokoro-82m-official-pack-pin-v1.md)
and ADR 0335 under t189u / t190u:

- official pack `kokoro-82m@1.0.0` is pinned to the official
  hexgrad/Kokoro-82M `kokoro-v1_0.pth` checkpoint, not
  `kokoro-v0_19.pth`, not an unofficial quantization, and not the
  sherpa-onnx `kokoro-multi-lang-v1_0` example tarball
- sourceRevision is the Hugging Face commit that first published
  this v1.0 weight, `41e5892b9d8b43e56fc560f892312a328a410973`
- production verify is the pinned upstream sha256 and size, plus
  recorded Apache-2.0 project license evidence; commercial-grant
  evidence stays unknown / missing with allow_with_warning
- no Studio publisher root or signature is invented or forged
- install reuses `packages/studio_model_install`; feature code does
  not invent a second downloader
- the pack is installed at
  `/workspace/studio-model-packs/kokoro-82m@1.0.0/versions/1.0.0/kokoro-v1_0.pth`
  (outside the git work tree) through `ModelPackInstaller`
- measured sha256 matches the pin
- already-installed `whisper-base@1.0.0`, `demucs-htdemucs@1.0.0`,
  and `realesrgan-x4plus@1.0.0` are kept
- this is not a Kokoro inference runtime, not a G2P frontend, and
  not V-014 qualification

Official checks:

- `packages/studio_model_install` `model_pack_official_kokoro_test.dart`
- existing `studio_model_install` suites still pass, including the
  4.45 official whisper, 4.48 official demucs, and 4.50 official
  realesrgan pin tests
- `dart analyze packages/studio_model_install` (0 errors / 0 warnings)
- `tools/tests/test_s10_kokoro_82m_official_pack.py`
- frozen s10 install / lifecycle / ids / ready / verify-license checks
  still pass
- frozen I-049 suites are not rewritten
- V-014 remains planned; I-049 remains partial
