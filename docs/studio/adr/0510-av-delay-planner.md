# ADR 0510 — Generic A/V delay planner and FFmpeg E2E

- Status: Accepted
- Date: 2026-12-04 (Asia/Shanghai)
- Increment: 28.04

## Context

Phase 28 is a freeze-hold, sharpen, orientation, and A/V-delay
suite: caller-driven freeze-frame hold, delivery orientation,
picture sharpen, and a generic program-level audio delay. Editors
need a Web-safe planner that, given sample rate / channel layout /
program duration plus a caller-declared millisecond delay (uniform
or per-channel), emits a deterministic FFmpeg 7.1.5 `adelay` graph
without inventing A/V-offset detection, without substituting
cut-point `acrossfade` / `afade`, program bookend `afade`, pulse
`adeclick`, limiter-repair `adeclip`, `loudnorm`, `highpass`,
room-tone beds, or the embedded delay pads inside
`multicam_sync` / `dub_conform` / `retime` / `broll_insert`, and
without silently emitting a no-op `adelay=0` as a successful
"already aligned" apply path. The work belongs in
`packages/studio_audio_dsp/lib/src/av_delay/`. `adeclip/`,
`declick/`, `edit_join_smooth/`, `dialogue_cleanup/`, `room_tone/`,
`ducking/`, `loudness_conform/`, `dub_conform/`,
`silence_detect.dart`, `stems/`, `voice_enhance/`,
`multicam_sync/`, and `bookend_afade/` were left untouched.
Isolated replay kept dest barrel order (ending in `bookend_afade`
after 27.04) and only appended
`export 'src/av_delay/av_delay.dart';`. The increment must stay
Web-safe (no `dart:io`, no dart2js-unsupported 64-bit integer
literals; caps use `(1 << 53) - 1`), must not claim a reserved
ADR number in the originating clone, and must not wire the default
workbench (reserved for 28.05).

## Decision

1. **`AvDelayPlanner`** accepts an `AvDelayInput` and an optional
   `AvDelayPreset` / `AvDelayPresetId`, and compiles an
   `AvDelayPlan` with an `AvDelayFilterSpec` and warnings / errors.
   The output pad is always `avd_out` when a graph is present.
   Compiled `adelay` keys are emitted in this order: `delays`,
   then `all` when needed. Each delay token is a canonical filter
   number plus the locked `ms` suffix (for example
   `[0:a]adelay=delays=40.0ms:all=1[avd_out]`). When the compiled
   list is a single value, or is shorter than the input channel
   count, the planner sets `all=1` so remaining channels inherit
   the last delay. When the list length already equals the channel
   count, `all` is omitted (for example
   `[0:a]adelay=delays=40.0ms|80.0ms[avd_out]`). The planner does
   not spawn FFmpeg, does not forge A/V-offset detection
   timestamps, does not read the clock, and does not use a RNG.
   `report_only` emits an empty graph, warns
   `report_only_no_delay`, stores 0 ms for inspection, and leaves
   PCM unchanged. An all-zero delay (including an explicit
   `delayMs=0`) emits an empty graph and warns
   `all_zero_no_delay`; it never silently emits `adelay=0`.
   Finite positive delays are clamped per channel to 0..10000 ms
   inclusive, with warning `delay_clamped`. Negative delay is
   rejected: FFmpeg 7.1.5 `adelay` reports "Delay must be non
   negative number.", and the planner returns an empty graph with
   error `negative_delay_unsupported` rather than inventing an
   `atrim`+pad substitute.

2. **Four catalogued presets.** Filter options were checked
   against this machine's FFmpeg 7.1.5 `ffmpeg -h filter=adelay`
   (`delays` string; `all` boolean, default false). Live probe on
   this 7.1.5 binary: a bare number is milliseconds (`adelay=40`
   at 48 kHz is exactly 40.0000 ms / 1920 samples); an `ms`
   suffix is optional and is always written by the compiler; `S`
   is samples and `s` is seconds (unused here); `|` separates
   per-channel values; `all=1` applies the last delay to remaining
   channels (verified for stereo and 5.1). Compensation direction
   (口播补偿方向): a **positive** audio delay shifts audio later
   relative to picture — the common talk-track compensation when
   the picture path is later than the audio path. It does not pull
   already-late audio earlier. Phase 28 does not implement
   negative delay.

   - `audio_lag_40ms` — uniform +40 ms, `all=1`, 1 ms tolerance:
     `[0:a]adelay=delays=40.0ms:all=1[avd_out]`
   - `audio_lag_80ms` — uniform +80 ms, `all=1`:
     `[0:a]adelay=delays=80.0ms:all=1[avd_out]`
   - `stereo_uniform_20ms` — uniform +20 ms, `all=1`:
     `[0:a]adelay=delays=20.0ms:all=1[avd_out]`
   - `report_only` — empty filter graph; PCM unchanged
     (stores 0 ms for documentation only; warns
     `report_only_no_delay`)

3. **`studio_audio_dsp.dart`** on dest keeps the existing order
   and appends only
   `export 'src/av_delay/av_delay.dart';` after
   `bookend_afade`. This module only **plans a generic
   program-level `adelay`**; it does not replace bookend afade,
   cut-join smooth, room-tone, adeclip, declick, or the embedded
   delay pads in multicam / dub / retime.

4. **`tools/local_render_ai/av_delay_e2e.sh`** (mode `100755`)
   synthesizes a 1.000 s / 48 kHz stereo impulse, plans and
   renders `audio_lag_40ms`, `audio_lag_80ms`,
   `stereo_uniform_20ms`, and `report_only` with real FFmpeg
   7.1.5, and measures first-nonzero / peak shift, output
   duration, preserved sample rate and channel count, and
   `report_only` PCM bitwise identity. Workdir defaults to
   `/tmp/studio_p28_av_delay_e2e` and may be overridden via
   `STUDIO_P28_AV_DELAY_E2E_DIR`; the directory is removed on
   exit. The official script was not modified for this replay.

## Consequences

- New `lib/src/av_delay/` sources and `test/av_delay_test.dart`
  contain no `dart:io` imports and no JS-unsafe int64-max
  literals (caps use `(1 << 53) - 1`).
- This increment does not wire chrome into the default workbench.
- Independent verification after isolated replay of
  `/workspace/studio-p28-av-delay` @
  `74a92608ef60904e525d24cc9a249b5fd68ccfce` onto dest HEAD
  `595982eb337ef9af122f6160d123948c68938bac` in
  `/workspace/agent-foundation-20261125` (2026-12-04,
  Asia/Shanghai). Live dest `studio_audio_dsp` test count
  before replay was **367**:

  - `dart analyze packages/studio_audio_dsp`: 0 issues
  - `dart test packages/studio_audio_dsp`: **377/377**
    (live dest baseline 367 + **10/10** in
    `av_delay_test.dart`)
  - `bash tools/local_render_ai/av_delay_e2e.sh`:
    **E2E OK** on FFmpeg 7.1.5 (`/usr/bin/ffmpeg`,
    `7.1.5-0+deb13u1`) with unique
    `STUDIO_P28_AV_DELAY_E2E_DIR`. The official script was
    not modified. Source is a 1.000 s / 48 kHz stereo impulse
    at sample 0; first-nonzero / peak at **0.0000 ms**. Rate
    and channel count stay **48000 Hz / 2** on every render:
    - `audio_lag_40ms`: graph
      `[0:a]adelay=delays=40.0ms:all=1[avd_out]`; both
      channels first-nonzero / peak **40.0000 ms** (error
      **0.0000 ms**, tol 1.0 ms); duration **1.040 s**
    - `audio_lag_80ms`: graph
      `[0:a]adelay=delays=80.0ms:all=1[avd_out]`; both
      channels **80.0000 ms** (error **0.0000 ms**);
      duration **1.080 s**
    - `stereo_uniform_20ms`: graph
      `[0:a]adelay=delays=20.0ms:all=1[avd_out]`; both
      channels **20.0000 ms** (error **0.0000 ms**);
      duration **1.020 s**
    - `report_only`: empty graph; warning
      `report_only_no_delay`; PCM bitwise identical to
      source; duration **1.000 s**
    Temporary workdirs were removed; the repo had no leftover
    media.
  - `python3 -m pytest tools/tests/test_s10_*guardrail*.py -q`:
    **44/44** (ran via the existing
    `/workspace/phase6-ui-609-notes/.pyguards/bin/pytest`
    interpreter because `/usr/bin/python3` has no `pytest`
    module; the suite itself was not changed)

  Redlines held: no new `dart:io`, no JS-unsafe int64-max
  literals, no `acrossfade` / `afade` / `adeclick` / `adeclip` /
  `loudnorm` / `highpass` / `limiter` / `atrim` / room-tone bed
  stand-ins, no silent `adelay=0` success path, public 87-task
  counts stay 0/62/12/13 (XD 0/8/1/1), LICENSE.core
  (`508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`)
  / SQLite `user_version` / frozen tests / `pubspec.yaml`
  untouched. Source clone left at
  `74a92608ef60904e525d24cc9a249b5fd68ccfce`, unmodified, push
  URL DISABLED.
