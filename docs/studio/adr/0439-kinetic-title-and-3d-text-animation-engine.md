# ADR 0439 — Kinetic title templates and 3D text animation evaluator

- Status: Accepted
- Date: 2026-12-03 (Asia/Shanghai)
- Increment: 14.03 / @跨端

## Context

Phase 14 needed a Web-safe kinetic-title and 3D subtitle animation
engine: built-in bilingual templates, enter/hold/exit timing, glyph or
word stagger that does not break CJK or emoji, and 16:9 / 9:16 / 1:1
safe-area clamping — without importing `dart:io` into
`packages/studio_motion_fx`, and without claiming a GPU compositor or
an After Effects / Motion template runtime.

## Decision

1. **`KineticTitleTemplate`** ships six built-in presets with stable
   wire ids and bilingual names: `lower_third_broadcast` (广播级下三分
   之一条), `kinetic_pop_in` (动态弹入), `3d_flip_reveal` (3D 翻转显现),
   `typewriter_minimal` (极简打字机), `neon_glitch_slam` (霓虹故障重击),
   and `cinematic_fade_track` (电影感淡入字距展开).
   **`TitlePhaseDurations`** stores enter / hold / exit in integer
   microseconds (each `>= 0`, total `> 0`). Stagger step and per-unit
   active duration are validated, and at evaluation time the effective
   step is shrunk so the last unit still converges inside the phase.
2. **`TitleTransform3D`** covers translate X/Y/Z, rotate X/Y/Z,
   `perspectiveDepth`, scale, opacity, and blur. The default
   constructor clamps finite values into documented rails (translate
   `[-100, 100]`, rotation `[-360, 360]`, depth `[100, 10000]`, scale
   `[0, 10]`, opacity `[0, 1]`, blur `[0, 100]`); `strict` rejects
   out-of-range values instead. `NaN` / `±Infinity` are always
   rejected. The type provides `identity`, `lerp`, and canonical JSON
   round-trips.
3. **`KineticTitleEvaluator`** evaluates a template at a timestamp into
   immutable per-unit snapshots. **`KineticTitleTextSplitter`**
   tokenizes in `glyph` mode (one Unicode rune, surrogate pairs kept
   intact, whitespace tokens retained) or `word` mode (whitespace
   dropped, additional splits at Latin / CJK / emoji script
   boundaries). **`TitleSafeAreaSpec`** clamps anchors into documented
   unit-frame insets for 16:9 (`[0.10, 0.90]²`), 9:16 (`x ∈ [0.08,
   0.92]`, `y ∈ [0.12, 0.80]`), and 1:1 (`[0.10, 0.90]²`). Templates,
   transforms, and evaluated frames have byte-stable canonical JSON
   round-trips.

## Consequences

- `packages/studio_motion_fx/lib/` stays zero `dart:io`.
- This is a deterministic CPU animation planner, not a GPU typography
  renderer and not a Motion / After Effects plugin host. The engine is
  not yet wired into the default workbench chrome.
