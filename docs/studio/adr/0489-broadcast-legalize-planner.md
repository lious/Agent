# ADR 0489 — Broadcast legalize planner and FFmpeg E2E

- Status: Accepted
- Date: 2026-12-04 (Asia/Shanghai)
- Increment: 24.03

## Context

Phase 24 is an editorial-polish and legal-delivery suite:
dialogue-driven J/L-cut handles, an editorial transition pack,
broadcast-legal range limiting, and short audio crossfades at
edit joins. Editors need a Web-safe planner that, given Rec.709
SDR geometry plus an optional read-only scopes audit, emits a
deterministic FFmpeg 7.1.5 legalize graph that clamps super-black
/ super-white / out-of-gamut samples without remapping mid-gray,
without using `colorlevels` or `eq=saturation` (which would shift
the mid-gray anchor), and without replacing existing scopes,
look-match, batch-match, color-match, LUT, or tonemap paths. The
work belongs in
`packages/studio_color_hdr/lib/src/broadcast_legalize/`.
`scopes/`, `look_match/`, `batch_match/`, `color_match/`,
`color_lut.dart`, and `tonemap.dart` were left untouched.
Isolated replay kept dest barrel order (ending in `scopes`,
`batch_match`, `look_match` after 21.04) and only appended
`export 'src/broadcast_legalize/broadcast_legalize.dart';`. The
increment must stay Web-safe (no `dart:io`, no dart2js-
unsupported 64-bit integer literals; caps use `(1 << 53) - 1`),
must not claim a reserved ADR number in the originating clone,
and must not wire the default workbench (reserved for 24.05).

## Decision

1. **`BroadcastLegalizePlanner.plan` / `planPreset`** accepts
   width, height, source range, Rec.709 SDR only, bit depth, a
   preset id, and an optional scopes summary (`fromGamutAudit` /
   `fromReport`, consumed read-only). It returns a
   `BroadcastLegalizePlan` with `filterGraph`, legal code values,
   hard-limit / soft-shoulder flags, `mapCode` / `mapNormalized`,
   bilingual diagnostics, and `canonicalHash`.

2. **Four catalogued presets:**

   - `broadcast_legal` — studio 16–235, limited delivery
   - `rec709_safe` — tighter 20–230 safety cap, limited
   - `youtube_limited` — studio 16–235, limited delivery
   - `web_full_range_audit` — keep full range and only report
     illegal samples; when samples are out of range, apply a
     mid-gray-anchored soft shoulder (never a 16–235 hard clip)

   Error codes: `BROADCAST_LEGALIZE_INVALID`,
   `BROADCAST_LEGALIZE_UNKNOWN_PRESET`,
   `BROADCAST_LEGALIZE_UNSUPPORTED_COLOR_SPACE`. Warnings /
   info: `BROADCAST_LEGALIZE_ALREADY_LEGAL`,
   `BROADCAST_LEGALIZE_SUPER_BLACK`,
   `BROADCAST_LEGALIZE_SUPER_WHITE`,
   `BROADCAST_LEGALIZE_OUT_OF_GAMUT`,
   `BROADCAST_LEGALIZE_NO_SCOPE_AUDIT`,
   `BROADCAST_LEGALIZE_SOFT_SHOULDER`,
   `BROADCAST_LEGALIZE_UNSAFE_CLIP_AVOIDED` (illegal ratio
   ≥ 0.85 withholds a hard clip of the whole frame).

   Filter graphs were checked against this machine's FFmpeg
   7.1.5 help. The main path is `format` + `limiter` + `scale`
   (`in_range` / `out_range` identical so mid-gray is not
   remapped) + `setparams=range=…`. The web-audit shoulder, when
   needed, uses the verified `curves=…:interp=pchip` with an
   explicit `0.5/0.5` mid-gray anchor. The planner does not spawn
   FFmpeg and does not import `dart:io`.

3. **`studio_color_hdr.dart`** on dest keeps the existing order
   and appends only
   `export 'src/broadcast_legalize/broadcast_legalize.dart';`
   after `look_match`. This module only **plans broadcast
   legalization**; it does not replace look-match or scopes.

4. **`tools/local_render_ai/broadcast_legalize_e2e.sh`** (mode
   `100755`) synthesizes a 320×160 four-band chart (black 0 /
   white 255 / mid-gray 128 / red 255,0,0), plans and applies
   each preset (plus a web-audit shoulder case) with real
   FFmpeg 7.1.5, and checks legal ratios, mid-gray preservation
   (`gray_delta=0`), and canonical hashes. Temporary media lives
   under a unique `/tmp/studio_broadcast_legalize_e2e.XXXXXX`
   workdir and is removed on exit.

## Consequences

- New `lib/src/broadcast_legalize/` sources and
  `test/broadcast_legalize_test.dart` contain no `dart:io`
  imports and no JS-unsafe int64-max literals (caps use
  `(1 << 53) - 1`).
- This increment does not wire chrome into the default workbench.
- Independent verification after isolated replay of
  `/workspace/studio-p24-broadcast-legalize` @
  `86e5f06baced86bb77c96aa293c18fc234df5ce0` onto dest HEAD
  `d5dd87f61fcbdf44136ffd8634a8a9e93d254ea2` in
  `/workspace/agent-foundation-20261125` (2026-12-04,
  Asia/Shanghai). Live dest `studio_color_hdr` test count before
  replay was **178**:

  - `dart analyze packages/studio_color_hdr`: 0 issues
  - `dart test packages/studio_color_hdr`: **204/204**
    (live dest baseline 178 + **26/26** in
    `broadcast_legalize_test.dart`)
  - `bash tools/local_render_ai/broadcast_legalize_e2e.sh`:
    **E2E OK** on FFmpeg 7.1.5 (`/usr/bin/ffmpeg`,
    `7.1.5-0+deb13u1`). Source chart
    `source_legal_16_235_ratio=0.250000`; mid-gray stayed 128
    (`gray_delta=0`) in every case:
    - `broadcast_legal`: black 16 / white 235 / gray 128 / red
      235,16,16; `legal_16_235_ratio=1.000000`; hash
      `sha256:3a04779e7c740286d398b4e44079be3838b914d93fd66e1ba8dc209671099479`
    - `rec709_safe`: black 20 / white 230 / gray 128 / red
      230,20,20; `legal_20_230_ratio=1.000000`; hash
      `sha256:e63a3447ffa89508b9046015b0e8e03fb3c7c7b3fbcbb54b7e1e57ea9f06cdf9`
    - `youtube_limited`: same pixel result as studio 16–235;
      `legal_16_235_ratio=1.000000`; hash
      `sha256:94527cf17aea6bf4479f42ed38d64d500bba2f4bd739cbf642542058689d25de`
    - `web_full_range_audit` (no out-of-range samples): keeps
      0 / 255 / 128 / 255,0,0; `legal_16_235_ratio=0.250000`;
      hash
      `sha256:0ca113cce47500a419360bff5d8abf94fd919d4639114ff96dd580cdefdef138`
    - `web_full_range_audit_shoulder`: black 4 / white 250 /
      gray 128 / red 250,4,4; not hard-clipped to 16–235; hash
      `sha256:62d3e8a4318827208c2c5ac7659e29ff94821034e2b63b5cd3436a5cd90a80b8`
    Temporary `/tmp` workdirs were removed; the repo had no
    leftover media.
  - `python3 -m pytest tools/tests/test_s10_*guardrail*.py -q`:
    **44/44**

  Redlines held: no new `dart:io`, no JS-unsafe int64-max
  literals, `LICENSE.core` / SQLite `user_version` / frozen
  tests / `pubspec.yaml` untouched. The source clone was left
  unmodified. Dest barrel still exports `scopes`, `batch_match`,
  `look_match`, and `broadcast_legalize` in that order.
