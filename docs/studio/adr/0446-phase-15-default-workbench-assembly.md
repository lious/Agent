# ADR 0446 — Phase 15 default workbench assembly

- Status: Accepted
- Date: 2026-12-03 (Asia/Shanghai)
- Increment: 15.05

## Context

Increments 15.01–15.04 delivered Web-safe contracts for a sidechain
auto-ducking planner with an FFmpeg 7.1.5 `sidechaincompress` graph and
a dialogue / music balance auditor, a film-grain / halation / vignette
optical-look pipeline, a 3D camera-path evaluator with transition-shader
presets, and multi-locale subtitle tracks with glossary compliance plus
SRT / WebVTT / ASS bundle export. The default workbench needed honest
entry points on the same clean assembly pattern used in Phase 14
(ADR 0441), without introducing `dart:io` on Web or overflowing desktop
or compact shells.

## Decision

1. **混音 tab** — `AutoDuckingSpec` exposes the four catalogued presets
   (`podcast_dialogue` / `vlog_voiceover` / `cinematic_subtle` /
   `aggressive_broadcast`). `SidechainDuckingPlanner` compiles a 6.000 s
   fixture (speech `1.5–3.5 s`) into a live `sidechaincompress` /
   `volume` graph. `DialogueMusicBalanceAuditor` reports ducking
   headroom and a `pass` / `warn` / `fail` status from deterministic
   loudness readings. This is a planner preview; it does not spawn
   FFmpeg inside the workbench.
2. **调色 tab** — `FilmStockLookPreset` lists the five parametric stock
   looks. `OpticalLookPipeline` compiles a lexicographic uniform
   dictionary and evaluates a mid-frame highlight sample so monochrome
   and bloom differences are visible.
3. **动效 tab** — `CameraPathEvaluator` interpolates a two-keyframe
   ease-in-out path (0–2000 ms) at 0 / 50 / 100 percent with a 180°
   cinematic shutter. `TransitionShaderSpec` compiles uniforms for the
   six built-in bilingual presets at the current transition progress.
4. **动态字幕 tab** — `SubtitleLocaleTrack` seeds English, Simplified
   Chinese, and Arabic fixtures (bilingual-bound en/zh, inferred RTL on
   `ar-SA`). `TranslationGlossary` detects a deliberate missing
   “Studio” → “工作室” hit on the Chinese machine-draft cue.
   `LocaleTimingComplianceAuditor` audits the selected track and
   batch-exports SRT / WebVTT / ASS with a canonical file-map preview.

## Consequences

- Default workbench surfaces stay Web-safe (no new `dart:io` in
  `packages/studio_editor_ui/lib/` or `apps/studio_web/lib/`).
- Phase 15 panels are engine demos driven by deterministic fixtures;
  they do not run FFmpeg, invent translations, or persist a review
  journal.
- Directed workbench + persistence regression, package tests, Python
  guardrails, and Web / Linux debug builds were observed as follows
  (2026-12-03, Asia/Shanghai):

  - `flutter analyze packages/studio_editor_ui apps/studio_web apps/studio_demo`:
    0 issues
  - Directed `packages/studio_editor_ui` workbench + persistence suite
    (the 14.05 set plus the four new 15.05 assembly tests): **204/204**,
    zero RenderFlex overflow at the 1600×1100 assembly viewport
  - `flutter test` in `apps/studio_web`: **16/16**
  - `python3 -m pytest tools/tests/test_s10_*guardrail*.py -q`: **44/44**
  - `flutter build web --debug` in `apps/studio_web`: **exit 0**
  - `flutter build linux --debug` in `apps/studio_demo`: **exit 0**

  A grep of the Increment 15.05 diff found no new `dart:io` imports under
  `packages/studio_editor_ui/lib/` or `apps/studio_web/lib/` (the two
  pre-existing editor_ui imports in `studio_editor_ui.dart` and
  `resource_preservation_panel.dart` are unchanged) and no JS-unsafe
  int64-max literals (`0x7fff…` / `1 << 63`). Redlines held:
  `LICENSE.core` sha256
  `508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`,
  SQLite `user_version = 9`, public 87-task counts `0/62/12/13`, XD
  `0/8/1/1`. Build artifacts remain gitignored (`**/build/`).
