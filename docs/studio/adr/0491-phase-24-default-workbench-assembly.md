# ADR 0491 — Phase 24 default workbench assembly

- Status: Accepted
- Date: 2026-12-04 (Asia/Shanghai)
- Increment: 24.05

## Context

Increments 24.01–24.04 delivered Web-safe contracts for a
dialogue-driven J/L-cut handle planner (ADR 0487) with a portable
FFmpeg 7.1.5 `trim` / `atrim` / `concat` / `acrossfade` E2E, an
editorial xfade transition pack planner (ADR 0488) that emits
verified `xfade` + `acrossfade` graphs, a broadcast legalize
planner (ADR 0489) that clamps Rec.709 SDR into legal code values
without remapping mid-gray, and an editorial join crossfade
planner (ADR 0490) that softens hard-cut clicks with short
`acrossfade` (or hard `concat`). The default workbench needed
honest entry points on the same clean assembly pattern used in
Phase 18–23 (ADR 0461 / 0466 / 0471 / 0476 / 0481 / 0486),
without adding a new inspector tab, introducing `dart:io` on Web,
or overflowing desktop or compact shells.

After reading the current workbench, the brief's mapping is the
cleanest fit, with one clarification that stays inside the brief.
The professional inspector has no 修剪 tab (tabs remain 基础 /
动效 / 调色 / 混音 / 动态字幕 / 品牌). The existing timeline
trim control lives on `WorkbenchTimeline` and is not wired to
`ProfessionalWorkbenchController`. 动效 already hosts 22.02
filler-cut (the editorial trim planner) plus 23.02 speaker-energy
switching. 24.01 therefore lands **beside 动效**, immediately
after `phase23SpeakerEnergyWidgets` and next to 22.02, rather
than in the generic timeline toolbar or a new tab. The 预制
overflow wrapper was left unchanged. No new tabs were added.
`desktop_workbench_shell.dart` was not modified. Planners do not
spawn FFmpeg from the workbench.

## Decision

1. **混音 tab** (after `phase23DubConformWidgets`; isolated from
   `dubConform*` / `roomTone*`) — `EditJoinSmoothPlanner` plans
   `jump_cut_soft` (10 ms `hsin`), `interview_gap` (30 ms
   `hsin`), `music_edit` (60 ms `hsin`), and `hard_cut_report`
   (0 ms, `concat` only) from a deterministic two-window 1.000 s
   / 48 kHz fixture. State keys: `editJoinSmooth*`.

2. **动效 tab** (after `phase23SpeakerEnergyWidgets`; isolated
   from `speakerEnergy*` / `chromaKey*` / `deliveryBumper*`) —
   `EditTransitionPlanner` plans `youtube_dissolve` (`xfade=fade`
   0.80 s), `film_dip_black` (`fadeblack` 1.50 s),
   `social_whip_cut` (`slideleft` 0.20 s), and `podcast_soft_fade`
   (`fade` 0.40 s) from two 2.000 s / 320×240 clips. State keys:
   `editTransition*`.

3. **动效 tab, editorial trim cluster** (after the 24.02 block;
   isolated from `fillerCut*`) — `SplitEditHandlePlanner` plans
   `interview_natural` (J-cut 333/0), `documentary_overlap`
   (533/533), `podcast_tight_handles` (133/133), and
   `trailer_punch` (200/67) from an 8.000 s three-shot fixture
   with picture cuts at 3000 ms / 6000 ms and no invented ASR. A
   second action asks for word-level timestamps and surfaces
   `SPLIT_EDIT_HANDLES_MISSING_WORD_TIMESTAMPS` when they are
   absent. State keys: `splitEditHandle*`.

4. **渲染队列 / 导出交付 dialog** (after
   `phase23ChapterSuggestWidgets`; isolated from
   `chapterSuggest*`) — `BroadcastLegalizePlanner` plans
   `broadcast_legal` and `youtube_limited` (16–235 limited),
   `rec709_safe` (20–230 limited), and `web_full_range_audit`
   (full range, no hard limiter) at 320×160 Rec.709 SDR, with
   mid-gray preserved at code 128. State keys:
   `broadcastLegalize*`.

Session payloads use those isolated prefixes only. Chrome lives
in `phase6_workbench_panels.dart`; controller methods live at the
end of `professional_workbench_controller.dart`; hook-up is four
spread lines in `professional_workbench_panels.dart`.

## Consequences

- No new inspector tab. The 预制 overflow wrapper and
  `desktop_workbench_shell.dart` were left unchanged.
- No new `dart:io` in `packages/studio_editor_ui/lib` or
  `apps/studio_web/lib`. No JS-unsafe int64-max literals.
  `LICENSE.core` / SQLite `user_version` / frozen tests /
  `pubspec.yaml` untouched.
- Independent verification on dest HEAD
  `10d038c31df5a27a28c9a094b611c8836e9344c4` in
  `/workspace/agent-foundation-20261125` (2026-12-04,
  Asia/Shanghai), `PATH=/workspace/toolchains/flutter/bin:$PATH`:

  - `flutter analyze packages/studio_editor_ui apps/studio_web apps/studio_demo`:
    0 issues
  - Directed workbench suite run from
    `packages/studio_editor_ui` (test/workbench,
    test/professional, test/prefab, phase10–24 assembly tests,
    proxy_prerender_workbench_test.dart,
    qa_erase_workbench_panel_test.dart,
    ai_workbench_action_ui_test.dart): **259/259**
    (23.05 baseline 255 + **4/4** in
    `phase24_workbench_assembly_test.dart`)
  - `flutter test` in `apps/studio_web`: **16/16**
  - `python3 -m pytest tools/tests/test_s10_*guardrail*.py -q`:
    **44/44**
  - `flutter build web --debug` in `apps/studio_web`: exit 0
  - `flutter build linux --debug` in `apps/studio_demo`: exit 0
