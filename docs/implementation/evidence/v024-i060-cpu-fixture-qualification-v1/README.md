# V-024 / I-060 local CPU fixture qualification

Isolated work on `feat/studio-foundation-20261125` for the commercial
closed-item plan §4.5. ADR 0366 already described the code-layer
limiter; this evidence covers export admission, flush/phase checks,
failure fallback, shared preview/export registry, and the official
spike path `tools/spikes/limiter/`.

## Honesty

- `advancedDspQualified` stays **false**
- `defaultExportUsesLimiter` stays **false**
- Official `task-status` V-024 / I-060 stay **planned**
- `remainingAcceptance` is **not** edited
- Product UI is **not** owned here
- `native/studio_media/audio_dsp/` is **not** opened (Dart candidate)

## Local coverage

Covered on synthesised 48 kHz stereo CPU fixtures: true-peak ceiling,
length ≤ 1 sample, flush/phase, NaN-free, repeatability, basic-gain
clip warning, shared preview/export node, preset undo, manual-gain
protection, export option unavailable until gate / optional default
off after a test-only fake gate.

Not covered: frozen AppProfile / device fingerprint, official
`V-024=advanced-dsp` gate, store/device suites, native C++ path.
