# Increment 4.54 — official cosyvoice2-0.5b@1.0.0 pin and install

Base `81a8ad49e488b3c003834fa81e2a0a7ced24acd2` was clean and matched
origin/feat/studio-foundation-20261125 before editing.

This increment officializes and implements
[s10 cosyvoice2-0.5b official pack pin v1](../../../studio/spec/s10-cosyvoice2-0.5b-official-pack-pin-v1.md)
and ADR 0337 under t189u / t190u:

- official pack `cosyvoice2-0.5b@1.0.0` is pinned to the official
  FunAudioLLM/CosyVoice2-0.5B snapshot, not an unofficial
  quantization, not CosyVoice-ttsfrd, and not CosyVoice3 / OpenVoiceV2
- sourceRevision is Hugging Face commit
  `eec1ae6c79877dbd9379285cf8789c9e0879293d`
- production verify is each official file sha256 and size, plus
  recorded Apache-2.0 project license evidence; the pack catalog
  digest is derived only from those official file digests;
  commercial-grant evidence stays unknown / missing with
  allow_with_warning
- no Studio publisher root or signature is invented or forged
- install reuses `packages/studio_model_install`; feature code does
  not invent a second downloader
- the pack is installed at
  `/workspace/studio-model-packs/cosyvoice2-0.5b@1.0.0/versions/1.0.0`
  (outside the git work tree) through
  `ModelPackInstaller.downloadAndInstallSnapshot`
- every measured official file sha256 matches the pin
- already-installed `whisper-base@1.0.0`, `demucs-htdemucs@1.0.0`,
  `realesrgan-x4plus@1.0.0`, and `kokoro-82m@1.0.0` are kept
- this is not a CosyVoice inference runtime and not V-015
  qualification

Official checks:

- `packages/studio_model_install` `model_pack_official_cosyvoice_test.dart`
- existing `studio_model_install` suites still pass, including the
  4.45 official whisper, 4.48 official demucs, 4.50 official
  realesrgan, and 4.52 official kokoro pin tests
- `dart analyze packages/studio_model_install` (0 errors / 0 warnings)
- `tools/tests/test_s10_cosyvoice2_0p5b_official_pack.py`
- frozen s10 install / lifecycle / ids / ready / verify-license checks
  still pass
- frozen I-050 suites are not rewritten
- V-015 remains blocked; I-050 remains partial
