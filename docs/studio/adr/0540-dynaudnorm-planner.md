# ADR 0540 — Dynaudnorm dynamic-loudness planner and FFmpeg E2E

- Status: Accepted
- Date: 2026-12-04 (Asia/Shanghai)
- Increment: 34.04

## Context

Phase 34 is a directional-blur, delivery-crop, exposure-
compensation, and dynamic-audio-normalization suite. Editors
need a Web-safe planner that, given sample rate / channel
count / duration plus a caller-declared or catalogued short
window (`framelen` / `gausssize` / `peak` / `maxgain`),
emits a deterministic FFmpeg 7.1.5 `dynaudnorm` graph,
isolated from stereo widen, de-emphasis, rumble, hiss,
mains-hum, and dialogue cleanup, and without calling
`ExtrastereoPlanner`, `AemphasisPlanner`,
`RumbleHighpassPlanner`, `HissLowpassPlanner`,
`MainsHumNotchPlanner`, `DialogueCleanupPlanner`,
`loudness_conform`, or `platform_loudness`, and without
reusing pads `es_out` / `aem_out` / `mhn_out` / `rhp_out` /
`hlp_out`. The work belongs in
`packages/studio_audio_dsp/lib/src/dynaudnorm/`.
`extrastereo/`, `aemphasis/`, `adeclip/`, `declick/`,
`edit_join_smooth/`, `dialogue_cleanup/`, `room_tone/`,
`ducking/`, `loudness_conform/`, `dub_conform/`,
`silence_detect.dart`, `stems/`, `voice_enhance/`,
`multicam_sync/`, `bookend_afade/`, `av_delay/`,
`rumble_highpass/`, `hiss_lowpass/`, `mains_hum_notch/`,
and `fx_chain/` were left untouched. Isolated replay kept
dest barrel order (ending in `extrastereo` after 33.04) and
only appended
`export 'src/dynaudnorm/dynaudnorm.dart';`. The increment
must stay Web-safe (no `dart:io`, no dart2js-unsupported
64-bit integer literals; caps use `(1 << 53) - 1`), must
not claim a reserved ADR number in the originating clone,
and must not wire the default workbench (reserved for
34.05 / ADR 0541). Dest had already moved through 34.03 /
ADR 0539, 34.01 / ADR 0537, and 34.02 / ADR 0538 to
`9464354791a1e7185a1567a14c3276b4542647b0` since the
clone's unique parent
`500977cb5ce2f5db297a8530e268b92b1550674e` (Phase 34
plan); file contents were copied onto the current tip
rather than cherry-picking or fast-forwarding the clone
SHA `49e842dbb88a096c67208d5295853784d4054522`.

Live FFmpeg 7.1.5-0+deb13u1 (`/usr/bin/ffmpeg`)
`dynaudnorm` defaults to `framelen=500:gausssize=31` (plus
`peak=0.95`, `maxgain=10`). That default Gaussian window is
about 31 × 500 ms ≈ 15.5 s. On the official 3 s / 48 kHz
stereo board, a bare `dynaudnorm` and the written default
keys are **bit-level identity** (SHA still
`e463e111d69830b5ef833ab2e4b90918b3fd3335be152e08b4a4d26a145d7187`,
peak still −30.060426 dB). The same default **does** mutate
a 20 s board (peak −30.060426 → −13.154848 dB). Bare or
default graphs must never be treated as `report_only` or as
applied proof on the 3 s board. The official 3 s E2E must
lock the short window `framelen=100:gausssize=3`. Apply
graphs must write all ten long-name keys in this order:
`framelen`, `gausssize`, `peak`, `maxgain`, `targetrms`,
`coupling`, `correctdc`, `altboundary`, `compress`,
`threshold`. Booleans are written as `1` / `0`. The output
pad is `dn_out` and must never reuse `es_out` / `aem_out` /
`mhn_out` / `rhp_out` / `hlp_out`. `loudnorm`, `alimiter`,
`asoftclip`, `speechnorm`, and `silenceremove` are not
substitutes. A one-shot `loudnorm=I=-16:LRA=11:TP=-1.5` on
this binary upsamples 48 kHz to **192000**; that is not a
pass, and an s16 round-trip must not be used to claim
equivalence with `loudnorm`. Unlike `extrastereo`, this
planner accepts mono and stereo and must not change sample
rate or channel count. `gausssize` must be odd (3–301);
`framelen` is 10–8000 ms.

A missing window or peak specification with no catalog
preset yields `insufficientDynaudnormSpec` and an empty
graph. An even `gausssize`, an out-of-range or non-finite
value yields `invalidDynaudnormSpec` and an empty graph;
values are not clamped. `report_only` is an empty graph
that echoes the declared or catalog short window and does
not invent a normalize. The workbench default suggestion
is `dynaudnorm_mild`.

## Decision

1. **`DynaudnormPlanner`** accepts a request (or a catalog
   preset) and compiles a `DynaudnormPlan`. The planner does
   not spawn FFmpeg, does not invent a loudness target, does
   not read the clock, and does not use a RNG. Compiled
   `dynaudnorm` keys are always written in this order:
   `framelen`, `gausssize`, `peak`, `maxgain`, `targetrms`,
   `coupling`, `correctdc`, `altboundary`, `compress`,
   `threshold`. All ten keys are always emitted on an apply
   path, with long names, integer values without a trailing
   `.0`, and booleans as `1` / `0`. Apply graphs are labelled
   `[0:a]…[dn_out]` (a non-zero input index may change the
   input pad, never the output pad). The planner never emits
   a bare `dynaudnorm`, never emits the default
   `framelen=500:gausssize=31` as a 3 s applied proof, never
   emits `enable=` / `channels` / `overlap` / `curve`, and
   never writes boolean `true`/`false`. Missing window or
   peak with no preset yields
   `insufficientDynaudnormSpec` and an empty graph. An even
   `gausssize`, or a value outside `framelen` ∈ [10, 8000],
   odd `gausssize` ∈ [3, 301], or the documented peak /
   maxgain windows, or a non-finite value, yields
   `invalidDynaudnormSpec` and an empty graph; the planner
   never clamps. Mono and stereo are accepted; the planner
   does not change sample rate or channel count. Invalid
   sample rate / channel-count geometry / duration likewise
   yield an empty graph plus a stable error.
   `report_only` emits an empty graph, stays successful,
   echoes the declared or catalog short window, and records
   the warning `report_only_no_filter`. A default `plan()`
   with no preset and no window does not silently apply a
   catalog normalize.

2. **Three catalogued presets.** Locked applied graphs use
   the short window required on the official 3 s board.
   Workbench default suggestion: `dynaudnorm_mild`.

   - `dynaudnorm_mild` —
     `[0:a]dynaudnorm=framelen=100:gausssize=3:peak=0.95:maxgain=10:targetrms=0:coupling=1:correctdc=0:altboundary=0:compress=0:threshold=0[dn_out]`
   - `dynaudnorm_strong` —
     `[0:a]dynaudnorm=framelen=100:gausssize=3:peak=0.95:maxgain=100:targetrms=0:coupling=1:correctdc=0:altboundary=0:compress=0:threshold=0[dn_out]`
   - `report_only` — empty filter graph; warning
     `report_only_no_filter`; echoes the short-window
     specification; does not invent a normalize

   State and preset ids stay isolated from `extraStereo*` /
   `p33-extrastereo-*` / `aemphasis*` / `p32-emphasis-*` /
   `rumbleHighpass*` / `hissLowpass*` / `mainsHumNotch*` /
   `cleanup*` / `dialogueCleanup*` / `loudness*` /
   `loudnessConform*`.

3. **`studio_audio_dsp.dart`** on dest keeps the existing
   order and appends only
   `export 'src/dynaudnorm/dynaudnorm.dart';`
   after `extrastereo`. This module only **plans a
   caller-declared short-window `dynaudnorm` path**; it does
   not replace stereo widen, de-emphasis, rumble highpass,
   hiss lowpass, mains-hum notch, dialogue cleanup, or
   program-level `loudnorm`, and it does not use `loudnorm`
   or `alimiter` as stand-ins.

4. **`tools/local_render_ai/dynaudnorm_e2e.sh`**
   (mode `100755`) synthesizes 3.000 s / 48 kHz / 2 ch lavfi
   sines (L 440 Hz / R 880 Hz, each −12 dB), compiles the
   catalog, empty-spec, and `report_only` graphs without
   launching FFmpeg from the planner, applies the graphs
   with `/usr/bin/ffmpeg` 7.1.5 as `pcm_s16le`, and measures
   layout, sample count, duration, peak dB, RMS dB, WAV SHA,
   and PCM identity for `report_only` / empty `copy_source`.
   A one-shot `loudnorm=I=-16:LRA=11:TP=-1.5` is recorded as
   a contrast that raises the sample rate to 192000, not a
   pass, and must not rewrite the source board. Temporary
   media lives under `STUDIO_P34_DYNAUDNORM_E2E_DIR` (default
   `/tmp/studio_p34_dynaudnorm`) and is removed on exit. The
   official script was not modified for this replay.

## Consequences

- New `lib/src/dynaudnorm/` sources and
  `test/dynaudnorm_test.dart` contain no `dart:io` imports
  and no JS-unsafe int64-max literals (caps use
  `(1 << 53) - 1`).
- This increment does not wire dynamic loudness into the
  default workbench.
- Independent verification after isolated replay of
  `/workspace/studio-p34-dynaudnorm` @
  `49e842dbb88a096c67208d5295853784d4054522` onto dest HEAD
  `9464354791a1e7185a1567a14c3276b4542647b0` in
  `/workspace/agent-foundation-20261125` (2026-12-04,
  Asia/Shanghai). Live dest `studio_audio_dsp` test count
  before replay was **463**:

  - `dart analyze packages/studio_audio_dsp`: 0 issues
  - `dart test packages/studio_audio_dsp`: **481/481**
    (live dest baseline 463 + **18/18** in
    `dynaudnorm_test.dart`)
  - `bash tools/local_render_ai/dynaudnorm_e2e.sh`:
    **E2E OK** on FFmpeg 7.1.5 (`/usr/bin/ffmpeg`,
    `7.1.5-0+deb13u1`) and Dart 3.14.0. Official script not
    modified. Helpers used `python3`. Workdir
    `/tmp/studio_p34_dynaudnorm` (cleaned on exit).
    Measurements are on `pcm_s16le` WAV. Layout / sample
    rate / duration / sample count stay 2 ch / 48000 /
    3.000000 s / 144000 samples on every applied and
    copy_source path (0-sample duration error).
    - Source SHA
      `e463e111d69830b5ef833ab2e4b90918b3fd3335be152e08b4a4d26a145d7187`;
      peak −30.060426 dB; RMS −33.0737 dB.
    - `dynaudnorm_mild`: locked short-window graph
      `[0:a]dynaudnorm=framelen=100:gausssize=3:peak=0.95:maxgain=10:targetrms=0:coupling=1:correctdc=0:altboundary=0:compress=0:threshold=0[dn_out]`;
      peak −10.062115 dB (up 19.998312 dB); RMS −13.4549
      dB; SHA
      `98dc328526db78991a1292f0f1ac7a3b538e03afb12340e252c882d6e35bc06c`.
    - `dynaudnorm_strong`: same short window with
      `maxgain=100`; peak −0.651262 dB; RMS −4.0578 dB;
      SHA
      `310049598ccbf85ce5616072b008589df229529c7591cb90bbadf167df8df041`.
    - `report_only` and empty spec: empty graph;
      copy_source PCM bit-identical to the stereo source
      (SHA equals source). Empty →
      `insufficientDynaudnormSpec`.
    - Applied graphs are the locked short-window
      `dynaudnorm` forms, pad `dn_out`, no `enable=`, no
      bare `dynaudnorm`, no
      `framelen=500:gausssize=31`, not `loudnorm` or
      `alimiter`.
    - One-shot `loudnorm=I=-16:LRA=11:TP=-1.5` contrast
      (not a pass): sample rate raised to **192000**;
      source board SHA unchanged after the control.
    The 3 s bare-default identity versus 20 s default
    mutation was independently locked on this same
    `/usr/bin/ffmpeg` 7.1.5 during Phase 34 planning
    (20 s default peak −30.060426 → −13.154848 dB) and
    is why the official 3 s E2E locks
    `framelen=100:gausssize=3` rather than treating a
    bare or default graph as applied proof. Temporary
    workdirs were removed; the repo had no leftover media.

  Redlines held: no new `dart:io`, no JS-unsafe int64-max
  literals, no `loudnorm` / `alimiter` / `asoftclip` /
  `speechnorm` implementation or E2E stand-in, no
  `enable=`, no bare `dynaudnorm` as an applied graph, no
  default `framelen=500:gausssize=31` claimed as applied
  on the 3 s board, no reused `es_out` / `aem_out` /
  `mhn_out` / `rhp_out` / `hlp_out` pads or
  `extraStereo*` / `aemphasis*` / `rumbleHighpass*` /
  `hissLowpass*` / `mainsHumNotch*` / `cleanup*` error
  codes or state keys, no invented normalize,
  `report_only` / missing / invalid are empty graphs,
  catalog graphs lock all ten keys with pad `dn_out`,
  must-not-modify trees including `extrastereo/`,
  `aemphasis/`, `mains_hum_notch/`, rumble, hiss, and
  cleanup untouched, public 87-task counts stay
  0/62/12/13 (XD 0/8/1/1), LICENSE.core
  (`508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`)
  / SQLite `user_version = 9` / frozen tests /
  `pubspec.yaml` untouched. Source clone left at
  `49e842dbb88a096c67208d5295853784d4054522`, unmodified,
  push URL DISABLED. Sibling clones
  `/workspace/studio-p34-dblur`,
  `/workspace/studio-p34-delivery-crop`, and
  `/workspace/studio-p34-exposure` were left untouched.
  No other Phase 34 increments were replayed in this
  commit, and 34.05 was not started. This commit writes
  only ADR 0540. ADR 0537, 0538, and 0539 already exist.
  ADR 0541 remains reserved and unwritten.
