# ADR 0475 — Dialogue-driven B-roll insert planner and FFmpeg overlay E2E

- Status: Accepted
- Date: 2026-12-04 (Asia/Shanghai)
- Increment: 21.02

## Context

Phase 21 covers program loudness compliance, dialogue-driven B-roll
placement, client review notes, and shot-level grade transfer.
Editors need a Web-safe planner that can place B-roll over a talking-
head A-roll from dialogue cues and a candidate library — honouring
opening-hook protection, minimum gaps, coverage caps, and J/L-cut
audio leads — then compile a deterministic FFmpeg `overlay` / `trim`
graph and prove it on a real composite. The work belongs in
`packages/studio_nle_ops/lib/src/broll_insert/`. Public planner
names `BrollInsertPlanner` / `BrollInsertPlan` / `BrollInsertConfig`
were free in the package; FPS alignment helpers in this module are
hidden from the barrel so they do not collide with the same top-level
names already exported by `src/scene_cut_split/`. The increment must
stay Web-safe (no `dart:io`, no dart2js-unsupported 64-bit integer
literals), must not claim a reserved ADR number in the originating
clone, and must not wire the default workbench (reserved for a later
assembly increment).

## Decision

1. **`BrollInsertConfig`** catalogues three density presets via
   `builtInPresets` / `byId`:

   - `talking_head_sparse` — max coverage 0.28, min gap 1800 ms,
     clips 1200–3000 ms, hook protect 3000 ms, J/L-cut 250 ms
   - `explainer_dense` — max coverage 0.55, min gap 600 ms,
     clips 800–2500 ms, hook protect 1500 ms, J/L-cut 200 ms
   - `documentary_natural` — max coverage 0.40, min gap 1200 ms,
     clips 1500–4000 ms, hook protect 2500 ms, J/L-cut 400 ms

2. **`BrollInsertPlanner`** takes a validated config, dialogue cues,
   and a B-roll candidate library, then emits a deterministic
   `BrollInsertPlan`: chosen insert windows, suppressed cues
   (including `hook_protect`), coverage statistics, J/L-cut audio
   windows, and a compiled `filterComplex` using `trim` / `overlay`
   / `atrim` / `adelay` / `amix`. Plans round-trip through
   key-sorted canonical JSON. The planner does not spawn FFmpeg.

3. **`broll_insert.dart`** hides `canonicalizeFps`,
   `alignTimestampMsAtOrAfter`, `alignTimestampMsAtOrBefore`,
   `alignTimestampMsToFps`, `frameIndexAtMs`, and
   `timestampMsAtFrame` so `studio_nle_ops.dart` can append only
   `export 'src/broll_insert/broll_insert.dart';` without an
   `ambiguous_export` against `src/scene_cut_split/`.

4. **`tools/local_render_ai/broll_insert_e2e.sh`** (mode `100755`)
   synthesizes an 8 s grey A-roll plus coloured B-roll plates,
   runs the planner on `explainer_dense`, composites the compiled
   graph with real FFmpeg 7.1.5, and samples hook / insert frames.
   Temporary media lives only under `/tmp/` and is removed on exit.

## Consequences

- New `lib/src/broll_insert/` sources and
  `test/broll_insert_planner_test.dart` contain no `dart:io`
  imports and no JS-unsafe int64-max literals.
- This increment does not wire chrome into the default workbench.
- Independent verification after isolated replay of
  `/workspace/studio-p21-broll-insert` @
  `822ee4821bc39b8336130df792a8039370535a30` into
  `/workspace/agent-foundation-20261125` (2026-12-04,
  Asia/Shanghai):

  - `dart analyze packages/studio_nle_ops`: 0 issues
  - `dart test packages/studio_nle_ops`: **203/203**
    (baseline 186 + **17/17** in `broll_insert_planner_test.dart`)
  - `bash tools/local_render_ai/broll_insert_e2e.sh`:
    **E2E OK** on FFmpeg 7.1.5, preset `explainer_dense`
    (hook 1500 ms, min gap 600 ms). Inserts:
    `insert_001 broll_red 3000-5000`;
    `insert_002 broll_blue 5600-7500`
    (opening cue suppressed as `hook_protect`; 2 of 3 cues
    covered). Composed duration 8.000 s video / 8.000 s audio,
    A/V delta 0.000 s, 240 frames. Frame samples: hook mid
    0.750 s grey (rgb 46,37,47); 4.000 s red (253,0,1);
    6.550 s blue (0,1,254). Workdir
    `/tmp/studio_broll_insert_e2e.*` was removed; the repo had
    no leftover media.
  - `python3 -m pytest tools/tests/test_s10_*guardrail*.py -q`:
    **44/44**

  Redlines held: `LICENSE.core` sha256
  `508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`,
  SQLite `user_version = 9`, public 87-task counts `0/62/12/13`,
  XD `0/8/1/1`. Both source clones were left unmodified.
