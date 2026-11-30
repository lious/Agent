# Increment 4.46 — official Linux whisper.cpp run path and V-009 probe

Base `7cfc422856d80c26a6056cd05cf05b96dbbb9c5f` was clean and matched
origin/feat/studio-foundation-20261125 before editing.

This increment officializes and implements
[s10 whisper.cpp Linux runtime v1](../../../studio/spec/s10-whisper-cpp-linux-runtime-v1.md)
and ADR 0329 under t189u / t190u, continuing the same model and feature
as Increment 4.45 (`whisper-base@1.0.0` / I-046 / V-009):

- official whisper.cpp v1.9.6 (source revision
  `96ec4d9823e9d0211944172da35f9f29134af990`) is built outside the git
  work tree
- `tools/spikes/asr/studio-whisper-run` loads the already-installed
  official pack through the shared `studio_model_install` module
  (sha256-verified; no re-download in this slice)
- 16 kHz mono f32[-1,1] is fed into whisper.cpp's own PCM-to-mel
  (80 mel bands, multilingual base, 30 s / 29 s windows, token
  timestamps, `no_speech_prob`)
- already-planned `tools/spikes/asr/run_probe.py`,
  `tests/audio/asr_gold/`, and `tools/acceptance/cases/v009.py` are
  officialized
- `requestCloudAsr` stays `TOOL_NOT_ALLOWED`; diarization stays off;
  locked/manual cues are not overwritten; silence/music is not
  auto-accepted
- Demucs and every later pack are not started; `rnnoise@1.0.0` is
  not invented; weights are not committed; `LICENSE.core` is
  untouched; `user_version` stays 9

Objective V-009 measurements on this Linux cloud host (see
`v009-report.json`):

- official JFK public speech: CER 0, WER 0
- ~5.3-minute concatenated official JFK clean-speech load: CER ≈ 6.58%,
  WER ≈ 6.66%
- clean-speech median CER ≈ 3.29%, median WER ≈ 3.33% (≤ 20%)
- constructed-truth espeak-ng English word ladder: aligned
  word-timestamp median error 1238 ms (exceeds 200 ms); 6 of 16 gold
  words aligned (digit words were recognized as numerals)
- 20 synthetic silence/music segments: 0 directly auto-accepted
  hallucinations; all 20 flagged `suspectedHallucination`; no invented
  dialogue emitted
- official JFK mixed with synthetic white noise reported separately:
  CER ≈ 7.23%, WER ≈ 13.64%
- JFK cold RTF ≈ 0.050, hot RTF ≈ 0.058
- no official or licensed Chinese clean-speech gold was available
- human listening scores were not invented; human word-alignment of
  natural speech was not performed

V-009 remainingAcceptance is therefore unmet. V-009 stays blocked.
I-046 stays partial. This is not a pass claim.

Official checks:

- `packages/studio_audio_tools` `whisper_cpp_runtime_test.dart`
- frozen I-046 `i046_asr_proposal_test.dart` still passes
- `dart analyze packages/studio_audio_tools packages/studio_model_install`
  (0 errors / 0 warnings)
- `tools/tests/test_s10_whisper_cpp_linux_runtime.py`
- `python tools/spikes/asr/run_probe.py --profile SMALL-AI-linux-cloud
  --report artifacts/acceptance/V-009.json`
