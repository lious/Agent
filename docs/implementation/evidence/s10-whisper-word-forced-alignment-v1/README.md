# Increment 4.47 — official word-level forced alignment on the Linux whisper.cpp run path

Base `e14ce3a79eeaa04bbe6b941706c5510ebb8ffb0e` was clean and matched
origin/feat/studio-foundation-20261125 before editing. Increment 4.46
evidence in `../s10-whisper-cpp-linux-runtime-v1/` is frozen and was
not rewritten.

This increment officializes the already-planned I-046 leftover
「词级 forced alignment」 in
[s10 whisper word forced alignment v1](../../../studio/spec/s10-whisper-word-forced-alignment-v1.md)
and ADR 0330, continuing the same model and feature as Increment 4.46
(`whisper-base@1.0.0` / I-046 / V-009):

- Diagnosis of the Increment 4.46 ~1.2 s word-timestamp offset: the
  official whisper.cpp v1.9.6 token-timestamp energy heuristic packed
  later isolated words about one word-plus-gap too early inside a
  single segment that spanned the 400 ms silences. Time units
  (centiseconds × 10 = ms) and the window origin were not the fault.
- The official runner now aligns the recognized word sequence to
  speech islands in the same 16 kHz mono f32[-1,1] window and emits a
  `words` array. Raw token times are retained as provenance.
- The official probe uses those word starts and may canonicalize
  number words (one↔1) when measuring the already-aligned set.
  Timings are not fabricated. CER/WER are not rewritten by that
  normalization.
- The same already-installed official pack was used
  (sha256 `60ed5bc3dd14eea856493d334349b405782ddcaf0028d4b5df4088345fba2efe`).
  It was not re-downloaded. Demucs was not started. Weights were not
  committed. `LICENSE.core` was not touched. `user_version` stayed 9.

Objective V-009 re-measurement on this Linux cloud host (see
`v009-report.json`):

- official JFK public speech: CER 0, WER 0
- ~5.3-minute concatenated official JFK clean-speech load: CER ≈ 6.58%,
  WER ≈ 6.66%
- clean-speech median CER ≈ 3.29%, median WER ≈ 3.33% (≤ 20%)
- constructed-truth espeak-ng English word ladder: 16 of 16 gold words
  aligned; timestamp errors ms
  [0, 53, 13, 14, 8, 12, 8, 6, 7, 55, 5, 8, 2, 1, 1, 54]; median 8 ms
  (≤ 200 ms). Number-word normalization was used only for alignment
  counting (recognized numerals 1–10 against gold one–ten).
- 20 synthetic silence/music segments: 0 directly auto-accepted
  hallucinations; all 20 flagged `suspectedHallucination`
- official JFK mixed with synthetic white noise reported separately:
  CER 0, WER 0 (the mix uses ffmpeg `anoisesrc` and can differ across
  runs; it is not folded into the clean-speech rate)
- JFK cold RTF ≈ 0.043, hot RTF ≈ 0.043
- no official or licensed Chinese clean-speech gold was available
- human listening scores were not invented; human word-alignment of
  natural speech was not performed

The four official remainingAcceptance clauses are met on this host.
Official Chinese clean-speech gold and human alignment of natural
speech remain unavailable in remainingScope, so V-009 stays blocked
and I-046 stays partial. This is not a V-009 pass claim and not an
I-046 complete claim. Counts stay 0/62/12/13.

Official checks:

- `packages/studio_audio_tools` `whisper_cpp_runtime_test.dart`
- frozen I-046 `i046_asr_proposal_test.dart` still passes
- `dart analyze packages/studio_audio_tools packages/studio_model_install`
- `tools/tests/test_s10_whisper_cpp_linux_runtime.py` (frozen 4.46 checks)
- `tools/tests/test_s10_whisper_word_forced_alignment.py`
- `tools/spikes/asr/build/word_forced_align_test`
- `python tools/spikes/asr/run_probe.py --profile SMALL-AI-linux-cloud
  --report artifacts/acceptance/V-009.json`
