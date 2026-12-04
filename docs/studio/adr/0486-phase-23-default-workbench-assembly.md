# ADR 0486 — Phase 23 default workbench assembly

- Status: Accepted
- Date: 2026-12-04 (Asia/Shanghai)
- Increment: 23.05

## Context

Increments 23.01–23.04 delivered Web-safe contracts for a dub / VO
timing-conform planner (ADR 0482) with a portable FFmpeg 7.1.5
`atempo` E2E, a speaker-energy multicam auto-switch planner
(ADR 0483) that emits `trim` / `atrim` / `concat` cut plans
without replacing 19.01 sync or ADR 0427 manual switch sessions,
an auto chapter-suggestion planner (ADR 0484) that emits
`TimelineChapterMarker`s and ffmetadata without inventing titles
or ASR, and a delivery bumper pack planner (ADR 0485) that
compiles `drawbox` / `drawtext` plus an ASS document. The default
workbench needed honest entry points on the same clean assembly
pattern used in Phase 18 (ADR 0461), Phase 19 (ADR 0466), Phase 20
(ADR 0471), Phase 21 (ADR 0476), and Phase 22 (ADR 0481), without
adding a new inspector tab, introducing `dart:io` on Web, or
overflowing desktop or compact shells.

After reading the current workbench, the plan's suggested mapping
is the cleanest fit, with one clarification that stays inside the
brief: 23.03 lands next to the existing Phase 18 creator-publish
metadata widgets inside the **渲染队列 / 导出交付** dialog rather
than the left 预制 media pane. That pane already hosts Phase 17
relink, 19 proxy, 20 health, and 21 client-review readouts inside
the Phase 19 `Flexible` + `SingleChildScrollView` wrapper; adding
chapter suggestions there would bury a publish-metadata tool away
from 18.04 `publishChapters` / platform metadata. No new tabs were
added, and the 预制 overflow protection was left unchanged.

## Decision

1. **混音 tab** — `DubConformPreset` exposes `interview_vo`
   (0.80–1.25), `documentary_narration` (0.85–1.20),
   `drama_lip_sync_safe` (0.92–1.08), and `podcast_insert`
   (0.75–1.35); all prefer end-of-sentence landings.
   `DubConformPlanner` is first asked with an empty input, which
   records `missing_measured_duration` (and
   `missing_target_duration`) without inventing ASR, then plans
   the same 5.000 s → 4.000 s fixture used by the 23.01 E2E.
   Under catalog `interview_vo` (the workbench default) it applies
   rate 1.25 as `atempo=1.25` with no clamp and zero remainder.
   `drama_lip_sync_safe` clamps to 1.08, warns
   `rate_exceeds_limits` and `landing_missed`, and records
   remainder 0.62962963 s instead of silently trimming dialogue.
   `documentary_narration` also clamps this fixture;
   `podcast_insert` does not. Controller state is named
   `dubConform*`; the persistence key is `dubConform`. This does
   not collide with 18.01 jump-cut, 20.01 dialogue-cleanup, 21.01
   `conform*` / `loudnessConform`, or 22.01 `roomTone*`, and it
   does not run loudness conform or room-tone heal. The planner
   does not spawn FFmpeg.

2. **动效 tab** — `SpeakerEnergyAutoSwitchPreset` lists
   `talk_show`, `podcast_two_shot`, `panel_fast`, and
   `interview_locked_master`. `SpeakerEnergyAutoSwitchPlanner`
   plans the same 8.000 s / three-angle energy fixture used by
   the 23.02 E2E. Under catalog `talk_show` (the workbench
   default) it cuts 3000 ms → `cam_b` and 6000 ms → `cam_c`, with
   shots 0–3000 `cam_a`, 3000–6000 `cam_b`, 6000–8000 `cam_c`,
   and audio following the picture. `interview_locked_master`
   keeps the same picture cuts but locks audio to master `cam_a`.
   The compiled graph uses `trim` / `atrim` / `concat` (not
   `overlay`). Controller state is named `speakerEnergy*`; the
   persistence key is `speakerEnergy`. This does not collide with
   Phase 9 `sceneCutNote` / `sceneCutSplitPlan`, Phase 20
   `detector*`, 19.01 `sync*` / `MulticamSyncPlan`, ADR 0427
   `MulticamSwitchPoint` / `MulticamAngleSwitcher` /
   `MulticamSwitchSession`, 19.02 highlight-reel, 21.02 `broll*`,
   or 22.02 `fillerCut*`. The planner does not spawn FFmpeg and
   does not replace 19.01 sync or ADR 0427 manual switch sessions.

3. **渲染队列 / 导出交付 dialog** (existing publish-metadata
   area, immediately after `phase18PublishMetaWidgets`; not 预制)
   — `ChapterSuggestPlanner` is first asked with no structure
   cues, which returns `insufficientStructureCues` without
   inventing titles or ASR, then plans the same 60.000 s /
   three-cue fixture used by the 23.03 E2E. Under catalog
   `youtube_generic` (the workbench default) it emits three
   `TimelineChapterMarker`s at 0 `Cold Open`, 20000
   `Studio Interview`, and 40000 `Q&A Highlights`, plus
   ffmetadata. Switching to `highlight_derived` changes the
   canonical hash while still starting at 0. Also catalogued:
   `podcast_episode`, `tutorial_sections`. Controller state is
   named `chapterSuggest*`; the persistence key is
   `chapterSuggest`. This complements 18.04 `publishChapters` and
   does not overwrite those types. The planner does not spawn
   FFmpeg.

4. **动态字幕 tab** (existing 字幕 / 标题 inspector, same place
   22.03 CaptionBurnin landed; not 预制) — `DeliveryBumperPlanner`
   plans the 23.04 E2E fixture: 320×240, 12.000 s program,
   title `Studio Daily`, one speaker appearance at 4000–8000 ms,
   default preset `youtube_standard`. The panel reports open
   0–3000, end 8000–12000, safe-zone `32,24 256×192`, export
   `yuv420p`, a `drawbox` / `drawtext` graph, and the compiled
   ASS. Switching to `tiktok_short` shortens the open plate to
   1500 ms and moves the end card to 10000–12000.
   `broadcast_slate` uses a 5000 ms open plate. Also catalogued:
   `podcast_video`. Controller state is named `deliveryBumper*`;
   the persistence key is `deliveryBumper`. This does not modify
   `titles/`, `caption_burnin/`, or Brand Kit storage, and it
   does not collide with 22.03 `captionBurnin*`. The planner
   does not spawn FFmpeg. This increment does **not** add a new
   inspector tab.

Phase 23 controller state is named `dubConform*` /
`speakerEnergy*` / `chapterSuggest*` / `deliveryBumper*` so it
does not collide with existing Phase 6–22 fields. The left
Project / Media pane keeps its Phase 19 `Flexible` +
`SingleChildScrollView` wrapper; Phase 23 adds no widgets there.

## Consequences

- Default workbench surfaces stay Web-safe (no new `dart:io` in
  `packages/studio_editor_ui/lib/` or `apps/studio_web/lib/`).
- Phase 23 panels are engine demos driven by deterministic
  fixtures; they do not run FFmpeg, invent ASR, mutate the open
  timeline, or encode a bumper / chapter file.
- Directed workbench + persistence regression, package tests,
  Python guardrails, and Web / Linux debug builds were observed
  as follows (2026-12-04, Asia/Shanghai):

  - `flutter analyze packages/studio_editor_ui apps/studio_web apps/studio_demo`:
    0 issues
  - Directed `packages/studio_editor_ui` workbench + persistence
    suite (`test/workbench`, `test/professional`, `test/prefab`,
    the Phase 10–23 assembly tests, `proxy_prerender_workbench_test.dart`,
    `qa_erase_workbench_panel_test.dart`, and
    `ai_workbench_action_ui_test.dart`, including the four new
    23.05 assembly tests), run from `packages/studio_editor_ui`
    so package assets resolve: **255/255**, zero RenderFlex
    overflow at the 1600×1100 assembly viewport
  - `flutter test` in `apps/studio_web`: **16/16**
  - `python3 -m pytest tools/tests/test_s10_*guardrail*.py -q`:
    **44/44**
  - `flutter build web --debug` in `apps/studio_web`: **exit 0**
  - `flutter build linux --debug` in `apps/studio_demo`: **exit 0**

  A grep of the Increment 23.05 diff found no new `dart:io` imports
  under `packages/studio_editor_ui/lib/` or `apps/studio_web/lib/`
  (the two pre-existing editor_ui imports in `studio_editor_ui.dart`
  and `resource_preservation_panel.dart` are unchanged) and no
  JS-unsafe int64-max literals (`0x7fff…` / `1 << 63`). Redlines
  held: `LICENSE.core` sha256
  `508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`,
  SQLite `user_version = 9`, public 87-task counts `0/62/12/13`,
  XD `0/8/1/1`. Build artifacts remain gitignored (`**/build/`).
  Teammate source clones (`/workspace/studio-p23-*`) were not
  modified. Commits 23.01–23.04 were not amended.
