# tools/spikes/asr — official Linux whisper.cpp run path (Increment 4.46)

Already-planned V-009 bindings:

- `run_probe.py` — objective V-009 probe
- `build_whisper_cpp.sh` — build pinned official whisper.cpp v1.9.6
  (`96ec4d9823e9d0211944172da35f9f29134af990`) outside the git work tree
  and this `studio-whisper-run` wrapper
- `whisper_run.cpp` — Linux run path: loads a caller-supplied official
  ggml (the already-installed `whisper-base@1.0.0` pack), feeds 16 kHz
  mono f32[-1,1] into whisper.cpp's own PCM-to-mel (80 mel bands),
  windows 30 s / 29 s, emits token timestamps and `no_speech_prob`,
  flags silence/music via energy, no-speech, repetition, and
  non-speech event labels, and never starts cloud ASR or diarization

The runner does not download weights. The Dart loader
`WhisperCppLinuxRuntime` reuses `packages/studio_model_install`,
verifies the pinned sha256, and re-downloads through the shared module
only when the pin is missing or the digest fails.

Default binary after a local build:

`/workspace/toolchains/whisper.cpp/build/bin/studio-whisper-run`

Increment 4.47 / ADR 0330 officializes word-level energy forced
alignment (`word_forced_align.h`) on this same runner. The binary
emits a window-level `words` array with island-aligned times and
keeps raw token times as `rawT0Ms` / `rawT1Ms`.
`word_forced_align_test` covers isolated bursts, silence, continuous
speech, and extra short noise islands without loading weights.
