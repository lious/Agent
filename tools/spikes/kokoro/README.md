# tools/spikes/kokoro — official Linux Kokoro-82M run path (Increment 4.53)

Already-planned s8s / V-014 bindings:

- `setup_runtime.sh` — install official hexgrad/kokoro 0.9.4
  (`dfb907a02bba8152ca444717ca5d78747ccb4bec`) and official
  hexgrad/misaki 0.9.4 (`fba1236595f2d2bf21d414ba6e57d25256afada3`)
  plus CPU torch outside the git work tree. Downloads official
  `config.json` and pretrained `voices/*.pt` runtime assets from
  hexgrad/Kokoro-82M. Does not download `kokoro-v1_0.pth` (the
  already-installed official pack).
- `studio_kokoro_run.py` — Linux run path: official Misaki G2P,
  official KModel loaded from the already-installed official
  `kokoro-82m@1.0.0` checkpoint, 24 kHz mono output. Unknown
  phonemes raise `PHONEME_UNSUPPORTED` instead of being silently
  skipped. Long text is split on legal phoneme boundaries and is
  not hard-truncated. English OOD-word fallback uses system Debian
  espeak-ng (GPL-3); that data is not copied into the Studio pack
  or the git work tree and is not relicensed as Apache-2.0.
  Inference is offline (network request count = 0). TTS is not
  singing. The original file is never overwritten.
- `run_probe.py` — objective V-014 probe. English net-text
  re-recognition CER uses the already-official whisper.cpp +
  whisper-base path when present. The human intelligibility median
  is not invented. Official Chinese gold is not invented.

The runner does not download weights. The Dart loader
`KokoroLinuxRuntime` reuses `packages/studio_model_install`,
verifies the pinned sha256, and re-downloads through the shared
module only when the pin is missing or the digest fails.

Default wrapper after setup:

`/workspace/toolchains/kokoro-runtime/bin/studio-kokoro-run`
