# ADR 0529 — Chromanr planner and FFmpeg E2E

- Status: Accepted
- Date: 2026-12-04 (Asia/Shanghai)
- Increment: 32.03

## Context

Phase 32 is a 2:3 inverse-telecine, delivery-fillborders,
chroma-NR, and aemphasis de-emphasis suite. Editors need a
Web-safe planner that, given a caller-declared `thres` or a
catalogued preset, emits a deterministic FFmpeg 7.1.5
`chromanr` graph that suppresses chroma noise without
touching luma, without inventing a noise-detection intensity,
without reading a denoise diagnostic sidecar, and without
substituting `hqdn3d`, `nlmeans`, `atadenoise`, `fftdnoiz`,
`dctdnoiz`, `vaguedenoiser`, `removegrain`, `median`, `cas`,
`fspp`, `gradfun`, `deband`, `deblock`, `unsharp`, or `eq`.
The work belongs in
`packages/studio_color_hdr/lib/src/chromanr/`.
`denoise/`, `deflicker/`, `broadcast_legalize/`, `scopes/`,
`look_match/`, `batch_match/`, `color_match/` (including
`ColorSpaceTransformSpec`), `color_lut.dart`, `tonemap.dart`,
`optical/`, `qualifier/`, `white_balance/`, `sharpen/`,
`deband/`, `deblock/`, and `colorspace_matrix/` were left
untouched. Isolated replay kept dest barrel order (ending in
`colorspace_matrix` after 31.03) and only appended
`export 'src/chromanr/chromanr.dart';`. The increment must
stay Web-safe (no `dart:io`, no dart2js-unsupported 64-bit
integer literals; caps use `(1 << 53) - 1`), must not claim a
reserved ADR number in the originating clone, and must not
wire the default workbench (reserved for 32.05). Dest had
already moved to
`f3d7148cfbd4ca141064e29c9221c7b14f3e0529` (32.01 / ADR
0527, after 32.02 / ADR 0528 and 32.04 / ADR 0530) since the
clone's unique parent
`c129671da1fcfbdbcb7d4c11ee90603dcc206de0` (Phase 32 plan);
file contents were copied onto the current tip rather than
cherry-picking or fast-forwarding the clone SHA.

Live FFmpeg 7.1.5-0+deb13u1 (`/usr/bin/ffmpeg`) treats a
higher `chromanr` `thres` as stronger chroma suppression.
The Phase 32 plan allowed export graphs to append
`format=yuv420p`; this increment locks the full key set
without a trailing `format=yuv420p`, and dest emits that
form. Keys are always written in this order: `thres`,
`sizew`, `sizeh`, `stepw`, `steph`, `threy`, `threu`,
`threv`, `distance`. A UV-only noise plate
(`noise=c0s=0:c1s=30:c2s=30`) is required for acceptance: a
clean plate may be bit-exact identity under `chromanr` and
is not sufficient alone. The same noised plate under
`hqdn3d=4:3:6:4.5` moves luma and barely moves UV, so
`hqdn3d` must not be used as the implementation or as a
passing E2E stand-in.

A missing `thres`+preset, an unknown preset, or an illegal
`thres` must not clamp or invent a default graph.
`report_only` must be an empty graph that echoes
thres / size / frame size, never a default `chromanr`.

## Decision

1. **`ChromanrPlanner`** accepts a request (or `planPreset`)
   and compiles a `ChromanrPlan` (schema `studio.chromanr.v1`).
   The planner does not spawn FFmpeg, does not invent
   chroma-noise detection, does not read a denoise sidecar,
   does not read the clock, and does not use a RNG. Catalog
   applied graphs write every locked key and do not append
   `format=yuv420p`. The planner never emits `enable=`.
   Legal windows are `thres` / `threy` / `threu` / `threv`
   ∈ [1, 200], `sizew` / `sizeh` ∈ [1, 100], `stepw` /
   `steph` ∈ [1, 50], and `distance` = `manhattan` or
   `euclidean`. When the caller supplies only `thres`, the
   remaining keys follow FFmpeg 7.1.5 defaults. An invalid
   `thres`, unknown preset, or missing `thres`+preset yields
   `invalidChromanrSpec` (codes `CHROMANR_INVALID` /
   `CHROMANR_UNKNOWN_PRESET` for catalog `fromId`) and an
   empty graph; values are not clamped. These codes and the
   isolated state keys `chromaNr*` / `p32-chromanr-*` are
   not `denoise*` codes or keys. A successful applying plan
   records `CHROMANR_APPLIED`. `report_only` echoes thres /
   size / frame size, emits an empty graph, and records
   `CHROMANR_REPORT_ONLY`.

2. **Four catalogued presets.** Locked applied graphs, no
   trailing `format=yuv420p`:

   - `chromanr_mild` —
     `chromanr=thres=20:sizew=5:sizeh=5:stepw=1:steph=1:threy=200:threu=200:threv=200:distance=manhattan`
     (plan hash
     `sha256:5b87f62ef176ad1babb3882eb6d87cc842d05f3ae079a42853988e1da3c56822`)
   - `chromanr_medium` —
     `chromanr=thres=30:sizew=5:sizeh=5:stepw=1:steph=1:threy=200:threu=200:threv=200:distance=manhattan`
     (plan hash
     `sha256:1d05d75445983549b10461e053e5428636f8f2dbbbcfd4df6032cdac0ce0c7c5`)
   - `chromanr_strong` —
     `chromanr=thres=50:sizew=5:sizeh=5:stepw=1:steph=1:threy=200:threu=200:threv=200:distance=manhattan`
     (plan hash
     `sha256:d509d2c42af0a36fa608a2ac255447a89e45d522644107f690b339d5c60bbc63`)
   - `report_only` — empty filter graph; echoes thres /
     sizew / sizeh / frame size (plan hash
     `sha256:e00933bb343f9ce45194b6e5c140f0d57fcd885a6581385b2346e86d2a880534`)

   A higher `thres` is stronger chroma suppression.

3. **`studio_color_hdr.dart`** on dest keeps the existing
   order and appends only
   `export 'src/chromanr/chromanr.dart';`
   after `colorspace_matrix`. This module only **plans a
   caller-declared chroma `chromanr`**; it does not replace
   the existing `denoise/` planner, deband, deblock,
   sharpen, or colorspace-matrix.

4. **`tools/local_render_ai/chromanr_e2e.sh`**
   (mode `100755`) synthesizes a lavfi `smptebars` plate at
   320×180 / 24 fps / 2.000 s (48 frames) as raw `yuv420p`,
   adds UV-only noise
   (`noise=c0s=0:c1s=30:c2s=30:c1_seed=1:c2_seed=2`; on this
   FFmpeg 7.1.5 binary the noised SHA matched the unseeded
   `c0s=0:c1s=30:c2s=30` path in the formal handback),
   compiles the catalog graphs without launching FFmpeg from
   the planner, applies the graphs with `/usr/bin/ffmpeg`
   7.1.5, and measures *code values* on raw Y, U, and V
   planes (not decoder-expanded RGB). A `hqdn3d=4:3:6:4.5`
   control on the same noised plate is recorded as a
   contrast, not a pass. Temporary media lives under a
   unique `mktemp` directory
   `/tmp/studio_chromanr_e2e.XXXXXX` and is removed on
   exit. The official script was not modified for this
   replay.

## Consequences

- New `lib/src/chromanr/` sources and
  `test/chromanr_test.dart` contain no `dart:io` imports and
  no JS-unsafe int64-max literals (caps use
  `(1 << 53) - 1`).
- This increment does not wire chrome into the default
  workbench.
- Independent verification after isolated replay of
  `/workspace/studio-p32-chromanr` @
  `53ea74fa1691c19c7574593334b04b2471b49103` onto dest HEAD
  `f3d7148cfbd4ca141064e29c9221c7b14f3e0529` in
  `/workspace/agent-foundation-20261125` (2026-12-04,
  Asia/Shanghai). Live dest `studio_color_hdr` test count
  before replay was **382**:

  - `dart analyze packages/studio_color_hdr`: 0 issues
  - `dart test packages/studio_color_hdr`: **408/408**
    (live dest baseline 382 + **26/26** in
    `chromanr_test.dart`)
  - `bash tools/local_render_ai/chromanr_e2e.sh`:
    **E2E OK** on FFmpeg 7.1.5 (`/usr/bin/ffmpeg`,
    `7.1.5-0+deb13u1`) and Dart 3.14.0. Official script not
    modified. Helpers used `python3`. Workdir
    `/tmp/studio_chromanr_e2e.Epe6Fg` (unique `mktemp`,
    cleaned on exit). Measurements are on raw `yuv420p`
    planes. Size 320×180, 48 frames, duration 2.000 s on
    every applied path.
    - Clean full-frame SHA
      `8266b2ee18599cac8ada2fb97da3bd7e2815c774a533e9e7557303c4e6a45e80`.
    - Noisy full-frame SHA
      `9d11e57c8161318489e012c8135037ead24f90f89895c3ff29e7c51d159f2b13`.
    - Luma SHA (clean = noisy = mild = medium = strong)
      `500ac0ad342dd6ad60d14a4d2725d4f9405611aad32d2bb60742f22b415372d4`;
      Y MAD = 0.000000 on every applied preset.
    - `chromanr_medium`: UV MAD **4.4861** (max 17); U
      stddev **50.7228 → 49.3287** (drop 1.3941); V
      stddev 52.8887 → 51.4925; size / duration held
      320×180 / 2.000 s / 48 frames.
    - Strength order by U-stddev drop / UV MAD:
      mild 0.6402 / 2.2775 < medium 1.3941 / 4.4861 <
      strong 2.4147 / 8.9383.
    - Clean plate + `chromanr_medium`: full-frame SHA
      identical to the clean source (identity).
    - `report_only`: empty graph; full-frame SHA identical
      to the noisy source (not the clean plate).
    - `hqdn3d=4:3:6:4.5` contrast (not a pass): luma SHA
      changes to
      `db683d10ed71707a9cbc49df571a4d057b972099bae8def3c513b53583a31f64`,
      Y MAD 0.000730; UV MAD 0.0824; U stddev
      50.7228 → 50.7241.
    Temporary workdirs were removed; the repo had no leftover
    media.

  Redlines held: no new `dart:io`, no JS-unsafe int64-max
  literals, no `hqdn3d` / `nlmeans` / other-denoiser
  implementation or E2E stand-in, no `enable=`, no reused
  `denoise*` error codes or state keys, no invented
  noise-detection intensity, `report_only` is an empty
  graph, catalog graphs lock the full key set without
  trailing `format=yuv420p`, must-not-modify trees including
  `denoise/`, `deband/`, `deblock/`, and
  `colorspace_matrix/` untouched, public 87-task counts stay
  0/62/12/13 (XD 0/8/1/1), LICENSE.core
  (`508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`)
  / SQLite `user_version = 9` / frozen tests /
  `pubspec.yaml` untouched. Source clone left at
  `53ea74fa1691c19c7574593334b04b2471b49103`, unmodified,
  push URL DISABLED. Sibling clones
  `/workspace/studio-p32-inverse-telecine` @ `ef972e27`,
  `/workspace/studio-p32-aemphasis` @ `f8ab1ba5`, and
  `/workspace/studio-p32-delivery-fillborders` @ `9f08e9c2`
  were left untouched. No other Phase 32 increments were
  replayed in this commit, and 32.05 workbench assembly was
  not started. This commit writes only ADR 0529. ADR number
  0531 remains reserved and unwritten (0527, 0528, and 0530
  already exist).
