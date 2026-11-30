# Increment 4.45 — official whisper-base@1.0.0 pin and install

Base `50f2eddc462d716a42f693d8deea96ff17cda058` was clean and matched
origin/feat/studio-foundation-20261125 before editing.

This increment officializes and implements
[s10 whisper-base official pack pin v1](../../../studio/spec/s10-whisper-base-official-pack-pin-v1.md)
and ADR 0328 under t189u / t190u:

- official pack `whisper-base@1.0.0` is pinned to the official
  whisper.cpp multilingual `ggml-base.bin`
- production verify is the pinned upstream sha256 and size, plus
  recorded MIT license evidence; commercial-grant evidence stays
  unknown / missing with allow_with_warning
- no Studio publisher root or signature is invented or forged
- `packages/studio_model_install` gains a filesystem store, HTTP Range
  transport, and uninstall; feature code does not invent a second
  downloader
- the pack is installed at
  `/workspace/studio-model-packs/whisper-base@1.0.0/versions/1.0.0/ggml-base.bin`
  (outside the git work tree) through `ModelPackInstaller`
- measured sha256 matches the pin
- this is not a whisper.cpp runtime and not V-009 qualification

Official checks:

- `packages/studio_model_install` `model_pack_official_whisper_test.dart`
- existing `studio_model_install` suites still pass
- `dart analyze packages/studio_model_install` (0 errors / 0 warnings)
- `tools/tests/test_s10_whisper_base_official_pack.py`
- frozen s10 install / lifecycle / ids / ready / verify-license checks
  still pass
- V-009 remains blocked; I-046 remains partial
