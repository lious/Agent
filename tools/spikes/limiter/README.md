# Limiter / loudness spike (V-024 → I-060)

CPU DSP candidate selected by ADR 0366:
`packages/studio_audio_dsp` `TruePeakLimiterNode` + `LoudnessNormalizer`.

## What this spike does

- Runs local Dart unit tests for ceiling / length / NaN / flush / phase,
  export admission, fallback clip warning, shared preview/export node,
  preset undo, and manual-gain protection.
- Writes an honest JSON report under `artifacts/acceptance/`.
- Does **not** mark official V-024 or I-060 complete.
- Does **not** enable the limiter on the default export path.
- Does **not** open `native/studio_media/audio_dsp/` (Dart candidate).

## Gaps that stay open

- Frozen `AppProfileVersion` / `DeviceRuntimeModelFingerprint`
- Official `V-024=advanced-dsp` gate
- Store / paid / real-device suites
- Native C++ limiter path listed in work-items (not selected)

## Commands

```bash
python tools/spikes/limiter/run_probe.py --profile linux-dev \
  --report artifacts/acceptance/V-024.json
```
