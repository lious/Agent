# ADR 0501 — Phase 26 default workbench assembly

- Status: Accepted
- Date: 2026-12-04 (Asia/Shanghai)
- Increment: 26.05

## Context

Increments 26.01–26.04 delivered Web-safe contracts for a
deinterlace planner (ADR 0497) with portable FFmpeg 7.1.5
`bwdif` / `yadif` E2E, a known-matte letterbox / pillarbox crop
planner (ADR 0498), a video denoise planner (ADR 0499) that emits
verified `hqdn3d` / `nlmeans` graphs, and an adeclip clipped-audio
repair planner (ADR 0500). The default workbench needed honest
entry points on the same clean assembly pattern used in Phase
18–25 (ADR 0461 / 0466 / 0471 / 0476 / 0481 / 0486 / 0491 /
0496), without adding a new inspector tab, introducing `dart:io`
on Web, or overflowing desktop or compact shells.

After reading the current workbench, the plan mapping is the
cleanest fit. Professional inspector tabs remain 基础 / 动效 /
调色 / 混音 / 动态字幕 / 品牌. 动效 already hosts social-fit and
earlier editorial tools; 26.01 lands immediately after
`phase25SocialFitWidgets`. 渲染队列 already hosts privacy blur
and broadcast legalize; 26.02 lands immediately after privacy
blur. 调色 already hosts deflicker; 26.03 lands immediately after
deflicker. 混音 already hosts declick; 26.04 lands immediately
after declick. The 预制 overflow wrapper was left unchanged. No
new tabs were added. `desktop_workbench_shell.dart` was not
modified. Planners do not spawn FFmpeg from the workbench.

## Decision

1. **动效 tab** (after `phase25SocialFitWidgets`; isolated from
   `socialFit*` / `editTransition*` / `splitEditHandle*` /
   `fillerCut*` / `speakerEnergy*` / `chromaKey*` /
   `deliveryBumper*`) — `DeinterlacePlanner` plans
   `broadcast_tff`, `broadcast_bff`, `archival_yadif`, and
   `report_only` from a deterministic 320×240 / 2.000 s / 30 fps
   fixture. Repair presets declare interlaced; `report_only` does
   not invent field-order detection. State keys: `deinterlace*`.

2. **渲染队列 / 导出交付 dialog** (after
   `phase25PrivacyBlurWidgets`; isolated from `privacyBlur*` /
   `broadcastLegalize*` / `chapterSuggest*`) —
   `LetterboxCropPlanner` plans `cinema_letterbox_unwrap`,
   `pillarbox_unwrap`, `square_matte_unwrap`, and `report_only`
   from a 640×360 / 30 fps / 8.000 s fixture using preset default
   inset ratios (no `cropdetect`). A second action plans with
   zero insets and surfaces `insufficientCropGeometry` with an
   empty filter graph. State keys: `letterboxCrop*`.

3. **调色 tab** (after `phase25DeflickerWidgets`; isolated from
   `deflicker*` / legalize / look-match) — `DenoisePlanner` plans
   `interview_light`, `run_and_gun`, `archival_nlmeans`, and
   `report_only` from a 160×90 / 24 fps / 2.000 s fixture with
   noise intensity 0.35. Graphs never substitute `deflicker`,
   `avgblur`, or `boxblur`. State keys: `denoise*`.

4. **混音 tab** (after `phase25DeclickWidgets`; isolated from
   `declick*` / `editJoinSmooth*` / `dubConform*` / `roomTone*`) —
   `AdeclipPlanner` plans `dialogue_soft`, `live_peak`,
   `music_transient_safe`, and `report_only` from a 1.000 s /
   48 kHz fixture with no measured true peak (warns
   `clip_peak_unmeasured`). Graphs never contain `adeclick`,
   `acrossfade`, `afade`, `loudnorm`, or `limiter`. State keys:
   `adeclip*`.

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
  `9b51b5ca2143c2585a74a2ae3e4cc417a181127b` in
  `/workspace/agent-foundation-20261125` (2026-12-04,
  Asia/Shanghai), `PATH=/workspace/toolchains/flutter/bin:$PATH`:

  - `flutter analyze packages/studio_editor_ui apps/studio_web apps/studio_demo`:
    0 issues
  - Directed workbench suite run from
    `packages/studio_editor_ui` (test/workbench,
    test/professional, test/prefab, phase10–26 assembly tests,
    proxy_prerender_workbench_test.dart,
    qa_erase_workbench_panel_test.dart,
    ai_workbench_action_ui_test.dart): **267/267**
    (25.05 baseline 263 + **4/4** in
    `phase26_workbench_assembly_test.dart`)
  - `flutter test` in `apps/studio_web`: **16/16**
  - `python3 -m pytest tools/tests/test_s10_*guardrail*.py -q`:
    **44/44**
  - `flutter build web --debug` in `apps/studio_web`: exit 0
  - `flutter build linux --debug` in `apps/studio_demo`: exit 0

  Directed-suite workbench metrics from this run:

  - Deinterlace `broadcast_tff` core
    `bwdif=mode=send_frame:parity=tff:deint=all`;
    `broadcast_bff` / `archival_yadif` cores as planned;
    `report_only` empty, pixels unchanged.
  - Letterbox cinema 640×270, pillar 480×360, square 360×360;
    `report_only` empty graph; empty geometry
    `insufficientCropGeometry` with empty graph.
  - Denoise `interview_light` / `run_and_gun` emit `hqdn3d=`;
    `archival_nlmeans` emits `nlmeans=`; `report_only` empty.
  - Adeclip `dialogue_soft` emits `adeclip=` with
    `window=55.0` and warning `clip_peak_unmeasured`;
    `report_only` empty with
    `clip_peak_unmeasured,report_only_no_repair`.
