# tests/audio/true_peak

Local true-peak / limiter fixtures live as synthesised signals inside
`packages/studio_audio_dsp` (`GoldenSignals`) and are exercised by:

- `packages/studio_audio_dsp/test/limiter_normalizer_test.dart`
- `packages/studio_audio_dsp/test/limiter_export_qualification_test.dart`
- `tools/spikes/limiter/run_probe.py`

No binary WAV fixtures are committed here. Official V-024 / I-060 stay
planned; this directory documents the path named by work-items.
