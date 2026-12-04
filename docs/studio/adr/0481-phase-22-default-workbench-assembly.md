# ADR 0481 — Phase 22 default workbench assembly

- Status: Accepted
- Date: 2026-12-04 (Asia/Shanghai)
- Increment: 22.05

## Context

Increments 22.01–22.04 delivered Web-safe contracts for a room-tone
/ ambience heal planner (ADR 0477) with an FFmpeg 7.1.5
`atrim` / `acrossfade` / `aloop` / `concat` E2E, a filler-word /
disfluency cut planner (ADR 0478) that emits ripple-cut intervals
without inventing ASR, a karaoke / word-highlight open-caption
burn-in planner (ADR 0479) that compiles ASS plus a pixel plan, and
a chroma-key / despill planner (ADR 0480) that does not replace
Phase portrait matting. The default workbench needed honest entry
points on the same clean assembly pattern used in Phase 18
(ADR 0461), Phase 19 (ADR 0466), Phase 20 (ADR 0471), and Phase 21
(ADR 0476), without adding a new inspector tab, introducing
`dart:io` on Web, or overflowing desktop or compact shells.

After reading the current workbench, the plan's suggested mapping
is the cleanest fit, with one clarification that stays inside the
brief: 22.03 lands on the existing **动态字幕** inspector tab
(already home to Phase 6–16 caption, kinetic-title, and brand-kit
widgets) rather than the left 预制 media pane. That pane already
hosts Phase 17 relink, 19 proxy, 20 health, and 21 client-review
readouts inside the Phase 19 `Flexible` + `SingleChildScrollView`
wrapper; adding burn-in there would bury a caption tool away from
the caption inspector. No new tabs were added, and the 预制
overflow protection was left unchanged.

## Decision

1. **混音 tab** — `RoomTonePresetId` exposes `dialogue_edit`,
   `interview_room`, `podcast_booth`, and `outdoor_ambience`.
   `RoomTonePlanner` plans a deterministic 6.000 s / 48 kHz
   fixture with a 0.800 s digital-silence gap at 2.00–2.80 s, a
   neighbouring bed at 1.50–2.00 s (RMS −43.198232 dBFS), and a
   wind-like window at 4.50–5.50 s. Under `dialogue_edit` it
   selects the bed, loops it (`loop=1`, `size=23040`, cycle
   0.48 s) with 20/20 ms `acrossfade` / `afade`, and compiles an
   `atrim` + `concat` graph (not `adelay` / `amix`).
   `interview_room` uses the longer 80/60 ms crossfade.
   `outdoor_ambience` still fills from the bed (the fixture bed's
   rumble is held 8 dB+ below RMS so `rejectWindLike` can reject
   the wind window without also discarding the bed) and records a
   `wind_like_energy_rejected` warning. Controller state is named
   `roomTone*`; the persistence key is `roomTone`. This does not
   collide with 18.01 jump-cut, 19.01 multicam, 20.01
   dialogue-cleanup, or 21.01 `conform*` / `loudnessConform`, and
   it does not run loudness conform (21.01 / ADR 0474). The
   planner does not spawn FFmpeg.

2. **动效 tab** — `FillerCutPreset` lists `podcast_tight`,
   `interview_safe`, and `presentation_clear`. `FillerCutPlanner`
   is first asked for a plan with no word timestamps, which
   returns `FILLER_CUT_MISSING_WORD_TIMESTAMPS` without inventing
   ASR, then plans the same 8.000 s / 16-token fixture used by
   the 22.02 E2E. Under catalog `interview_safe` (the workbench
   default, distinct from 18.01's `jumpCutPresetId=podcast_tight`)
   it cuts `um` / `you know` / `嗯` and suppresses sentence-start
   `Um` (`sentence_start_protect`), lexical `like`
   (`lexical_like`), and locked `uh`. `podcast_tight` (sentence-
   start protect off) emits more cuts on the same tokens.
   Controller state is named `fillerCut*`; the persistence key is
   `fillerCut`. This does not collide with Phase 9
   `sceneCutNote` / `sceneCutSplitPlan`, Phase 20 `detector*`,
   18.03 stabilization, 19.02 highlight-reel, or 21.02 `broll*` /
   `brollInsert`, and it does not re-export or overwrite
   `text_based_edit` types (`RippleDeleteInterval` /
   `TextBasedEditEngine` / `WordLevelCaptionBinding`) or fill
   room tone (22.01 / ADR 0477). The planner does not spawn
   FFmpeg.

3. **动态字幕 tab** (existing 字幕 / 标题 inspector, not 预制)
   — `CaptionBurninPlanner` plans the 22.03 E2E fixture: 360×640,
   three word cues `HELLO` / `WORLD` / `CREW`, default preset
   `tiktok_center`. The panel reports the safe-zone rectangle
   `14,89,282,372`, highlight `#ffd400`, per-word boxes, the
   canonical hash
   `sha256:fb02b5ba0b37667fe47ca00be242463d1605ab6a4abc8aa60eb9b5737a77ef1c`,
   and the compiled ASS. Switching to `reels_bottom` changes both
   the hash and the safe-zone origin. Also catalogued:
   `youtube_open_caption`, `podcast_audiogram_lower`. Controller
   state is named `captionBurnin*`; the persistence key is
   `captionBurnin`. This is open-caption burn-in, not I-010
   SRT/VTT/ASS file export, and it does not modify `titles/` or
   `platform_safe_zone`. The planner does not spawn FFmpeg.

4. **渲染队列 / 导出交付 dialog** — `ChromaKeyPlanner` compiles a
   320×240 / 30 fps solid-background export (and a `colorkey` /
   `rgb24` preview graph) from `studio_green` by default.
   Export uses `chromakey` + `yuv420p` plus `despill` and a
   scaled `colorchannelmixer` (no `hue`). Edge shrink is 2
   erosions at the default 0.25 factor; `uneven_green` uses more,
   `hair_edge_safe` uses fewer. Also catalogued: `studio_blue`.
   Controller state is named `chromaKey*`; the persistence key is
   `chromaKey`. This does not modify `lib/src/matting/**` and
   does not collide with 21.04 `lookMatch*`, 20.04
   deliverable-matrix, 19.04 export-budget, or 18.02 Master QC.
   The planner does not spawn FFmpeg. This increment does **not**
   add a new inspector tab.

Phase 22 controller state is named `roomTone*` / `fillerCut*` /
`captionBurnin*` / `chromaKey*` so it does not collide with
existing Phase 6, 9, 14, 17, 18, 19, 20, or 21 fields. The left
Project / Media pane keeps its Phase 19 `Flexible` +
`SingleChildScrollView` wrapper; Phase 22 adds no widgets there.

## Consequences

- Default workbench surfaces stay Web-safe (no new `dart:io` in
  `packages/studio_editor_ui/lib/` or `apps/studio_web/lib/`).
- Phase 22 panels are engine demos driven by deterministic
  fixtures; they do not run FFmpeg, invent ASR, mutate the open
  timeline, or encode a burn-in / key.
- Directed workbench + persistence regression, package tests,
  Python guardrails, and Web / Linux debug builds were observed
  as follows (2026-12-04, Asia/Shanghai):

  - `flutter analyze packages/studio_editor_ui apps/studio_web apps/studio_demo`:
    0 issues
  - Directed `packages/studio_editor_ui` workbench + persistence
    suite (`test/workbench`, `test/professional`, `test/prefab`,
    the Phase 10–22 assembly tests, `proxy_prerender_workbench_test.dart`,
    `qa_erase_workbench_panel_test.dart`, and
    `ai_workbench_action_ui_test.dart`, including the four new
    22.05 assembly tests): **251/251**, zero RenderFlex overflow
    at the 1600×1100 assembly viewport
  - `flutter test` in `apps/studio_web`: **16/16**
  - `python3 -m pytest tools/tests/test_s10_*guardrail*.py -q`:
    **44/44**
  - `flutter build web --debug` in `apps/studio_web`: **exit 0**
  - `flutter build linux --debug` in `apps/studio_demo`: **exit 0**

  A grep of the Increment 22.05 diff found no new `dart:io` imports
  under `packages/studio_editor_ui/lib/` or `apps/studio_web/lib/`
  (the two pre-existing editor_ui imports in `studio_editor_ui.dart`
  and `resource_preservation_panel.dart` are unchanged) and no
  JS-unsafe int64-max literals (`0x7fff…` / `1 << 63`). Redlines
  held: `LICENSE.core` sha256
  `508a76d186356c0dd807a670ef510964f8724557024796a2c426c6c0e19ab683`,
  SQLite `user_version = 9`, public 87-task counts `0/62/12/13`,
  XD `0/8/1/1`. Build artifacts remain gitignored (`**/build/`).
  Teammate source clones (`/workspace/studio-p22-*`) were not
  modified.
