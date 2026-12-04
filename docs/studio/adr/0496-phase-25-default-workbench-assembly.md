# ADR 0496 — Phase 25 default workbench assembly

- Status: Accepted
- Date: 2026-12-04 (Asia/Shanghai)
- Increment: 25.05

## Context

Increments 25.01–25.04 delivered Web-safe contracts for a social-fit
render planner (ADR 0492) with a portable FFmpeg 7.1.5
`scale` / `crop` / `pad` / `boxblur` E2E, a privacy blur/mosaic
planner (ADR 0493) that covers only caller-provided regions and
never invents detections, a temporal deflicker planner (ADR 0494)
that emits verified `deflicker=size=N:mode=M` graphs, and an
impulse declick planner (ADR 0495) that emits verified
`adeclick` graphs (never `adeclip` / `acrossfade` / `afade`). The
default workbench needed honest entry points on the same clean
assembly pattern used in Phase 18–24 (ADR 0461 / 0466 / 0471 /
0476 / 0481 / 0486 / 0491), without adding a new inspector tab,
introducing `dart:io` on Web, or overflowing desktop or compact
shells.

After reading the current workbench, the brief's mapping is the
cleanest fit. The professional inspector tabs remain 基础 / 动效 /
调色 / 混音 / 动态字幕 / 品牌. 调色 is present, so 25.03 lands
there rather than beside 渲染队列. 动效 already hosts 22.02
filler-cut, 23.02 speaker-energy switching, 24.02 editorial
transitions, and 24.01 J/L-cut handles; 25.01 lands immediately
after the 24.01 block. 渲染队列 already hosts chapter suggest and
24.03 broadcast legalize; 25.02 lands immediately after legalize
in the export-delivery cluster. 混音 already hosts 23.03 dub
conform and 24.04 edit-join smooth; 25.04 lands immediately after
the 24.04 block. The 预制 overflow wrapper was left unchanged. No
new tabs were added. `desktop_workbench_shell.dart` was not
modified. Planners do not spawn FFmpeg from the workbench.

## Decision

1. **动效 tab** (after `phase24SplitEditHandleWidgets`; isolated
   from `editTransition*` / `splitEditHandle*` / `fillerCut*` /
   `speakerEnergy*` / `chromaKey*` / `deliveryBumper*`) —
   `SocialFitPlanner` plans `youtube_letterbox` (default 16:9
   1920×1080 contain; same-aspect 320×180 fixture emits
   `scale` + `format=yuv420p` only, with no invented bars),
   `shorts_blur_fill` (9:16 1080×1920 sharp contain +
   `boxblur` fill, not `avgblur`), `feed_center_crop` (1:1
   1080×1080 cover crop), and `square_pad` (1:1 1080×1080 pad
   without cropping the subject) from a deterministic 320×180 /
   2.000 s / 30 fps fixture with no invented subject tracking.
   State keys: `socialFit*`.

2. **渲染队列 / 导出交付 dialog** (after
   `phase24BroadcastLegalizeWidgets`; isolated from
   `broadcastLegalize*` / `chapterSuggest*`) —
   `PrivacyBlurPlanner` plans `boxblur_soft`, `boxblur_heavy`,
   `pixel_mosaic`, and `solid_bar` from a 640×360 / 30 fps /
   8.000 s fixture with one caller-provided pixel region
   `80,60 192×128` in the window 2.000–6.000 s. A second action
   plans with an empty region list and surfaces
   `insufficientPrivacyRegions` with an empty filter graph; the
   workbench never presents an uncovered pass-through as covered.
   State keys: `privacyBlur*`.

3. **调色 tab** (after `phase17BatchColorWidgets`; isolated from
   broadcast-legalize and look-match prefixes) —
   `DeflickerPlanner` plans `interview_lights` (`size=5:mode=am`),
   `timelapse_smooth` (`size=25:mode=am`), `archival_gentle`
   (`size=3:mode=am`), and `report_only` (empty graph, pixels
   unchanged) from a 160×90 / 24 fps / 2.000 s fixture with no
   luma series. Repair presets still emit `deflicker=size=N:mode=am`
   and do not substitute `hqdn3d` or `nlmeans`. State keys:
   `deflicker*`.

4. **混音 tab** (after `phase24EditJoinSmoothWidgets`; isolated
   from `editJoinSmooth*` / `dubConform*` / `roomTone*`) —
   `DeclickPlanner` plans `dialogue_pops` (`window=40`),
   `jump_edit_ticks` (`window=10`), `vinyl_crackle` (`window=25`),
   and `report_only` (empty graph, no PCM change) from a
   1.000 s / 48 kHz fixture with no caller-provided impulse
   points. Full-segment `adeclick` is planned without forged
   detection timestamps, and the plan warns
   `impulse_points_unspecified`. Graphs never contain `adeclip`,
   `acrossfade`, or `afade`. State keys: `declick*`.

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
  `814a66ed12510e316a99b35c2ad9c090a5a2419a` in
  `/workspace/agent-foundation-20261125` (2026-12-04,
  Asia/Shanghai), `PATH=/workspace/toolchains/flutter/bin:$PATH`:

  - `flutter analyze packages/studio_editor_ui apps/studio_web apps/studio_demo`:
    0 issues
  - Directed workbench suite run from
    `packages/studio_editor_ui` (test/workbench,
    test/professional, test/prefab, phase10–25 assembly tests,
    proxy_prerender_workbench_test.dart,
    qa_erase_workbench_panel_test.dart,
    ai_workbench_action_ui_test.dart): **263/263**
    (24.05 baseline 259 + **4/4** in
    `phase25_workbench_assembly_test.dart`)
  - `flutter test` in `apps/studio_web`: **16/16**
  - `python3 -m pytest tools/tests/test_s10_*guardrail*.py -q`:
    **44/44**
  - `flutter build web --debug` in `apps/studio_web`: exit 0
  - `flutter build linux --debug` in `apps/studio_demo`: exit 0

  Directed-suite workbench metrics from this run:

  - Social-fit `youtube_letterbox`: 1920×1080, duration 2.0 s,
    export graph `[0:v]scale=1920:1080:flags=bicubic,format=yuv420p[vout]`
    (16:9→16:9 contain, no invented pad).
  - Social-fit `shorts_blur_fill`: 1080×1920, graph contains
    `boxblur=` / `split=` / `overlay=`, not `avgblur=`.
  - Social-fit `feed_center_crop`: 1080×1080, graph contains
    `crop=`.
  - Social-fit `square_pad`: 1080×1080, graph contains `pad=`.
  - Privacy `boxblur_soft` / `boxblur_heavy`: `ok=true`, graph
    contains `boxblur=` / `overlay=` / `enable=`, one applied
    region. `pixel_mosaic` contains `geq=`. Empty regions:
    `ok=false`, `insufficientPrivacyRegions`, empty graph.
  - Deflicker `interview_lights`: `deflicker=size=5:mode=am`,
    applied, not report-only. `timelapse_smooth` size 25;
    `archival_gentle` size 3; `report_only` empty graph,
    `pixelsUnchanged=true`.
  - Declick `dialogue_pops`: `adeclick` with `window=40.0`,
    duration 1.0 s, warning `impulse_points_unspecified`.
    `jump_edit_ticks` window 10; `vinyl_crackle` window 25;
    `report_only` empty graph with
    `impulse_points_unspecified`, `report_only_no_repair`,
    `impulse_peak_unmeasured`.
