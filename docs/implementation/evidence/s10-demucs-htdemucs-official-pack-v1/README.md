# Increment 4.48 — official demucs-htdemucs@1.0.0 pin and install

Base `44b481a6fbbf7ecd9f47efd98b4168e25d00b43a` was clean and matched
origin/feat/studio-foundation-20261125 before editing.

This increment officializes and implements
[s10 demucs-htdemucs official pack pin v1](../../../studio/spec/s10-demucs-htdemucs-official-pack-pin-v1.md)
and ADR 0331 under t189u / t190u:

- official pack `demucs-htdemucs@1.0.0` is pinned to the official
  facebookresearch/demucs v4 Hybrid Transformer `htdemucs` checkpoint
  (`955717e8-8726e21a.th`), not the `htdemucs_ft` four-model bag
- sourceRevision is v4.0.1
  `ef66d254cd6d558e207eeff2c4b8d053db2e77dd`
- production verify is the pinned upstream sha256 and size, plus
  recorded MIT project license evidence; commercial-grant evidence
  stays unknown / missing with allow_with_warning
- no Studio publisher root or signature is invented or forged
- install reuses `packages/studio_model_install`; feature code does
  not invent a second downloader
- the pack is installed at
  `/workspace/studio-model-packs/demucs-htdemucs@1.0.0/versions/1.0.0/955717e8-8726e21a.th`
  (outside the git work tree) through `ModelPackInstaller`
- measured sha256 matches the pin
- already-installed `whisper-base@1.0.0` is kept
- this is not a Demucs inference runtime and not V-010 qualification

Official checks:

- `packages/studio_model_install` `model_pack_official_demucs_test.dart`
- existing `studio_model_install` suites still pass, including the
  4.45 official whisper pin tests
- `dart analyze packages/studio_model_install` (0 errors / 0 warnings)
- `tools/tests/test_s10_demucs_htdemucs_official_pack.py`
- frozen s10 install / lifecycle / ids / ready / verify-license checks
  still pass
- frozen I-047 suites are not rewritten
- V-010 remains blocked; I-047 remains partial
