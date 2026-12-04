# ADR 0534 — Chromashift planner and FFmpeg E2E

- Status: Accepted
- Date: 2026-12-04 (Asia/Shanghai)
- Increment: 33.03

## Context

Phase 33 is a shear, delivery-scale, chroma-shift, and
stereo-width suite. Editors need a Web-safe planner that,
given a caller-declared `cbh` / `cbv` / `crh` / `crv` or a
catalogued preset, emits a deterministic FFmpeg 7.1.5
`chromashift` graph that shifts chroma only, without
touching luma, without inventing automatic chromatic-
aberration detection, and without substituting
`rgbashift`, `lenscorrection`, `eq`, `hue`, `chromanr`, or
`hqdn3d`. The work belongs in
`packages/studio_color_hdr/lib/src/chromashift/`.
`chromanr/`, `denoise/`, `deflicker/`, `broadcast_legalize/`,
`scopes/`, `look_match/`, `batch_match/`, `color_match/`,
`color_lut.dart`, `tonemap.dart`, `optical/`, `qualifier/`,
`white_balance/`, `sharpen/`, `deband/`, `deblock/`, and
`colorspace_matrix/` were left untouched. Isolated replay
kept dest barrel order (ending in `chromanr` after 32.03)
and only appended
`export 'src/chromashift/chromashift.dart';`. The increment
must stay Web-safe (no `dart:io`, no dart2js-unsupported
64-bit integer literals; caps use `(1 << 53) - 1`), must
not claim a reserved ADR number in the originating clone,
and must not wire the default workbench (reserved for
33.05). Dest HEAD was still the Phase 33 plan
`e3f315f824cdf31b0072417a6bfade556b4f0b98`, which is also
the clone's unique parent; file contents were copied onto
the current tip rather than cherry-picking or
fast-forwarding the clone SHA
`4717c7b438108ff57e7bfcb31fb375ed216ccc42`.

Live FFmpeg 7.1.5-0+deb13u1 (`/usr/bin/ffmpeg`) treats a
bare `chromashift` and an all-zero shift with
`edge=smear` as bit-exact identity. Those graphs must not
count as applied; missing shifts or an all-zero vector
yield `insufficientChromashiftSpec` and an empty graph.
An illegal `edge`, out-of-range shift, or unknown preset
yields `invalidChromashiftSpec` and an empty graph; values
are not clamped. Applied graphs write every key in this
order: `cbh`, `cbv`, `crh`, `crv`, `edge`. The locked
string includes the `[0:v]` / `[vout]` labels and does
**not** append `format=yuv420p`. Presets lock
`edge=smear`; the same mild displacement with
`edge=wrap` produces a different full-frame SHA and UV
MAD, so `edge` must be written. Acceptance measures raw
Y, U, and V planes (not decoder-expanded RGB): applied
presets must keep luma bit-exact and only move UV. The
same plate under `hqdn3d=4:3:6:4.5` moves luma, and under
`rgbashift=rh=-2:bh=2` moves both luma and chroma, so
neither may be used as the implementation or as a passing
E2E stand-in.

`report_only` must be an empty graph that echoes the four
shifts, `edge`, and frame size, never a default
`chromashift`.

## Decision

1. **`ChromashiftPlanner`** accepts a request (or
   `planPreset`) and compiles a `ChromashiftPlan` (schema
   `studio.chromashift.v1`). The planner does not spawn
   FFmpeg, does not invent chromatic-aberration detection,
   does not read the clock, and does not use a RNG.
   Catalog applied graphs write every locked key, include
   `[0:v]` / `[vout]`, and do not append `format=yuv420p`.
   The planner never emits `enable=` or a bare
   `chromashift`. Legal windows are `cbh` / `cbv` / `crh`
   / `crv` ∈ [−255, 255] and `edge` = `smear` or `wrap`.
   A missing four-shift declaration with no known preset,
   or a resulting all-zero vector, yields
   `insufficientChromashiftSpec` and an empty graph. An
   invalid edge, out-of-range shift, or unknown preset
   (catalog `fromId` also uses
   `CHROMASHIFT_UNKNOWN_PRESET`) yields
   `invalidChromashiftSpec` and an empty graph; values are
   not clamped. These codes and the isolated state keys
   `chromaShift*` / `p33-chromashift-*` are not
   `chromaNr*` or `denoise*` codes or keys. A successful
   applying plan records `CHROMASHIFT_APPLIED`.
   `report_only` echoes the four shifts, `edge`, and frame
   size, emits an empty graph, and records
   `CHROMASHIFT_REPORT_ONLY`.

2. **Three catalogued presets.** Locked applied graphs, no
   trailing `format=yuv420p`:

   - `chroma_shift_mild` —
     `[0:v]chromashift=cbh=2:cbv=0:crh=-2:crv=0:edge=smear[vout]`
     (plan hash
     `sha256:a27dcf8236d60782cd8869a9d10546f8dcb9eb8402e90c1908b48dbe323ff2a1`)
   - `chroma_shift_strong` —
     `[0:v]chromashift=cbh=8:cbv=0:crh=-8:crv=0:edge=smear[vout]`
     (plan hash
     `sha256:446f1c8597158be6a5936dc37e0f87e59b5f735d6409fb1d8eb882f741c0b8c8`)
   - `report_only` — empty filter graph; echoes the four
     shifts, `edge`, and frame size (plan hash
     `sha256:8dcf0cabbf81bd876dd37e86524db64d437ea253e2c4cca61a91316c82799dd9`)

   A larger horizontal displacement is a stronger
   lateral chromatic-aberration correction. On this
   binary, strong UV MAD is 4.0000× mild (8/2).

3. **`studio_color_hdr.dart`** on dest keeps the existing
   order and appends only
   `export 'src/chromashift/chromashift.dart';`
   after `chromanr`. This module only **plans a
   caller-declared `chromashift`**; it does not replace
   the existing `chromanr/` planner, denoise, deband,
   deblock, sharpen, or colorspace-matrix.

4. **`tools/local_render_ai/chromashift_e2e.sh`**
   (mode `100755`) synthesizes a lavfi `smptebars` plate at
   320×180 / 24 fps / 2.000 s (48 frames) as raw `yuv420p`,
   compiles the catalog graphs without launching FFmpeg from
   the planner, applies the graphs with `/usr/bin/ffmpeg`
   7.1.5, and measures *code values* on raw Y, U, and V
   planes (not decoder-expanded RGB). `hqdn3d=4:3:6:4.5`
   and `rgbashift=rh=-2:bh=2` controls on the same plate
   are recorded as contrasts, not a pass. Temporary media
   lives under a unique `mktemp` directory
   `/tmp/studio_chromashift_e2e.XXXXXX` and is removed on
   exit. The official script was not modified for this
   replay.

## Consequences

- New `lib/src/chromashift/` sources and
  `test/chromashift_test.dart` contain no `dart:io` imports
  and no JS-unsafe int64-max literals (caps use
  `(1 << 53) - 1`).
- This increment does not wire chroma-shift into the
  default workbench.
- Independent verification after isolated replay of
  `/workspace/studio-p33-chromashift` @
  `4717c7b438108ff57e7bfcb31fb375ed216ccc42` onto dest HEAD
  `e3f315f824cdf31b0072417a6bfade556b4f0b98` in
  `/workspace/agent-foundation-20261125` (2026-12-04,
  Asia/Shanghai). Live dest `studio_color_hdr` test count
  before replay was **408**:

  - `dart analyze packages/studio_color_hdr`: 0 issues
  - `dart test packages/studio_color_hdr`: **435/435**
    (live dest baseline 408 + **27/27** in
    `chromashift_test.dart`)
  - `bash tools/local_render_ai/chromashift_e2e.sh`:
    **E2E OK** on FFmpeg 7.1.5 (`/usr/bin/ffmpeg`,
    `7.1.5-0+deb13u1`) and Dart 3.14.0. Official script not
    modified. Helpers used `python3`. Workdir
    `/tmp/studio_chromashift_e2e.GKtiJO` (unique `mktemp`,
    cleaned on exit). Measurements are on raw `yuv420p`
    planes. Size 320×180, 48 frames, duration 2.000 s on
    every applied path.
    - Source full-frame SHA
      `8266b2ee18599cac8ada2fb97da3bd7e2815c774a533e9e7557303c4e6a45e80`.
    - Applied luma SHA (source = mild = strong = wrap)
      `500ac0ad342dd6ad60d14a4d2725d4f9405611aad32d2bb60742f22b415372d4`;
      Y MAD = 0.000000 on every applied preset.
    - `chroma_shift_mild`: full-frame SHA
      `6815f3858adf6b45139769db7b7f985efd0870b7708e6cff2efea9031c89b049`;
      U MAD 5.5283, V MAD 3.7186, UV MAD **4.6235**.
    - `chroma_shift_strong`: full-frame SHA
      `1bde48bfb4785f9e09ca9ab75d144ebc2e01db5d87c471de16fbaedf3f4b8b23`;
      U MAD 22.1133, V MAD 14.8744, UV MAD **18.4939**
      (4.0000× mild). Size / duration held 320×180 /
      2.000 s / 48 frames.
    - `report_only`, empty spec, all-zero, and out-of-
      range: empty graph; full-frame SHA identical to the
      source (copy_source). All-zero / missing →
      `insufficientChromashiftSpec`; out-of-range →
      `invalidChromashiftSpec`.
    - Same mild displacement with `edge=wrap`: full-frame
      SHA
      `b9cf2b244a2991af3ef67ce4691403098003499ada881c57daccfa0e02251de0`
      (≠ mild smear); UV MAD 5.1764; Y still unchanged.
    - `hqdn3d=4:3:6:4.5` contrast (not a pass): luma SHA
      changes to
      `db683d10ed71707a9cbc49df571a4d057b972099bae8def3c513b53583a31f64`,
      Y MAD 0.000730; UV MAD 0.0000 on this clean plate.
    - `rgbashift=rh=-2:bh=2` contrast (not a pass): full-
      frame SHA
      `51a2b79e890263f4bef5a705bd2fb0734edd7b11d1ebbcda944f60fd26f24dca`,
      Y SHA
      `10b48e812bd0f55fb25db5eda12859dfd31972038ccea7b24943310d6a6490dd`,
      Y MAD 2.121806, UV MAD 2.9005.
    Temporary workdirs were removed; the repo had no leftover
    media.

  Redlines held: no new `dart:io`, no JS-unsafe int64-max
  literals, no `rgbashift` / `lenscorrection` / `hqdn3d` /
  `chromanr` implementation or E2E stand-in, no `enable=`,
  no bare `chromashift` as an applied graph, no reused
  `chromaNr*` / `denoise*` error codes or state keys, no
  invented chromatic-aberration detection, `report_only` /
  missing / all-zero / invalid are empty graphs, catalog
  graphs lock the full key set including `edge=smear`
  without trailing `format=yuv420p`, must-not-modify trees
  including `chromanr/`, `denoise/`, `deband/`, `deblock/`,
  and `colorspace_matrix/` untouched, public 87-task counts
  stay 0/62/12/13 (XD 0/8/1/1), LICENSE.core
  (`508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`)
  / SQLite `user_version = 9` / frozen tests /
  `pubspec.yaml` untouched. Source clone left at
  `4717c7b438108ff57e7bfcb31fb375ed216ccc42`, unmodified,
  push URL DISABLED. Sibling clones
  `/workspace/studio-p33-shear`,
  `/workspace/studio-p33-delivery-scale`, and
  `/workspace/studio-p33-extrastereo` were left untouched.
  No other Phase 33 increments were replayed in this
  commit, and 33.01 / 33.02 / 33.04 / 33.05 were not
  started. This commit writes only ADR 0534. ADR numbers
  0532, 0533, 0535, and 0536 remain reserved and unwritten.

