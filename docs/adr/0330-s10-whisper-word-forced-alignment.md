# ADR 0330 — Official word-level forced alignment on the Linux whisper.cpp run path

## Status

Accepted for Increment 4.47. Owner grant t189u / t190u authorizes
continuing the same model and feature as Increment 4.46
(`whisper-base@1.0.0` / I-046 / V-009). This increment does not start
`demucs-htdemucs@1.0.0` or any other pack. RNNoise has no pack id and
one is not invented.

## Decision

Officialize the already-planned I-046 leftover 「词级 forced
alignment」 with this supplement and implement it on the official
Linux whisper.cpp v1.9.6 run path (`studio-whisper-run`, source revision
`96ec4d9823e9d0211944172da35f9f29134af990`).

Increment 4.46 measured a tight systematic ~1.2 s offset on the
constructed-truth word ladder (median 1238 ms; 6 of 16 gold words
aligned). Diagnosis: token timestamps are estimates inside one long
segment, and the whisper.cpp energy heuristic packed later isolated
words about one word-plus-gap too early across the 400 ms silences.
Time units (centiseconds × 10 = ms) and the window origin (start
sample 0) were not the fault. Prefer a real runtime alignment fix over
loosening the probe.

The official refinement aligns the recognized word sequence to speech
islands computed from the same 16 kHz mono f32[-1,1] window PCM
(10 ms RMS, threshold `max(0.0015, 0.03 * peakRMS)`, 80 ms minimum
island, 120 ms merge gap). Equal island and word counts map one-to-one
onto island bounds. Unequal counts merge or drop extra short islands
and place leftover words inside islands in order, keeping raw token
times as provenance. The probe may canonicalize number words (one↔1)
when measuring the already-aligned set. Timings are not fabricated.

V-009 remainingAcceptance is not rewritten. Human listening scores are
not invented. Official Chinese clean-speech gold is not invented. If
the four official remainingAcceptance clauses are actually met, that
is recorded; missing official Chinese gold in remainingScope still
keeps V-009 blocked and I-046 partial. Counts stay
0 complete / 62 partial / 12 planned / 13 blocked unless an official
remainingAcceptance is met *and* this increment were to treat the
task as complete, which it must not do while remainingScope leftovers
remain. `requestCloudAsr` stays `TOOL_NOT_ALLOWED`. A missing pack is
`MODEL_NOT_INSTALLED`. A missing runtime is `MODEL_ABI_UNVERIFIED`.
Manual editing stays possible (ADR 0237). `user_version` stays 9.
`LICENSE.core` is not touched. Weight files are not git-added.

## Consequences

The official Linux run path emits word-level forced-aligned times in
addition to raw token timestamps. Constructed-truth word-timestamp
error can be re-measured honestly on this host. Qualification of
V-009 still requires official remainingAcceptance *and* the
remainingScope leftovers, including official Chinese clean-speech
gold, which this increment does not invent. Demucs and every later
pack remain unstarted.

## Evidence

`docs/implementation/evidence/s10-whisper-word-forced-alignment-v1/`.
Increment 4.46 evidence in
`docs/implementation/evidence/s10-whisper-cpp-linux-runtime-v1/`
stays frozen.

## Follow-up

Do not mark V-009 passed until official remainingAcceptance is
actually met *and* remainingScope leftovers are honestly met. Do not
invent official Chinese gold or human listening scores. The next
increment may take the next already-official pack and feature, one at
a time, starting with `demucs-htdemucs@1.0.0` for I-047 / V-010, or
continue V-009 if official Chinese gold becomes available. Do not
invent `rnnoise@1.0.0`. Do not open paid APIs. Do not merge to main.
Do not commit weights.
