# ADR 0514 — Deband planner and FFmpeg E2E

- Status: Accepted
- Date: 2026-12-04 (Asia/Shanghai)
- Increment: 29.03

## Context

Phase 29 is a deskew, delivery-flip, deband, and rumble-cleanup
suite. Editors need a Web-safe planner that, given frame geometry,
frame rate, duration, and caller-declared (or catalogued) plane
thresholds, `range`, `blur`, and `coupling`, emits a deterministic
FFmpeg 7.1.5 `deband` graph without inventing a banding-detection
strength, and without substituting `hqdn3d` / `nlmeans` denoise,
`unsharp`, `eq` / `curves` / `hue` / `colorbalance`, `deflicker`,
Look / LUT / tonemap, optical CPU looks, Kelvin white-balance, or
`deblock`. The work belongs in
`packages/studio_color_hdr/lib/src/deband/`. `denoise/`,
`deflicker/`, `broadcast_legalize/`, `scopes/`, `look_match/`,
`batch_match/`, `color_match/`, `color_lut.dart`, `tonemap.dart`,
`optical/`, `qualifier/`, `white_balance/`, and `sharpen/` were
left untouched (the new planner may import existing optical JSON
helpers but does not modify those trees). Isolated replay kept dest
barrel order (ending in `sharpen` after 28.03) and only appended
`export 'src/deband/deband.dart';`. The increment must stay
Web-safe (no `dart:io`, no dart2js-unsupported 64-bit integer
literals; caps use `(1 << 53) - 1`), must not claim a reserved ADR
number in the originating clone, and must not wire the default
workbench (reserved for 29.05). Dest had already moved past the
clone's unique parent `b9fd4e7` through 29.02 / ADR 0513 then
29.04 / ADR 0515 (`07a2475d41a9c3452c6c3ac8563f558914bceff5`), so
file contents were copied onto the current tip rather than
fast-forwarding the clone SHA.

## Decision

1. **`DebandPlanner`** accepts a `DebandRequest` (optional
   already-resolved preset) and compiles a `DebandPlan` with a
   `deband` graph, resolved plane thresholds / range / blur /
   coupling, clamp flags, `canonicalHash`, and bilingual
   diagnostics. Schema `studio.deband.v1`. The planner does not
   spawn FFmpeg, does not invent a banding-detection intensity,
   does not read the clock, and does not use a RNG. Filter
   options were checked against this machine's FFmpeg 7.1.5
   `ffmpeg -h filter=deband` and a live init probe:

   - `1thr`–`4thr` clamp into `[3e-05, 0.5]` (native default
     `0.02`); diagnostic `DEBAND_THRESHOLD_CLAMPED`.
   - `range` is accepted natively from `INT_MIN` to `INT_MAX`
     (default `16`). This planner clamps into the dart2js-safe
     window `[-65535, 65535]`, a verified-accepted subset
     (`DEBAND_RANGE_CLAMPED`). A positive value is FFmpeg's
     random-within-range distance; a negative value is an exact
     pixel distance. The planner does not invent an automatic
     range.
   - `blur` and `coupling` are booleans (defaults true and
     false) and are emitted as `1` / `0`.
   - **`direction` is omitted** from every compiled graph so
     FFmpeg keeps its native `2*PI` default. The help text
     displays that bound as `6.28319`, which this 7.1.5 binary
     rejects as slightly above `2*PI`.
   - Locked long-name key order (help order of
     caller-controlled options; never mixed with short aliases
     `r` / `b` / `c`):
     `deband=1thr=…:2thr=…:3thr=…:4thr=…:range=…:blur=…:coupling=…`.
   - `report_only` emits an empty graph (`DEBAND_REPORT_ONLY`)
     and leaves pixels unchanged. Applying presets diagnose
     `DEBAND_APPLIED`. Unknown preset / invalid fields use
     `DEBAND_UNKNOWN_PRESET` / `DEBAND_INVALID`.

2. **Four catalogued presets** (blur=1, coupling=0 on applying
   presets):

   - `subtle_deband` —
     `deband=1thr=0.02:2thr=0.02:3thr=0.02:4thr=0.02:range=16:blur=1:coupling=0`
   - `medium_deband` — `1thr`–`4thr=0.04`, `range=24`
   - `strong_deband` — `1thr`–`4thr=0.08`, `range=32`
   - `report_only` — empty filter graph; pixels unchanged

3. **`studio_color_hdr.dart`** on dest keeps the existing order
   and appends only `export 'src/deband/deband.dart';` after
   `sharpen`. This module only **plans a caller-declared deband
   pass**; it does not replace denoise, deflicker, sharpen, look
   match, or white-balance.

4. **`tools/local_render_ai/deband_e2e.sh`** (mode `100755`)
   synthesizes a 320×180 / 24 fps / 48-frame banded plate
   (luma gradient 16→240 posterized to 8-DN steps, a hard flat
   step 40|200 at x=270, and a red marker at `(8,8,24,24)`),
   plans and applies all four presets with real FFmpeg 7.1.5,
   and measures banding concentration
   (`mean(ΔY²)/mean(|ΔY|)` in the gradient ROI), unique
   levels, flat-step PTP, hard-edge Δ, marker bbox stability,
   and `report_only` pixel SHA identity. Temporary media lives
   under a `mktemp` `/tmp/studio_deband_e2e.*` workdir and is
   removed on exit. The official script was not modified for
   this replay.

## Consequences

- New `lib/src/deband/` sources and `test/deband_test.dart`
  contain no `dart:io` imports and no JS-unsafe int64-max
  literals (caps use `(1 << 53) - 1`). Mentions of `1 << 63`
  appear only in comments that forbid those literals.
- This increment does not wire chrome into the default
  workbench.
- Independent verification after isolated replay of
  `/workspace/studio-p29-deband` @
  `0aaef1fc90e29b4760e80da41b3d83b05cc84a50` onto dest HEAD
  `07a2475d41a9c3452c6c3ac8563f558914bceff5` in
  `/workspace/agent-foundation-20261125` (2026-12-04,
  Asia/Shanghai). Live dest `studio_color_hdr` test count before
  replay was **303**:

  - `dart analyze packages/studio_color_hdr`: 0 issues
  - `dart test packages/studio_color_hdr`: **329/329**
    (live dest baseline 303 + **26/26** in `deband_test.dart`)
  - `bash tools/local_render_ai/deband_e2e.sh`: **E2E OK** on
    FFmpeg 7.1.5 (`/usr/bin/ffmpeg`, `7.1.5-0+deb13u1`).
    Official script not modified. Banded plate 320×180 / 24 fps
    / 48 frames; source pixel SHA
    `59baa2a0de42570090a97aa283bc5a3e6ec008cecb7c1cfefcb0b11909826f1c`.
    Banding concentration / unique levels / flat-step PTP /
    hard-edge Δ (marker bbox stayed `(8, 8, 24, 24)` on every
    frame):
    - source: conc **8.00000000**, levels 22, ptp 0, edge Δ 160
    - `subtle_deband`: conc **4.27202323** (Δ −3.72797677),
      levels 45, ptp 0, edge Δ 160; plan
      `sha256:43b27386dc6693c1e524dc989a30b355d82469ad0b13c2c44721ff0a4995c08e`
    - `medium_deband`: conc **4.13753853** (Δ −3.86246147),
      levels 45, ptp 0, edge Δ 160; plan
      `sha256:ebb027b02ddda90accef20d44f73734b9227a61020a4efd956ee6f6fbce62727`
    - `strong_deband`: conc **4.11240856** (Δ −3.88759144),
      levels 48, ptp 0, edge Δ 160; plan
      `sha256:2fe314555c00b83e70ab88608894394e9a337797abb5380dc6d39c7b0ad5b52b`
    - intensity order held: source 8.00000000 > subtle
      4.27202323 > medium 4.13753853 > strong 4.11240856;
      subtle→strong span **0.15961467**. Hard edges were not
      softened into intermediates (ptp 0, hard-inter pixels 0).
    - `report_only`: empty graph; conc and pixel SHA identical
      to source; plan
      `sha256:5d6f2fb13dd40e7a2b823dda361c87bf64d263a55891ee356917db737e713edd`
    Temporary workdirs were removed; the repo had no leftover
    media.
  - `python3 -m pytest tools/tests/test_s10_*guardrail*.py -q`:
    **44/44** (existing
    `/workspace/phase6-ui-609-notes/.pyguards/bin/pytest`)

  Redlines held: no new `dart:io`, no JS-unsafe int64-max
  literals, no `hqdn3d` / `nlmeans` / `unsharp` / `eq` /
  `curves` / `hue` / `colorbalance` / `deflicker` / LUT /
  tonemap / optical / white-balance / `deblock` stand-ins, no
  invented banding-detection strength, `direction` omitted,
  must-not-modify trees untouched, public 87-task counts stay
  0/62/12/13 (XD 0/8/1/1), LICENSE.core
  (`508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`)
  / SQLite `user_version` / frozen tests / `pubspec.yaml`
  untouched. Source clone left at
  `0aaef1fc90e29b4760e80da41b3d83b05cc84a50`, unmodified, push
  URL DISABLED.
