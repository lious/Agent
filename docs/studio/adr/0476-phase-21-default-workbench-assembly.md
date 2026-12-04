# ADR 0476 — Phase 21 default workbench assembly

- Status: Accepted
- Date: 2026-12-04 (Asia/Shanghai)
- Increment: 21.05

## Context

Increments 21.01–21.04 delivered Web-safe contracts for a program
loudness conformity planner (ADR 0474) with an FFmpeg 7.1.5
`loudnorm` E2E, a dialogue-driven B-roll insert planner
(ADR 0475) with a real overlay E2E, client-review comment
markers / resolutions / packet export (ADR 0473) kept distinct
from the Phase 14 `src/review/` types, and a shot look-match
grade-recipe transfer planner (ADR 0472) that complements
17.02 / ADR 0453 without touching `lib/src/batch_match/**`.
The default workbench needed honest entry points on the same
clean assembly pattern used in Phase 18 (ADR 0461), Phase 19
(ADR 0466), and Phase 20 (ADR 0471), without adding a new
inspector tab, introducing `dart:io` on Web, or overflowing
desktop or compact shells.

After reading the current workbench, the brief's default
mapping (混音 / 动效 / left Project-Media 预制 pane / 渲染队列)
is the cleanest fit: loudness belongs with the existing
18.01 / 19.01 / 20.01 mix-tab planners, B-roll placement
belongs with the 18.03 / 19.02 / 20.02 motion-tab planners,
client-review packet export sits with the Phase 17 relink /
19 proxy / 20 health readouts already in the media pane, and
look-match grade transfer sits with the 17.02 / 18.02 / 18.04 /
19.04 / 20.04 export-queue planners. No existing-area remapping
was required; zero new tabs were added.

## Decision

1. **混音 tab** — `LoudnessConformPresetId` exposes
   `ebu_r128_broadcast` (−23 LUFS / −1 dBTP), `youtube_streaming`
   (−14 / −1), `podcast_spotify` (−16 / −1), and
   `netflix_delivery` (−27 / −2). `LoudnessConformPlanner`
   plans a deterministic hot fixture (I=−9.5 LUFS, S=−9.4,
   LRA=0, TP=−0.2 dBTP) and reports required gain, estimated
   I / TP, two-pass recommendation, and the compiled
   `loudnorm` filter. EBU gain is −13.5 dB, YouTube −4.5 dB,
   Netflix −17.5 dB. This is a planner preview; it does not
   spawn FFmpeg inside the workbench and does not collide
   with 18.01 silence jump-cut, 19.01 multicam, 20.01
   dialogue-cleanup, or the earlier `loudnessStandardId` /
   `loudnessPresetId` / `loudnessNote` / `loudnessComplianceNote`
   fields. Controller state is named `conform*`; the
   persistence key is `loudnessConform`.

2. **动效 tab** — `BrollInsertConfig` lists `explainer_dense`,
   `talking_head_sparse`, and `documentary_natural`.
   `BrollInsertPlanner` plans the same 8.000 s cue / candidate
   fixture used by the 21.02 E2E. Under `explainer_dense` it
   reports two inserts (`broll_red 3000-5000`,
   `broll_blue 5600-7500`) plus coverage and the overlay
   filter-complex. `talking_head_sparse` (minGap 1800 ms)
   keeps fewer inserts on the same cues because the 600 ms
   gap between those windows is below the minimum. The
   opening cue is suppressed as `hook_protect`. Controller
   state is named `broll*` so it does not collide with Phase 9
   `sceneCutNote` / `sceneCutSplitPlan`, Phase 20 `detector*`
   state, 18.03 stabilization, or 19.02 highlight-reel
   fields. The persistence key is `brollInsert`. The planner
   does not spawn FFmpeg.

3. **Left Project / Media pane (预制 tab)** —
   `ReviewCommentStore` plus `ReviewPacketExporter` load a
   deterministic session (`session-p21`, 8000 ms) with four
   comments: a point blocker at 800 ms, an overlapping
   should-fix / nit pair at 3000–4500 / 4000–5200 ms, and a
   praise range at 7000–7800 ms that is resolved by
   `editor-li`. The panel shows comment / open / blocker /
   resolved / unresolved counts, conflict clustering, and the
   exported Markdown packet. This increment uses only the
   Phase 21 `ClientReview*` / `src/review_comments/` types; it
   does not overwrite or re-export Phase 14
   `ReviewCommentItem` / `ReviewCommentThread` /
   `ReviewCommentsException` in `src/review/`, and it avoids
   the Phase 14 field names `reviewFilterStatusId` /
   `reviewNote` / `reviewExportKind`. Controller state is
   named `clientReview*`; the persistence key is
   `clientReview`. The media-pane header remains wrapped in a
   `Flexible` + `SingleChildScrollView` (Phase 19) so the
   additional readout cannot overflow the 1600×1100 assembly
   viewport. This is a dry-run preview; it does not mutate
   the open project.

4. **渲染队列 / 导出交付 dialog** — `LookMatchPlanner` transfers
   a hero grade recipe (EV 0.8, 5600 K, tint 4, contrast 1.15,
   saturation 1.2) onto identity targets `shot_a` / `shot_b`.
   Strength 1.0 yields EV 0.8 on both shots; strength 0.5
   yields EV 0.4. The panel reports shot count, mean absolute
   exposure delta, clamped-shot count, and the Markdown
   recipe (`toMarkdown()`). This complements 17.02 / ADR 0453
   and does **not** modify `lib/src/batch_match/**` or collide
   with 18.02 Master QC, 18.04 publish metadata, 19.04 export
   budget, 20.04 deliverable-matrix, `filmLook*`, or
   `batchHeroId` / `batchReport`. Controller state is named
   `lookMatch*`; the persistence key is `lookMatch`. The
   planner does not encode. This increment does **not** add a
   new inspector tab.

Phase 21 controller state is named `conform*` / `broll*` /
`clientReview*` / `lookMatch*` so it does not collide with
existing Phase 6, 9, 14, 17, 18, 19, or 20 fields.

## Consequences

- Default workbench surfaces stay Web-safe (no new `dart:io` in
  `packages/studio_editor_ui/lib/` or `apps/studio_web/lib/`).
- Phase 21 panels are engine demos driven by deterministic
  fixtures; they do not run FFmpeg, mutate the open timeline,
  resolve a live review session, or encode a grade transfer.
- Directed workbench + persistence regression, package tests,
  Python guardrails, and Web / Linux debug builds were observed
  as follows (2026-12-04, Asia/Shanghai):

  - `flutter analyze packages/studio_editor_ui apps/studio_web apps/studio_demo`:
    0 issues
  - Directed `packages/studio_editor_ui` workbench + persistence
    suite (`test/workbench`, `test/professional`, `test/prefab`,
    the Phase 10–21 assembly tests, `proxy_prerender_workbench_test.dart`,
    `qa_erase_workbench_panel_test.dart`, and
    `ai_workbench_action_ui_test.dart`, including the four new
    21.05 assembly tests): **247/247**, zero RenderFlex overflow
    at the 1600×1100 assembly viewport
  - `flutter test` in `apps/studio_web`: **16/16**
  - `python3 -m pytest tools/tests/test_s10_*guardrail*.py -q`:
    **44/44**
  - `flutter build web --debug` in `apps/studio_web`: **exit 0**
  - `flutter build linux --debug` in `apps/studio_demo`: **exit 0**

  A grep of the Increment 21.05 diff found no new `dart:io` imports
  under `packages/studio_editor_ui/lib/` or `apps/studio_web/lib/`
  (the two pre-existing editor_ui imports in `studio_editor_ui.dart`
  and `resource_preservation_panel.dart` are unchanged) and no
  JS-unsafe int64-max literals (`0x7fff…` / `1 << 63`). Redlines
  held: `LICENSE.core` sha256
  `508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`,
  SQLite `user_version = 9`, public 87-task counts `0/62/12/13`,
  XD `0/8/1/1`. Build artifacts remain gitignored (`**/build/`).
  Teammate source clones (`/workspace/studio-p21-*`) were not
  modified.
