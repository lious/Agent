# Phase 6 evidence — silence / breath cut candidates and platform loudness (6.01 + 6.04)

Web-safe additions to `packages/studio_audio_dsp` only:

- 6.01 `SilenceCandidateDetector` — RMS / dBFS silence and breath
  candidates, plus a deterministic reversible ripple-delete plan.
- 6.04 `PlatformLoudnessPlanner` — two-pass Integrated LUFS / True Peak /
  LRA / threshold measurement, true-peak limiter planning, deterministic
  FFmpeg `loudnorm` parameters, and canonical fields that can be merged
  into a `SmartRenderCache` fingerprint.

Detection is energy-only: it is not ASR and does not invent word
timestamps or speaker labels. Platform LUFS figures are not a claim of
YouTube / Podcasts / EBU review acceptance. Official V-024 and I-060
stay unclaimed. The 4.83 limiter is still not on the default export
path. ADR numbering is deferred to merge (do not allocate a fixed ADR
in this slice). See `reviews.md`.
