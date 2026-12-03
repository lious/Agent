# ADR 0426 — Multichannel bus mixer and loudness compliance engine

- Status: Accepted
- Date: 2026-12-03 (Asia/Shanghai)
- Increment: 12.01 / @音频

## Context

Phase 12 needed a Web-safe way to plan a dialog / music / SFX / master bus
mix with optional sidechain ducking and a True-Peak limiter, then audit
measured integrated loudness, LRA, and True Peak against industry delivery
targets — without importing `dart:io` into `packages/studio_audio_dsp`, and
without claiming a platform certification lab review.

## Decision

1. **`MultiChannelBusMixer`** accepts `BusTrackSpec` contributions onto
   `MixBusId.dialog` / `music` / `sfx`, sums them into `MixBusId.master`,
   optionally applies `SidechainDuckSpec` (dialog ducking music), and emits a
   deterministic `BusMixPlan` plus `TruePeakLimiterPlan` when the master
   would exceed the ceiling. All contracts have canonical JSON round-trips.
2. **`LoudnessStandardPreset`** catalogs EBU R128 (−23 LUFS / −1 dBTP),
   ATSC A/85 (−24 LUFS / −2 dBTP), YouTube (−14 LUFS / −1 dBTP), Apple
   Podcasts (−16 LUFS / −1 dBTP), and short-form vertical (−14 LUFS /
   −1 dBTP, tighter LRA).
3. **`LoudnessComplianceAuditor`** grades a measurement against a preset
   (`integrated_too_high` / `integrated_too_low` / `true_peak_exceeded` /
   `lra_too_wide`) and, when needed, produces a two-pass FFmpeg `loudnorm`
   `LoudnessGainCorrectionPlan`. `platformReviewClaimed` is hard-coded
   `false`.
4. **E2E** `tools/local_audio_ai/loudness_compliance_e2e.sh` synthesizes a
   hot 48 kHz stereo fixture, runs two-pass `loudnorm` to EBU R128 and
   YouTube, and asks the auditor to certify the `ffmpeg` / `ffprobe`
   measurements. Temporary files stay under `/tmp/`.

## Consequences

- `packages/studio_audio_dsp/lib/` stays zero `dart:io`. The Dart mixer and
  auditor are planners / graders; they do not themselves run FFmpeg.
- The E2E certifies linear `loudnorm` correction on this box's FFmpeg 7.1.5.
  It does not claim a formal EBU / ATSC / YouTube / Apple certification
  review, and it does not prove a real dialog/music session was mixed in
  the workbench chrome.
