# ADR 0509 — Unsharp sharpen planner and FFmpeg E2E

- Status: Accepted
- Date: 2026-12-04 (Asia/Shanghai)
- Increment: 28.03

## Context

Phase 28 is a freeze-hold, sharpen, orientation, and A/V-delay
suite. Editors need a Web-safe planner that, given frame geometry,
frame rate, duration, and a caller-declared luma / chroma matrix
and amount (or a catalogued preset), emits a deterministic FFmpeg
7.1.5 `unsharp` graph without inventing sharpen-strength
detection, and without substituting `hqdn3d` / `nlmeans` denoise,
`eq` / `curves` / `colorbalance`, Look / LUT / tonemap, optical
CPU looks, or Kelvin white-balance. A negative amount stays on
the same `unsharp` path as mild soften and must not become a new
denoise planner. The work belongs in
`packages/studio_color_hdr/lib/src/sharpen/`. `denoise/`,
`deflicker/`, `broadcast_legalize/`, `scopes/`, `look_match/`,
`batch_match/`, `color_match/`, `color_lut.dart`, `tonemap.dart`,
`optical/`, `qualifier/`, and `white_balance/` were left
untouched (the new planner may import existing optical JSON /
validate helpers but does not modify those trees). Isolated
replay kept dest barrel order (ending in `white_balance` after
27.03) and only appended `export 'src/sharpen/sharpen.dart';`.
The increment must stay Web-safe (no `dart:io`, no
dart2js-unsupported 64-bit integer literals; caps use
`(1 << 53) - 1`), must not claim a reserved ADR number in the
originating clone, and must not wire the default workbench
(reserved for 28.05). Dest had already moved past the clone's
unique parent `595982e` (through 28.04, 28.01, then 28.02), so
file contents were copied onto the current tip rather than
fast-forwarding the clone SHA.

## Decision

1. **`SharpenPlanner`** accepts a `SharpenRequest` (optional
   already-resolved preset) and compiles a `SharpenPlan` with an
   `unsharp` graph, resolved matrix / amount, clamp flags,
   `canonicalHash`, and bilingual diagnostics. Schema
   `studio.sharpen.v1`. The planner does not spawn FFmpeg, does
   not invent a detection intensity, does not read the clock, and
   does not use a RNG. Filter options were checked against this
   machine's FFmpeg 7.1.5 `ffmpeg -h filter=unsharp` and a live
   init probe:

   - Matrix `lx`/`ly`/`cx`/`cy` first clamp into `[3, 23]`. Even
     sizes are invalid natively (`Invalid even size`) and are
     snapped down to the previous odd.
   - After odd-clamping, if
     `(floor(x/2)+floor(y/2))*2 > 25` (half-span ceiling 12),
     the larger side shrinks by 2 (Y first when equal); e.g.
     `15×15` / `23×23` → `13×13`. Diagnostics:
     `SHARPEN_MATRIX_CLAMPED`, `SHARPEN_MATRIX_SPAN_CLAMPED`.
   - `la` / `ca` clamp into `[-2, 5]`
     (`SHARPEN_AMOUNT_CLAMPED`).
   - `report_only` emits an empty graph
     (`SHARPEN_REPORT_ONLY`) and leaves pixels unchanged.
   - Applying presets diagnose `SHARPEN_APPLIED`. Unknown
     preset / invalid fields use `SHARPEN_UNKNOWN_PRESET` /
     `SHARPEN_INVALID`.

2. **Four catalogued presets** (short option names in help
   order `lx`, `ly`, `la`, `cx`, `cy`, `ca`; alpha left at
   FFmpeg defaults):

   - `subtle_luma` —
     `unsharp=lx=5:ly=5:la=0.5:cx=5:cy=5:ca=0.0`
   - `standard_luma` — `la=1.0` (same matrix)
   - `strong_luma` — `la=1.5`
   - `report_only` — empty filter graph; pixels unchanged

3. **`studio_color_hdr.dart`** on dest keeps the existing order
   and appends only `export 'src/sharpen/sharpen.dart';` after
   `white_balance`. This module only **plans a caller-declared
   unsharp pass**; it does not replace denoise, deflicker, look
   match, or white-balance.

4. **`tools/local_render_ai/sharpen_e2e.sh`** (mode `100755`)
   synthesizes a 160×90 / 24 fps hard step (`x=80`) softened with
   `gblur=sigma=1.2` and a red marker at `(8,8,24,24)`, plans
   and applies all four presets with real FFmpeg 7.1.5, and
   measures edge max-gradient / ROI MAD vs source, flat-region
   ringing PTP (`flat_ringing_ptp_max=4`), marker stability, and
   `report_only` pixel SHA identity. Temporary media lives under
   a `mktemp` `/tmp/studio_sharpen_e2e.*` workdir and is removed
   on exit. The official script was not modified for this replay.

## Consequences

- New `lib/src/sharpen/` sources and `test/sharpen_test.dart`
  contain no `dart:io` imports and no JS-unsafe int64-max
  literals (caps use `(1 << 53) - 1`; comments that mention the
  forbidden forms are documentation only).
- This increment does not wire chrome into the default
  workbench.
- Independent verification after isolated replay of
  `/workspace/studio-p28-sharpen` @
  `490a1080bd6367bcb24f0613cf0995e38a8e2020` onto dest HEAD
  `ceca5c819cf78ddbfb5895a430f870d1b120bfe4` in
  `/workspace/agent-foundation-20261125` (2026-12-04,
  Asia/Shanghai). Live dest `studio_color_hdr` test count
  before replay was **277**:

  - `dart analyze packages/studio_color_hdr`: 0 issues
  - `dart test packages/studio_color_hdr`: **303/303**
    (live dest baseline 277 + **26/26** in
    `sharpen_test.dart`)
  - `bash tools/local_render_ai/sharpen_e2e.sh`:
    **E2E OK** on FFmpeg 7.1.5 (`/usr/bin/ffmpeg`,
    `7.1.5-0+deb13u1`). Official script not modified. Source
    160×90 soft step; pixel SHA
    `85d8755f6b0d0d8b30e2944503f632bec70cc9c07a68de9475d28a183e60aeb5`;
    marker `(8,8,24,24)` stable; source max-grad **82** / MAD
    **70.5**; flat ringing PTP **0** (threshold 4):
    - `subtle_luma`: max-grad **100** / MAD **73.33333333**
      (Δ +18 / +2.83333333)
    - `standard_luma`: max-grad **118** / MAD **76.08333333**
      (Δ +36 / +5.58333333)
    - `strong_luma`: max-grad **138** / MAD **79.25**
      (Δ +56 / +8.75)
    - Amount order holds; max-grad span **38**, MAD span
      **5.91666667**; all three flat ringing PTP **0**
    - `report_only`: empty graph; pixel SHA identical to
      source; gradient / MAD unchanged
    Planner hashes: subtle
    `sha256:4a081852c92d67d182d71dbfee6776fe46526ed37e63eafd4840510aa6d0cc8b`;
    standard
    `sha256:3c9a3700e617d51d26a997788ac0daa5e3796da2ef20287b1a9de72b67595eef`;
    strong
    `sha256:f664066f9d2ac1b16416eabf27416a539d513b49328cd95fb4920f4dd2b47a8c`;
    report_only
    `sha256:a9d002352f6c4f44ec791ac788b52967361197b70400d733ef39e675169cff0b`.
    Temporary workdirs were removed; the repo had no leftover
    media.
  - `python3 -m pytest tools/tests/test_s10_*guardrail*.py -q`:
    **44/44** (existing
    `/workspace/phase6-ui-609-notes/.pyguards/bin/pytest`)

  Redlines held: no new `dart:io`, no JS-unsafe int64-max
  literals, no `hqdn3d` / `nlmeans` / `eq` / `curves` /
  `colorbalance` / LUT / tonemap / optical / white-balance
  stand-ins, must-not-modify trees untouched, public 87-task
  counts stay 0/62/12/13 (XD 0/8/1/1), LICENSE.core
  (`508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`)
  / SQLite `user_version` / frozen tests / `pubspec.yaml`
  untouched. Source clone left at
  `490a1080bd6367bcb24f0613cf0995e38a8e2020`, unmodified, push
  URL DISABLED.
