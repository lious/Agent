# ADR 0504 — White-balance planner and FFmpeg E2E

- Status: Accepted
- Date: 2026-12-04 (Asia/Shanghai)
- Increment: 27.03

## Context

Phase 27 is a master-delivery bookend and finish-polish suite:
single-stream video bookend fades, persistent delivery watermark,
Kelvin white-balance apply, and program-level audio bookend
fades. Editors need a Web-safe planner that, given frame geometry
plus a caller-declared Kelvin temperature (and optional `mix` /
`pl`), emits a deterministic FFmpeg 7.1.5 `colortemperature`
graph without inventing AWB detection timestamps, without
substituting `colorbalance` / LUT / `eq` / optical CPU looks /
look-match recipe markdown, and without replacing denoise,
deflicker, broadcast legalize, look-match, batch match, or
optical pipelines. The work belongs in
`packages/studio_color_hdr/lib/src/white_balance/`. `denoise/`,
`deflicker/`, `broadcast_legalize/`, `scopes/`, `look_match/`,
`batch_match/`, `color_match/`, `color_lut.dart`, `tonemap.dart`,
`optical/`, and `qualifier/` were left untouched (shared
`optical_json` / `optical_validate` helpers may be imported for
canonical JSON / clamping only). Isolated replay kept dest
barrel order (ending in `denoise` after 26.03) and only appended
`export 'src/white_balance/white_balance.dart';`. The increment
must stay Web-safe (no `dart:io`, no dart2js-unsupported 64-bit
integer literals; caps use `(1 << 53) - 1`), must not claim a
reserved ADR number in the originating clone, and must not wire
the default workbench (reserved for 27.05).

## Decision

1. **`WhiteBalancePlanner`** accepts a `WhiteBalanceRequest`
   (width / height / frameRate / durationSeconds / presetId, with
   optional `temperatureKelvin` / `mix` / `pl`) and compiles a
   `WhiteBalancePlan`. Kelvin is clamped to FFmpeg's
   `[1000, 40000]`; `mix` / `pl` to `[0, 1]`. The planner does
   not spawn FFmpeg, does not invent AWB timestamps, does not
   read the clock, and does not use a RNG. `report_only` emits
   an empty graph and leaves pixels unchanged.

2. **Four catalogued presets.** Filter options were checked
   against this machine's FFmpeg 7.1.5
   `ffmpeg -h filter=colortemperature`
   (`temperature` 1000–40000 default 6500; `mix` 0–1 default 1;
   `pl` 0–1 default 0):

   - `daylight_5600` —
     `colortemperature=temperature=5600:mix=1:pl=0`
   - `tungsten_3200` —
     `colortemperature=temperature=3200:mix=1:pl=0`
   - `cloudy_6500` —
     `colortemperature=temperature=6500:mix=1:pl=0`
   - `report_only` — empty filter graph; pixels unchanged

3. **`studio_color_hdr.dart`** on dest keeps the existing order
   and appends only
   `export 'src/white_balance/white_balance.dart';` after
   `denoise`. This module only **plans Kelvin white-balance
   apply**; it does not replace look-match recipes, optical
   looks, denoise, or deflicker.

4. **`tools/local_render_ai/white_balance_e2e.sh`** (mode
   `100755`) synthesizes a warm-gray plate (`rgb=176,128,80`)
   with a fixed marker at `(20,20,36,36)`, plans and composites
   all repair presets plus a custom 4500 K override and
   `report_only` with real FFmpeg 7.1.5, and measures R−B delta
   / chroma shift toward the requested Kelvin, marker stability,
   and `report_only` pixel SHA identity. Temporary media lives
   under a `mktemp` `/tmp/studio_white_balance_e2e.*` workdir
   and is removed on exit.

## Consequences

- New `lib/src/white_balance/` sources and
  `test/white_balance_test.dart` contain no `dart:io` imports and
  no JS-unsafe int64-max literals (caps use `(1 << 53) - 1`).
- This increment does not wire chrome into the default
  workbench.
- Independent verification after isolated replay of
  `/workspace/studio-p27-white-balance` @
  `de35d874c95f916726bff505410e26c468a678bd` onto dest HEAD
  `9bebc86c3590ee5bf6df41eba2b602969349aead` in
  `/workspace/agent-foundation-20261125` (2026-12-04,
  Asia/Shanghai). Live dest `studio_color_hdr` test count
  before replay was **253**:

  - `dart analyze packages/studio_color_hdr`: 0 issues
  - `dart test packages/studio_color_hdr`: **277/277**
    (live dest baseline 253 + **24/24** in
    `white_balance_test.dart`)
  - `bash tools/local_render_ai/white_balance_e2e.sh`:
    **E2E OK** on FFmpeg 7.1.5 (`/usr/bin/ffmpeg`,
    `7.1.5-0+deb13u1`). The official script was not modified.
    Source warm gray `rgb=176,128,80`, `source_rb_delta=96`,
    source RGB SHA
    `cd378e2b5331002b16e30d40ecc841e0e9b3854de6b5c45b1d34015590cb2a7d`;
    marker `(20,20,36,36)` stable on every path
    (`marker_stable=1`):
    - `tungsten_3200`: rb **138** (shift +42)
    - `custom_4500`: rb **118** (shift +22)
    - `daylight_5600`: rb **106** (shift +10)
    - `cloudy_6500`: rb **98** (shift +2)
    - Kelvin direction order tungsten > custom > daylight >
      cloudy; `kelvin_rb_span=40`;
      `kelvin_direction_order_ok=1`
    - `report_only`: empty graph; RGB SHA identical to source;
      `report_only_pixels_unchanged=1`
    Temporary `/tmp` workdirs were removed; the repo had no
    leftover media.
  - `python3 -m pytest tools/tests/test_s10_*guardrail*.py -q`:
    **44/44**

  Redlines held: no new `dart:io`, no JS-unsafe int64-max
  literals, no `colorbalance` / LUT / `eq` / optical /
  look-match stand-ins, public 87-task counts stay 0/62/12/13
  (XD 0/8/1/1), LICENSE.core
  (`508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`)
  / SQLite `user_version` / frozen tests / `pubspec.yaml`
  untouched. Source clone left at
  `de35d874c95f916726bff505410e26c468a678bd`, unmodified, push
  URL DISABLED.
