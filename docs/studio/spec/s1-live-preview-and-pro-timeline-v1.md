# S1 live preview and professional timeline v1

Increment 4.99 · ADR 0382

## Current-draft monitor

The Creation Hub default `DesktopWorkbenchShell` owns the current
`DesktopWorkbenchSession`. Its monitor binds the draft's LUT, transition and
caption IDs to `LiveFilterPreviewCanvas`, `LiveTransitionPreviewCanvas` and
`LiveCaptionOverlay`. The inspector exposes LUT strength and opacity,
transform2d (uniform scale), and gain keyframes, persisted with the draft. The same
playhead drives interpolation and `KeyframeCurveMiniGraph`. No independent art
shell demo controller is substituted for the current project.

LUT sampling, transition rendering and accessible caption geometry reuse 4.98.
The reference-pattern canvas is an effect reference, not a decoded video player.
No animation controller, theme override or chrome transition is introduced.
Missing assets explicitly show unavailable status, never a substitute effect.

## Timeline

`ProTimelineEditor` replaces the default shell's timeline body, retaining clip,
track and ruler automation keys. Video filmstrips are deterministic reference
frame tiles explicitly labelled non-decoded. Density follows pixels-per-second.
`AudioWaveformPeaks.fromPcm` computes measured absolute bucket maxima. Callers
inject decoded PCM peaks keyed by asset ID (or clip ID) via the shell's
`audioPeaks`. Without PCM the UI says “未生成 PCM 波形”; it must not invent a
waveform. The waveform applies clip/track gain, solo and mute, and warns near
0dBFS. This increment does not add a media decoder or an import-to-PCM bridge.

Fixed track headers provide M/S/L/Eye and Video/Audio/Caption/Effect creation.
Locked clip edits fail closed. Pointer trim and move preview locally; release
creates one history entry, cancellation creates none. Negative source offsets,
empty clips and same-track overlaps are rejected. There is no known source-media
length in this model, so trimming cannot promise a decoded-media upper bound.

Snap targets include zero, playhead and other clip edges. The ruler scrubs,
shows major/minor ticks and markers; modifier scrolling scales/pans. N toggles
snapping; M toggles a marker; [ / ] trim selected clips to the head;
Cmd/Ctrl+Shift+B splits intersecting unlocked tracks. Existing editing, saving,
Undo/Redo and input-field shortcut protection remain.

## Serialization and safety

History and JSON contain marker/track states, keyframes, strength and clip gain.
Old projects default missing fields safely; draft switching resets new state.
No new dart:io imports, external assets, model files or tracked build outputs.
SQLite schema and frozen feature ledgers are unchanged.

## Verification

Focused tests cover PCM reduction, filmstrip density, track mute/solo/locks,
atomic move and trim, snapping, all-track split, marker/draft JSON history,
keyframe interpolation and a timeline handle widget drag. Existing 4.90–4.98
focused regression suites remain part of the gate. This is not a claim that the
unfiltered native-media editor test environment has been provisioned.
