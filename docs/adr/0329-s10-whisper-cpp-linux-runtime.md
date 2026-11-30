# ADR 0329 — Official Linux whisper.cpp run path for the installed whisper-base@1.0.0 pack

## Status

Accepted for Increment 4.46. Owner grant t189u / t190u authorizes
continuing official weight download and advancing one model and one
feature at a time. This increment continues the same model and feature
as Increment 4.45 (`whisper-base@1.0.0` / I-046 / V-009). It does not
start `demucs-htdemucs@1.0.0` or any other pack. RNNoise has no pack
id and one is not invented.

## Decision

Officialize the already-planned V-009 / s8o / s8r / s10 bindings that
Increment 4.45 recorded as missing: `tools/spikes/asr/run_probe.py`,
`tests/audio/asr_gold/`, and `tools/acceptance/cases/v009.py`, plus a
Linux whisper.cpp run path that loads the already-installed official
pack.

The official runtime is whisper.cpp v1.9.6, source revision
`96ec4d9823e9d0211944172da35f9f29134af990` (tag v1.9.6, repository
https://github.com/ggml-org/whisper.cpp). It is built outside the git
work tree. `studio-whisper-run` feeds 16 kHz mono f32[-1,1] into
whisper.cpp's own PCM-to-mel. The official base pack is 80 mel bands,
multilingual, and is not `base.en`. Product windows are 30 s with a
29 s hop. Token timestamps are enabled. Diarization stays off.
`requestCloudAsr` stays `TOOL_NOT_ALLOWED`. A missing pack is
`MODEL_NOT_INSTALLED`. A missing or failed official runner is
`MODEL_ABI_UNVERIFIED`, distinct from a missing pack. Manual editing
stays possible when the runtime or pack is missing (ADR 0237). A
missing local model is not auto-promoted to a paid cloud job.

The shared module `packages/studio_model_install` remains the only
downloader. The run path verifies the pinned upstream sha256
`60ed5bc3dd14eea856493d334349b405782ddcaf0028d4b5df4088345fba2efe`
and size `147951465` and does not re-download unless the pin is
missing or that digest fails.

Silence and music are flagged via energy, whisper.cpp
`no_speech_prob`, repetition, and non-speech event labels. Invented
lines are not auto-accepted. Locked or hand-edited cues are not
overwritten. `speakerId` stays null. This increment does not invent a
new product surface, diarization, or I-010 source-interval crop / MP4
burn-in.

V-009 remainingAcceptance is not rewritten. Human listening scores
are not invented. V-009 and I-046 are not marked complete unless that
official remainingAcceptance is actually met, including base
multilingual gold. Synthetic and licensed public speech are the
official profile's allowed materials; constructed-truth timings are
used only where times are known by construction.

`user_version` stays 9. `LICENSE.core` is not touched. Weight files
are not git-added.

## Consequences

Linux hosts can run real whisper.cpp inference on the installed
official pack and emit objective V-009 measurements. Qualification
stays blocked when remainingAcceptance is unmet (including missing
official Chinese clean-speech gold, missing human alignment of
natural speech, or missed numeric targets). Counts stay
0 complete / 62 partial / 12 planned / 13 blocked unless a later
increment actually meets the frozen remainingAcceptance. Demucs and
every later pack remain unstarted.

## Evidence

`docs/implementation/evidence/s10-whisper-cpp-linux-runtime-v1/`.

## Follow-up

The next increment may take the next already-official pack and
feature, one at a time, starting with `demucs-htdemucs@1.0.0` for
I-047 / V-010 only after this slice is closed. Do not invent
`rnnoise@1.0.0`. Do not mark V-009 passed until official
remainingAcceptance is actually met. Do not open paid APIs. Do not
merge to main. Do not commit weights.
