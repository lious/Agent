# s10 official Linux whisper.cpp run path and V-009 probe bindings v1 (Increment 4.46)

Status: official PLAN plus an implementation slice.
Base `7cfc422856d80c26a6056cd05cf05b96dbbb9c5f` was clean and matched
origin/feat/studio-foundation-20261125 before editing. Owner grant
t189u / t190u authorizes continuing official weights and advancing one
model and one feature at a time. This increment continues the same
model and feature as Increment 4.45: `whisper-base@1.0.0` for I-046 /
V-009. It is not a Demucs, typography, XD v1.8, schema v10, or I-004
attach slice.

## R1 — scope and non-claims

This increment officializes the already-planned bindings that
[s10 whisper-base official pack pin v1](s10-whisper-base-official-pack-pin-v1.md)
recorded as missing:

- `tools/spikes/asr/run_probe.py`
- `tests/audio/asr_gold/`
- `tools/acceptance/cases/v009.py`

and implements a Linux whisper.cpp run path that loads the
already-installed official pack through the shared
`packages/studio_model_install` module. Feature code must not invent a
second downloader. The pack is not re-downloaded unless the pin is
missing or the pinned digest fails.

It does not start `demucs-htdemucs@1.0.0` or any other pack, does not
invent `rnnoise@1.0.0`, does not open paid APIs or `requestCloudAsr`,
does not invent diarization or an I-010 source-interval crop / MP4
burn-in, does not invent human listening scores, and does not mark
V-009 or I-046 complete unless official remainingAcceptance is
actually met. `user_version` stays 9. `LICENSE.core` is not touched.
Weight files are not committed.

## R2 — official runtime pin

s8o: “Whisper base多语权重＋whisper.cpp”.
s8r: 16 kHz mono f32[-1,1] → whisper.cpp's own PCM-to-mel; base is 80
mel bands; 30 s window / 29 s step; silence or music is flagged via
VAD / no-speech / repetition and must not invent dialogue or be
auto-accepted; token timestamps are estimates, not forced alignment;
`speakerId` defaults to null.

The official Linux runtime is:

- repository: `https://github.com/ggml-org/whisper.cpp`
- tag / version: `v1.9.6`
- source revision: `96ec4d9823e9d0211944172da35f9f29134af990`
- entry binary: `studio-whisper-run` (tools/spikes/asr/whisper_run.cpp),
  built against that official tree
- official CLI `whisper-cli` from the same tree may be built as a
  companion; the product run path uses `studio-whisper-run` so that
  `no_speech_prob` is recorded (the official `-ojf` JSON does not
  include it)
- model payload: the already-installed official pack
  `/workspace/studio-model-packs/whisper-base@1.0.0/versions/1.0.0/ggml-base.bin`
  (sha256 `60ed5bc3dd14eea856493d334349b405782ddcaf0028d4b5df4088345fba2efe`,
  147951465 bytes)

A missing pack is `MODEL_NOT_INSTALLED`. A missing or failed official
runner is `MODEL_ABI_UNVERIFIED`. Manual editing stays possible
(ADR 0237). The Dart API is `WhisperCppLinuxRuntime` in
`packages/studio_audio_tools`. Results are compiled into the existing
I-046 `CaptionProposal` path; transcribe still does not UPDATE the
caption table. Locked or hand-edited cues are not overwritten.

This slice does not invent the full `native/studio_inference/` product
framework listed in s8o. The already-planned V-009 spike / gold /
adapter paths plus this Linux run path are the official bindings
landed here.

## R3 — V-009 measurements

V-009 remainingAcceptance stays exactly:

净音CER/WER目标≤20%；已对齐词时码中位误差≤200ms；静音/音乐20段无直接自动接受的幻觉；噪声分组单列。

remainingScope stays: 含base多语/VAD/手改保护负载；不含说话人身份识别。

The official probe is `python tools/spikes/asr/run_probe.py --profile
<FROZEN_PROFILE> --report artifacts/acceptance/V-009.json`. Materials
follow the official profile (合成/获权公开语音):

- Official public English: whisper.cpp `samples/jfk.wav`, used for
  clean-speech CER/WER. This increment does not invent human word
  alignments for that recording.
- ~5-minute clean English load: concatenated official JFK utterances.
- Constructed-truth English word ladder (espeak-ng isolated words,
  timings by construction) for the word-timestamp median error.
- 10 synthetic silence + 10 synthetic music/tone segments.
- Official JFK mixed with synthetic white noise, reported as a
  separate noise group and not folded into the clean-speech rate.

Human listening scores are not invented. Human word-alignment of
natural speech is not claimed. Official or licensed Chinese
clean-speech gold is not present in this checkout; espeak-ng Mandarin
is not used as clean-speech gold because it is not intelligible
enough. Until that multilingual gold exists and the numeric targets
are met, V-009 stays blocked and I-046 stays partial.

## R4 — deferred

Demucs / V-010, phone / other-backend qualification, official Chinese
clean-speech gold, human alignment of natural speech, I-016–I-019
hardware ports, typography, cross-device v1.8, I-013 leftover
re-wrapping, schema v10, I-004 attach, and every later model pack
remain out of this slice. Counts stay 0/62/12/13 while V-009 remains
blocked. T-4 and the overall program stay unfinished.
