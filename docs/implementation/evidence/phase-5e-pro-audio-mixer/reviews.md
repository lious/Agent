# Phase 5E reviews — mixer / EQ / compressor / gate / automation / ducking / beats

This is a code-layer slice of Phase 5E / P-017–P-019 inside
`packages/studio_audio_dsp` only. It does not wire a default-shell
mixer panel, does not enable the 4.83 limiter on the export path,
does not rewrite I-009 / I-023, and does not claim V-024, I-060, or
a full 5.09 qualification (device meters, pre/post-fader UI, delay
compensation of the export graph, or human beat-marker editing).

## 1. Contract / domain

- `AudioMixerGraph` is a stereo mixer with per-track fader (dB),
  equal-power pan (`gL,gR = √2 · cis((pan+1)·π/4)`), mute/solo, and
  sub-bus summing into a master bus. Mute always silences a track,
  including a soloed one. When any track is soloed, only un-muted
  soloed tracks are audible.
- Channel-strip order is Gate → EQ → Compressor → fader +
  `VolumePanAutomation` → pan → mute/solo → bus → master. Each
  processor can also be constructed and tested on its own.
- `ThreeBandParametricEq` uses RBJ Audio EQ Cookbook biquads (low
  shelf, mid peak, high shelf) with Q or shelf slope, bypass, and
  `reset()`. Analytic magnitude at the mid peak tracks the requested
  gain to about 0.05 dB.
- `DynamicsCompressor` is a linked peak compressor (threshold,
  ratio ≥ 1, attack/release in ms, makeup dB) with bypass and reset.
  Outputs stay finite. `NoiseGate` is a downward gate with a
  positive `rangeDb` closed attenuation, plus bypass and reset.
- `VolumePanAutomation` times are in seconds (the same unit this
  package already uses for duration). Linear and hold interpolation,
  sample-index queries, empty / out-of-range / unsorted keys, and
  last-write-wins at a shared timestamp are defined and tested.
- `AutoDuckingProcessor` keys a programme bed from a sidechain
  envelope (threshold, reduction, attack, hold, release). Gain is a
  one-pole envelope (no single-sample clicks); outputs stay finite.
- `BeatMarkerDetector` is a deterministic Hann / radix-2 spectral
  flux picker (configurable window, hop, adaptive median threshold,
  minimum interval). Silence, short buffers, and constant DC return
  no markers. A 120 BPM synthetic pulse train at 48 kHz, and a
  90 BPM train at 44.1 kHz, are recovered within the official
  test tolerance. Repeated runs are value-identical.
- The package still does not import `dart:io`. FFT helpers live in
  `src/fft.dart` and are not exported.

## 2. Tests / analysis

`dart analyze packages/studio_audio_dsp` reported 0 issues.
`flutter analyze packages/studio_audio_dsp` reported 0 issues.
`dart test packages/studio_audio_dsp` passed 54/54:

- 16 existing Increment 4.83 loudness / limiter / normalizer tests
  (7 in `loudness_meter_test.dart`, 9 in `limiter_normalizer_test.dart`),
  all still green.
- 38 new Phase 5E tests: EQ 7, compressor/gate 7, automation 6,
  mixer 8, ducking 5, beat detector 5.

Frozen 4.83 sources and tests were not rewritten. `task-status.json`,
`multidevice-status.json`, `LICENSE.core`, and SQLite `user_version`
were not touched. No `build/`, `.dart_tool/`, or weight files are
committed. ADR numbering is left for merge.
