# Phase 5E evidence — professional audio mixer and post DSP

Web-safe additions to `packages/studio_audio_dsp`: `AudioMixerGraph`,
three-band RBJ EQ, `DynamicsCompressor`, `NoiseGate`,
`VolumePanAutomation`, `AutoDuckingProcessor`, and
`BeatMarkerDetector`. Official V-024 and I-060 stay unclaimed. The
4.83 limiter is still not on the default export path. ADR numbering
is deferred to merge (do not allocate a fixed ADR in this slice).
See `reviews.md`.
