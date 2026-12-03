# ADR 0397 — Silence Rough-Cut Candidates & Platform LUFS / True Peak (6.01 + 6.04)

- Status: Accepted
- Date: 2026-12-03 (Asia/Shanghai)
- Increment: 6.01 + 6.04
- Source replay: `c743c25ac46ccd870740bb390de53b140719c8ed` (`@音频` / `/workspace/studio-p6-loudness-silence`)

## Context

Phase 6 needs energy-based silence/breath rough-cut candidates and platform
loudness planning before workbench UI wiring. This slice lands **core engines**
in `packages/studio_audio_dsp` only (Web-safe, zero `dart:io`).

## Decision

1. **6.01** `SilenceCandidateDetector`: RMS/dBFS + minDuration + padding →
   structured silence/breath candidates explicitly labeled `energy-rms-dbfs`
   (not ASR, no speaker diarization), plus deterministic reversible ripple
   delete plans (forward/inverse ops, offsets, retained spans, snapshots).
2. **6.04** `PlatformLoudnessPlanner`: YouTube (-14 LUFS), Apple Podcasts
   (-16 LUFS), EBU R128 (-23 LUFS) presets with TP -1.0 dBTP and target LRA
   11 LU; two-pass measure + True Peak limit planning; deterministic FFmpeg
   `loudnorm` linear args; normalized fingerprint fields for SmartRenderCache.
3. Honest boundaries: energy detection ≠ speech recognition; planned/measured
   loudness ≠ platform review or store approval.

## Consequences

- DSP suite grows to 72 tests (54 baseline + 18 new).
- Default workbench / export-queue UI integration remains a later Increment.
- Redlines and ledger counts stay untouched.

## Verification (parent, Asia/Shanghai)

Joint verify with 6.06 tip: analyze 0 on interchange/audio_dsp/document/media_cache;
interchange 68/68; audio_dsp 72/72; flutter analyze editor/demo/web 0; Python
46/46; Web/Linux debug builds exit 0; source clones unchanged; replayed files
byte-identical.
