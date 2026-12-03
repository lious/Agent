# ADR 0456 — Phase 17 default workbench assembly

- Status: Accepted
- Date: 2026-12-03 (Asia/Shanghai)
- Increment: 17.05

## Context

Increments 17.01–17.04 delivered Web-safe contracts for multi-track
stem mastering with Full Master and Music & Effects (M&E) export
graphs plus an FFmpeg 7.1.5 E2E, a batch shot exposure and
white-balance sync planner, a data-driven dynamic graphics
specification and deterministic frame evaluator, and an offline
media relink planner with an asset tag catalog and bundle manifest.
The default workbench needed honest entry points on the same clean
assembly pattern used in Phase 15 (ADR 0446) and Phase 16
(ADR 0451), without introducing `dart:io` on Web or overflowing
desktop or compact shells.

## Decision

1. **混音 tab** — `StemMixTemplate` exposes `youtube_creator_mix`
   (YouTube 混音), `podcast_dialogue_first` (Podcast 人声), and
   `cinematic_trailer_wide` (广播 M&E). Per-stem dialogue gain and
   mute controls feed `StemMasteringPlanner`, which reports the
   Full Master and M&E filter graphs plus a mastering audit
   readout. Muted stems are omitted from both graphs. This is a
   planner preview; it does not spawn FFmpeg inside the workbench.
2. **调色 tab** — A reference-shot picker switches `hero_neutral`
   and `hero_warm`. `BatchColorSyncPlanner` plans exposure and
   white-balance corrections against deterministic
   `ShotExposureWhiteBalanceStats` fixtures (`shot_plus1ev`,
   `shot_warm`, and the unused hero) and shows a per-shot
   correction readout. One-click apply is a preview flag only; it
   does not bake pixels. Switching the hero shot clears the applied
   preview.
3. **动效 tab** — `DataGraphicWidgetSpec` lists the four built-in
   templates (`chapter_progress_bar`, `countdown_timer`,
   `lower_third_stat_card`, `live_metric_counter`). Live `timeMs`
   (0 / 8000 / 14000) and aspect-ratio (`16:9` / `9:16` / `1:1`)
   controls drive `DataGraphicEvaluator`, which reports
   normalized progress, opacity, the active chapter title, the
   formatted countdown or metric text, and the clamped canvas size.
   This is a deterministic evaluation readout; it does not rasterize
   a graphic.
4. **Project / Media pane** — Relink, tag-catalog, and bundle
   chrome live in the left `_MediaPane` on the default 预制 tab
   (after the insert / overwrite actions and before the prefab
   list). This increment does **not** add a new inspector tab.
   `MediaRelinkPlanner` reports matched / ambiguous / missing
   statuses for a deterministic three-clip fixture;
   `AssetTagCatalog` filter/search can narrow hits to the
   `interview` tag; `exportBundleManifest` summarizes tagged and
   dependency counts. The pane does not rewrite store URIs.

Phase 17 controller state is named `stem*` / `batch*` / `graphic*`
/ `relink*` so it does not collide with existing Phase 6, 15, or 16
fields (`duck` / `autoDuck*`, `detectBeats` / `detectBeatEnergyMarkers`,
`brandNote` / `brandKitNote`).

## Consequences

- Default workbench surfaces stay Web-safe (no new `dart:io` in
  `packages/studio_editor_ui/lib/` or `apps/studio_web/lib/`).
- Phase 17 panels are engine demos driven by deterministic fixtures;
  they do not run FFmpeg, bake grades, rasterize graphics, or
  rewrite store URIs.
- Directed workbench + persistence regression, package tests, Python
  guardrails, and Web / Linux debug builds were observed as follows
  (2026-12-03, Asia/Shanghai):

  - `flutter analyze packages/studio_editor_ui apps/studio_web apps/studio_demo`:
    0 issues
  - Directed `packages/studio_editor_ui` workbench + persistence suite
    (the 16.05 set plus the four new 17.05 assembly tests): **212/212**,
    zero RenderFlex overflow at the 1600×1100 assembly viewport
  - `flutter test` in `apps/studio_web`: **16/16**
  - `python3 -m pytest tools/tests/test_s10_*guardrail*.py -q`: **44/44**
  - `flutter build web --debug` in `apps/studio_web`: **exit 0**
  - `flutter build linux --debug` in `apps/studio_demo`: **exit 0**

  A grep of the Increment 17.05 diff found no new `dart:io` imports under
  `packages/studio_editor_ui/lib/` or `apps/studio_web/lib/` (the two
  pre-existing editor_ui imports in `studio_editor_ui.dart` and
  `resource_preservation_panel.dart` are unchanged) and no JS-unsafe
  int64-max literals (`0x7fff…` / `1 << 63`). Redlines held:
  `LICENSE.core` sha256
  `508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`,
  SQLite `user_version = 9`, public 87-task counts `0/62/12/13`, XD
  `0/8/1/1`. Build artifacts remain gitignored (`**/build/`).
